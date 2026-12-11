import Photos
import SwiftUI

/// Shared caching image manager for thumbnails and full-screen cards.
@MainActor
final class Thumbnails {
    static let shared = Thumbnails()
    let manager = PHCachingImageManager()

    func image(for id: String, size: CGSize, contentMode: PHImageContentMode = .aspectFill) async -> UIImage? {
        guard let asset = PhotoLibrary.assets(withIds: [id]).first else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true // iCloud originals
        options.resizeMode = .fast
        let scale = UIScreen.main.scale
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return await withCheckedContinuation { cont in
            var resumed = false
            manager.requestImage(for: asset, targetSize: target, contentMode: contentMode, options: options) { image, info in
                let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                // Opportunistic delivery can call twice; resume once, preferring the full-quality image.
                if !degraded || image == nil, !resumed { resumed = true; cont.resume(returning: image) }
            }
        }
    }
}

/// An async thumbnail view.
struct AssetImage: View {
    let id: String
    var contentMode: ContentMode = .fill
    @State private var image: UIImage?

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
            .task(id: id) {
                let img = await Thumbnails.shared.image(for: id, size: geo.size,
                                                        contentMode: contentMode == .fill ? .aspectFill : .aspectFit)
                withAnimation(.easeOut(duration: 0.15)) { image = img }
            }
        }
    }
}
