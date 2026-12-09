import AppKit
import QuickLookThumbnailing

@MainActor
final class Thumbnails {
    private let cache = NSCache<NSString, NSImage>()

    init() {
        cache.countLimit = 800
        cache.totalCostLimit = 128 * 1024 * 1024
    }

    nonisolated static func bucket(_ side: CGFloat) -> Int { side > 320 ? 640 : (side > 160 ? 320 : 160) }

    func image(for entry: AlbumEntry, side: CGFloat, scale: CGFloat) async -> NSImage? {
        let bucket = Self.bucket(side)
        let key = "\(entry.url.path)|\(entry.date.timeIntervalSince1970)|\(bucket)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let request = QLThumbnailGenerator.Request(fileAt: entry.url, size: CGSize(width: bucket, height: bucket), scale: scale, representationTypes: .all)
        guard let image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage,
              !Task.isCancelled else { return nil }
        let rep = image.representations.first
        let pxW = rep.map { $0.pixelsWide } ?? Int(image.size.width * scale)
        let pxH = rep.map { $0.pixelsHigh } ?? Int(image.size.height * scale)
        cache.setObject(image, forKey: key, cost: max(1, pxW * pxH * 4))
        return image
    }
}
