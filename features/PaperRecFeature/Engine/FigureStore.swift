import Foundation
import PDFKit

actor FigureStore {
    static let shared = FigureStore()
    private let cache = NSCache<NSString, NSArray>()

    init() { cache.countLimit = 80 }

    func figures(_ path: String, limit: Int = 4, pixelHeight: CGFloat = 200) -> [CGImage] {
        if let hit = cache.object(forKey: path as NSString) as? [CGImage] { return hit }
        var images: [CGImage] = []
        if let document = PDFDocument(url: URL(fileURLWithPath: path)) {
            for index in 0..<min(document.pageCount, 20) where images.count < limit {
                guard let page = document.page(at: index) else { continue }
                let lines = (page.selection(for: page.bounds(for: .cropBox))?.selectionsByLine() ?? []).compactMap { line -> TextLine? in
                    guard let text = line.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
                    return TextLine(text: text, frame: line.bounds(for: page))
                }
                for region in FigureLayout.regions(lines: lines) where images.count < limit {
                    if let image = Self.render(page, region, pixelHeight: pixelHeight) { images.append(image) }
                }
            }
        }
        cache.setObject(images as NSArray, forKey: path as NSString)
        return images
    }

    private static func render(_ page: PDFPage, _ region: CGRect, pixelHeight: CGFloat) -> CGImage? {
        let scale = pixelHeight / region.height
        guard let context = CGContext(data: nil, width: Int(region.width * scale), height: Int(pixelHeight), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -region.minX, y: -region.minY)
        page.draw(with: .cropBox, to: context)
        return context.makeImage()
    }
}
