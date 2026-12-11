#if DEBUG
import Photos
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Test-only: adds made-up photos to the library so every Roomy screen has something to show on the simulator.
/// Compiled into Debug builds only, so it never ships in the App Store version.
enum SampleLibrary {
    struct Shot: Sendable {
        let jpeg: Data
        let date: Date
    }

    /// Adds about 40 photos: look-alike sets, blurry and dark shots, and memories from today in past years.
    /// Returns how many were added.
    static func addSamples() async throws -> Int {
        let shots = await Task.detached(priority: .userInitiated) { makeShots() }.value
        try await PHPhotoLibrary.shared().performChanges {
            for shot in shots {
                let request = PHAssetCreationRequest.forAsset()
                request.creationDate = shot.date
                request.addResource(with: .photo, data: shot.jpeg, options: nil)
            }
        }
        return shots.count
    }

    private static func makeShots() -> [Shot] {
        var shots: [Shot] = []
        let now = Date()
        let day: TimeInterval = 86_400
        let calendar = Calendar.current

        // Look-alikes: 5 sets of 4, each taken a few seconds apart with a tiny shift, like a burst of tries.
        for set in 0..<5 {
            let start = now.addingTimeInterval(-day * Double(3 + set * 9))
            for take in 0..<4 {
                let image = scene(seed: set, hue: Double(set) / 5, shift: CGFloat(take) * 7)
                shots.append(Shot(jpeg: jpeg(image), date: start.addingTimeInterval(Double(take) * 4)))
            }
        }
        // Blurry: 6 shots far apart in time, so they aren't grouped as look-alikes.
        for i in 0..<6 {
            let image = blurred(scene(seed: 20 + i, hue: 0.08 + Double(i) / 7, shift: 0))
            shots.append(Shot(jpeg: jpeg(image), date: now.addingTimeInterval(-day * Double(60 + i * 11))))
        }
        // Dark: 4 near-black pocket shots.
        for i in 0..<4 {
            let image = darkened(scene(seed: 40 + i, hue: 0.6 + Double(i) / 10, shift: 0))
            shots.append(Shot(jpeg: jpeg(image), date: now.addingTimeInterval(-day * Double(130 + i * 13))))
        }
        // On this day: 2 different photos from today's date in each of the past 4 years.
        for years in 1...4 {
            guard let date = calendar.date(byAdding: .year, value: -years, to: now) else { continue }
            for k in 0..<2 {
                let image = scene(seed: 60 + years * 3 + k, hue: Double(years) / 4.5 + Double(k) * 0.1, shift: 0)
                shots.append(Shot(jpeg: jpeg(image), date: date.addingTimeInterval(Double(k) * 3_600)))
            }
        }
        return shots
    }

    // MARK: - Drawing

    private static let size = CGSize(width: 1200, height: 900)

    /// A simple landscape: sky gradient, sun, hills and a few seeded shapes, so feature prints differ per seed.
    private static func scene(seed: Int, hue: Double, shift: CGFloat) -> UIImage {
        var rng = SeededRandom(seed: UInt64(seed) &* 2_654_435_761 &+ 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let top = UIColor(hue: hue.truncatingRemainder(dividingBy: 1), saturation: 0.55, brightness: 0.95, alpha: 1)
            let bottom = UIColor(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.35, brightness: 1, alpha: 1)
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1])!
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])

            // Sun
            UIColor(white: 1, alpha: 0.85).setFill()
            let sunX = CGFloat(rng.next(in: 150...1050)) + shift
            cg.fillEllipse(in: CGRect(x: sunX, y: CGFloat(rng.next(in: 80...260)), width: 150, height: 150))

            // Hills
            for layer in 0..<3 {
                let h = (hue + 0.3 + Double(layer) * 0.05).truncatingRemainder(dividingBy: 1)
                UIColor(hue: h, saturation: 0.5, brightness: 0.75 - Double(layer) * 0.18, alpha: 1).setFill()
                let path = UIBezierPath()
                let base = size.height * (0.55 + CGFloat(layer) * 0.12)
                path.move(to: CGPoint(x: 0, y: size.height))
                path.addLine(to: CGPoint(x: 0, y: base))
                var x: CGFloat = 0
                while x < size.width {
                    let step = CGFloat(rng.next(in: 120...260))
                    path.addQuadCurve(to: CGPoint(x: x + step, y: base + CGFloat(rng.next(in: -60...40))),
                                      controlPoint: CGPoint(x: x + step / 2 + shift, y: base - CGFloat(rng.next(in: 30...120))))
                    x += step
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.close()
                path.fill()
            }

            // Detail: small trees and stones, so the picture has sharp edges for the blur check.
            for _ in 0..<14 {
                let x = CGFloat(rng.next(in: 0...1180)) + shift
                let y = CGFloat(rng.next(in: 560...860))
                let w = CGFloat(rng.next(in: 14...40))
                UIColor(hue: (hue + 0.4).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.3, alpha: 1).setFill()
                cg.fill(CGRect(x: x, y: y - w * 2, width: w / 4, height: w * 2))
                cg.fillEllipse(in: CGRect(x: x - w / 2, y: y - w * 3, width: w * 1.2, height: w * 1.6))
            }

            // Film grain, like a real camera sensor. Flat drawn shapes alone look "blurry" to the sharpness check.
            grain.draw(at: .zero)
        }
    }

    /// One shared sheet of fine speckles, drawn over every scene before any blur or darkening.
    private static let grain: UIImage = {
        var rng = SeededRandom(seed: 0xC0FFEE)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            for _ in 0..<22_000 {
                let light = rng.next(in: 0...1) > 0.5
                cg.setFillColor(UIColor(white: light ? 1 : 0, alpha: CGFloat(rng.next(in: 0.12...0.3))).cgColor)
                cg.fill(CGRect(x: CGFloat(rng.next(in: 0...1197)).rounded(), y: CGFloat(rng.next(in: 0...897)).rounded(),
                               width: 3, height: 3))
            }
        }
    }()

    private static func blurred(_ image: UIImage) -> UIImage {
        guard let input = CIImage(image: image) else { return image }
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = input.clampedToExtent()
        filter.radius = 22
        let context = CIContext()
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let cg = context.createCGImage(output, from: input.extent) else { return image }
        return UIImage(cgImage: cg)
    }

    private static func darkened(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            image.draw(at: .zero)
            UIColor(white: 0, alpha: 0.93).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }

    private static func jpeg(_ image: UIImage) -> Data {
        image.jpegData(compressionQuality: 0.88) ?? Data()
    }
}

/// Small repeatable random numbers, so the same seed always draws the same picture.
private struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }

    mutating func nextRaw() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func next(in range: ClosedRange<Double>) -> Double {
        let unit = Double(nextRaw() % 1_000_000) / 1_000_000
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}
#endif
