import Photos
import SwiftUI

/// Shared caching image manager for thumbnails and full-screen cards.
@MainActor
final class Thumbnails {
    static let shared = Thumbnails()
    let manager = PHCachingImageManager()

    /// `size` is in points and `scale` is the screen's pixels per point, so an iPad or a zoomed display gets
    /// sharp images without fetching more pixels than it can show.
    func image(for id: String, size: CGSize, scale: CGFloat,
               contentMode: PHImageContentMode = .aspectFill) async -> UIImage? {
        guard size.width > 0, size.height > 0, let asset = PhotoLibrary.assets(withIds: [id]).first else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true // iCloud originals
        options.resizeMode = .fast
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let request = RequestBox()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { cont in
                var resumed = false
                var preview: UIImage?
                request.id = manager.requestImage(for: asset, targetSize: target, contentMode: contentMode, options: options) { image, info in
                    guard !resumed else { return }
                    let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                    if degraded, image != nil {
                        // Opportunistic delivery sends a quick low-quality image first; hold it in case the
                        // full one can't be fetched (offline and only in iCloud).
                        preview = image
                        return
                    }
                    resumed = true
                    cont.resume(returning: image ?? preview)
                }
            }
        } onCancel: {
            // A cell scrolled away or resized: stop fetching what nobody will see.
            Task { @MainActor in
                if let id = request.id { Thumbnails.shared.manager.cancelImageRequest(id) }
            }
        }
    }
}

private final class RequestBox: @unchecked Sendable {
    var id: PHImageRequestID?
}

/// An async thumbnail view. Loads again when its size changes enough to matter, like rotating an iPad or
/// resizing a Split View window, so photos never stay blurry after the layout grows.
struct AssetImage: View {
    let id: String
    var contentMode: ContentMode = .fill
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    private struct Request: Hashable {
        let id: String
        let width: Int
        let height: Int
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.roomySurface2
                if let image {
                    Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: Request(id: id, width: Self.bucket(geo.size.width), height: Self.bucket(geo.size.height))) {
                guard geo.size.width > 0, geo.size.height > 0 else { return }
                let img = await Thumbnails.shared.image(for: id, size: geo.size, scale: displayScale,
                                                        contentMode: contentMode == .fill ? .aspectFill : .aspectFit)
                guard !Task.isCancelled, let img else { return }
                withAnimation(.easeOut(duration: 0.15)) { image = img }
            }
        }
    }

    /// Rounds a length up to the next 64 points, so small layout wobbles don't refetch.
    private static func bucket(_ length: CGFloat) -> Int {
        guard length.isFinite, length > 0 else { return 0 }
        return Int((length / 64).rounded(.up)) * 64
    }
}
