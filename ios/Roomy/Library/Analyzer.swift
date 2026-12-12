import CoreGraphics
import Photos
import UIKit
import Vision
import RoomyCore

/// On-device image analysis with Apple's Vision framework. Nothing here touches the network.
enum Analyzer {
    /// A small, local copy of the image. Nothing is downloaded from iCloud: when the original isn't on the
    /// phone, Photos' own small preview is used instead, and blur isn't judged from it.
    static func loadImage(_ asset: PHAsset, maxSide: CGFloat) -> CGImage? {
        func request(_ mode: PHImageRequestOptionsDeliveryMode) -> CGImage? {
            let options = PHImageRequestOptions()
            options.isSynchronous = true
            options.deliveryMode = mode
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = false
            var out: CGImage?
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: maxSide, height: maxSide),
                                                  contentMode: .aspectFit, options: options) { image, _ in
                out = image?.cgImage
            }
            return out
        }
        return request(.highQualityFormat) ?? request(.fastFormat)
    }

    /// Below this long edge the image is a small preview, too small to judge blur fairly.
    static let minSideForBlur = 320

    /// 8-bit grayscale copy with the long edge at most `maxSide` pixels.
    static func gray(_ image: CGImage, maxSide: Int = 512) -> (pixels: [Int], width: Int, height: Int)? {
        let scale = min(1.0, Double(maxSide) / Double(max(image.width, image.height, 1)))
        let w = max(Int(Double(image.width) * scale), 3)
        let h = max(Int(Double(image.height) * scale), 3)
        var buffer = [UInt8](repeating: 0, count: w * h)
        let drawn = buffer.withUnsafeMutableBytes { ptr -> Bool in
            guard let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        return (buffer.map(Int.init), w, h)
    }

    /// The image squeezed to 9x8 grey pixels, the input for a difference hash.
    static func gray9x8(_ image: CGImage) -> [Int]? {
        var buffer = [UInt8](repeating: 0, count: 72)
        let drawn = buffer.withUnsafeMutableBytes { ptr -> Bool in
            guard let ctx = CGContext(data: ptr.baseAddress, width: 9, height: 8, bitsPerComponent: 8, bytesPerRow: 9,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: 9, height: 8))
            return true
        }
        return drawn ? buffer.map(Int.init) : nil
    }

    /// Sharpness, brightness and, when asked, a feature print, face quality, screenshot text and, for photos
    /// that look saved from a chat, whether their text makes them a greeting, meme or quote.
    /// Synchronous so it can run inside an autorelease pool; returns the image for the async aesthetics pass.
    static func basic(_ asset: PHAsset, wantFeature: Bool, wantFaces: Bool, isScreenshot: Bool,
                      wantForwardText: Bool = false) -> (Analysis, CGImage)? {
        autoreleasepool {
            let readsText = isScreenshot || wantForwardText
            guard let image = loadImage(asset, maxSide: isScreenshot ? 1200 : (wantForwardText ? 1024 : 512)),
                  let g = gray(image) else { return nil }
            let sharpness = Blur.laplacianVariance(g.pixels, width: g.width, height: g.height)
            let brightness = Double(g.pixels.reduce(0, +)) / Double(g.pixels.count) / 255
            var analysis = Analysis(sharpness: sharpness, brightness: brightness)
            analysis.sharpestArea = Blur.sharpestArea(g.pixels, width: g.width, height: g.height)
            analysis.highlights = Blur.highlights(g.pixels)
            analysis.lowRes = max(image.width, image.height) < minSideForBlur

            var requests: [VNRequest] = []
            let featureRequest = VNGenerateImageFeaturePrintRequest()
            let faceRequest = VNDetectFaceCaptureQualityRequest()
            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLevel = .fast
            textRequest.usesLanguageCorrection = false
            if wantFeature { requests.append(featureRequest) }
            if wantFaces { requests.append(faceRequest) }
            if readsText { requests.append(textRequest) }
            if !requests.isEmpty {
                try? VNImageRequestHandler(cgImage: image, options: [:]).perform(requests)
            }
            if wantFeature, let obs = featureRequest.results?.first, obs.elementType == .float {
                analysis.feature = obs.data
            }
            if wantFeature, let tiny = gray9x8(image) {
                analysis.dhashBits = Int64(bitPattern: dHash(tiny))
            }
            if wantFaces {
                let q = (faceRequest.results ?? []).compactMap(\.faceCaptureQuality).map(Double.init)
                analysis.faceQuality = q.min()
            }
            if readsText {
                let lines = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                let text = lines.joined(separator: " ")
                if isScreenshot { analysis.screenshotKind = ScreenshotRules.classify(text).rawValue }
                if wantForwardText { analysis.forwardKind = Forwards.classify(text, lines: lines.count).rawValue }
            }
            return (analysis, image)
        }
    }

    /// Runs `basic` on a background queue so several photos can be measured at once without tying up
    /// Swift's shared worker threads, which the image loading would otherwise block while it waits.
    static func basicInBackground(_ asset: PHAsset, wantFeature: Bool, wantFaces: Bool,
                                  isScreenshot: Bool, wantForwardText: Bool = false) async -> (Analysis, CGImage)? {
        await withCheckedContinuation { continuation in
            workQueue.async {
                continuation.resume(returning: basic(asset, wantFeature: wantFeature, wantFaces: wantFaces,
                                                     isScreenshot: isScreenshot, wantForwardText: wantForwardText))
            }
        }
    }

    private static let workQueue = DispatchQueue(label: "roomy.analyse", qos: .utility, attributes: .concurrent)

    /// How many photos are measured at the same time. Leaves a core free so the app stays smooth.
    static var parallelWidth: Int {
        min(4, max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
    }

    /// Apple's on-device aesthetics model (iOS 18+). Returns a 0...1 score and whether it's a "utility" image.
    static func aesthetics(_ image: CGImage) async -> (score: Double, isUtility: Bool)? {
        if #available(iOS 18.0, *) {
            let request = CalculateImageAestheticsScoresRequest()
            guard let obs = try? await request.perform(on: image) else { return nil }
            return ((Double(obs.overallScore) + 1) / 2, obs.isUtility)
        }
        return nil
    }
}
