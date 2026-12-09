import Foundation
import ImageIO
import CoreServices
import UniformTypeIdentifiers

struct PhotoMeta: Hashable, Sendable {
    var camera: String?
    var focal: String?
    var aperture: String?
    var shutter: String?
    var iso: Int?
    var width = 0
    var height = 0

    var specs: String {
        var parts: [String] = []
        if let focal { parts.append(focal) }
        if let aperture { parts.append(aperture) }
        if let shutter { parts.append(shutter) }
        if let iso { parts.append("ISO \(iso)") }
        return parts.joined(separator: " · ")
    }

    var resolution: String? {
        width > 0 && height > 0 ? "\(width) × \(height)" : nil
    }
}

struct AlbumEntry: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let isFolder: Bool
    let isPackage: Bool
    let date: Date
    var aspect: CGFloat = 1
    var duration: Double?
    var captured: Date?
    var meta: PhotoMeta?
    var measured = false
    var id: URL { url }
    var locked: Bool { isPackage }
    var type: UTType? { isFolder ? nil : UTType(filenameExtension: url.pathExtension) }
    var isVideo: Bool { type?.conforms(to: .audiovisualContent) ?? false }
    var isImage: Bool { type?.conforms(to: .image) ?? false }
    var isMedia: Bool { isImage || isVideo }
    var shot: Date { captured ?? date }
}

struct AlbumFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

enum AlbumFiles {
    private static let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .contentModificationDateKey, .creationDateKey]
    private static let dirKeys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey]

    static func list(_ folder: URL) throws -> [AlbumEntry] {
        let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        return urls.map { url -> AlbumEntry in
            let v = try? url.resourceValues(forKeys: Set(keys))
            let package = v?.isPackage ?? false
            let modified = v?.contentModificationDate ?? .distantPast
            var entry = AlbumEntry(url: url, name: url.lastPathComponent, isFolder: (v?.isDirectory ?? false) && !package && !(v?.isSymbolicLink ?? false),
                                   isPackage: package, date: modified)
            entry.captured = v?.creationDate.map { min($0, modified) }
            entry.measured = !entry.isMedia
            return entry
        }
    }

    static func library(_ root: URL) -> AlbumLibrary {
        AlbumLibrary(subdirectories(root).map(tree))
    }

    private static func tree(_ folder: URL) -> AlbumFolder {
        let subfolders = subdirectories(folder).map(tree)
        return AlbumFolder(url: folder, name: folder.lastPathComponent, children: subfolders.isEmpty ? nil : subfolders)
    }

    private static func subdirectories(_ folder: URL) -> [URL] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: dirKeys,
            options: [.skipsHiddenFiles]
        ) else { return [] }
        let keySet = Set(dirKeys)
        return urls.filter { url in
            let v = try? url.resourceValues(forKeys: keySet)
            return (v?.isDirectory ?? false) && !(v?.isPackage ?? false) && !(v?.isSymbolicLink ?? false)
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func stamp(_ folder: URL) -> Date? {
        var folder = folder
        folder.removeAllCachedResourceValues()
        return (try? folder.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    static func names(in folder: URL) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
    }

    static func measured(_ entry: AlbumEntry) -> AlbumEntry {
        var entry = entry
        entry.measured = true
        guard entry.isMedia else { return entry }
        if entry.isImage, let source = CGImageSourceCreateWithURL(entry.url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let w = props[kCGImagePropertyPixelWidth] as? CGFloat ?? 0, h = props[kCGImagePropertyPixelHeight] as? CGFloat ?? 0
            let turned = (props[kCGImagePropertyOrientation] as? Int).map { (5...8).contains($0) } ?? false
            if w > 0, h > 0 { entry.aspect = turned ? h / w : w / h }
            let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
            let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
            entry.captured = (exif?[kCGImagePropertyExifDateTimeOriginal] as? String).flatMap { CaptureMonth.date(exif: $0) } ?? entry.captured
            entry.meta = extractMeta(exif: exif, tiff: tiff, width: Int(turned ? h : w), height: Int(turned ? w : h))
        } else if let item = MDItemCreateWithURL(kCFAllocatorDefault, entry.url as CFURL) {
            let w = MDItemCopyAttribute(item, kMDItemPixelWidth) as? CGFloat ?? 0, h = MDItemCopyAttribute(item, kMDItemPixelHeight) as? CGFloat ?? 0
            entry.aspect = w > 0 && h > 0 ? w / h : (entry.isVideo ? 16 / 9 : 1)
            entry.duration = MDItemCopyAttribute(item, kMDItemDurationSeconds) as? Double
            entry.captured = MDItemCopyAttribute(item, kMDItemContentCreationDate) as? Date ?? entry.captured
        }
        return entry
    }

    private static func extractMeta(exif: [CFString: Any]?, tiff: [CFString: Any]?, width: Int, height: Int) -> PhotoMeta? {
        let model = (tiff?[kCGImagePropertyTIFFModel] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let camera = model.flatMap { $0.isEmpty ? nil : $0 }
        let focalNum = (exif?[kCGImagePropertyExifFocalLenIn35mmFilm] as? Double)
            ?? (exif?[kCGImagePropertyExifFocalLength] as? Double)
        let focal = focalNum.flatMap { $0 > 0 ? "\(Int($0.rounded()))mm" : nil }
        let fNum = exif?[kCGImagePropertyExifFNumber] as? Double
        let aperture = fNum.flatMap { value -> String? in
            guard value > 0 else { return nil }
            return value.rounded() == value ? "ƒ/\(Int(value))" : String(format: "ƒ/%.1f", value)
        }
        let exp = exif?[kCGImagePropertyExifExposureTime] as? Double
        let shutter = exp.flatMap { value -> String? in
            guard value > 0 else { return nil }
            if value >= 1 { return value.rounded() == value ? "\(Int(value))s" : String(format: "%.1fs", value) }
            let denom = max(1, Int((1 / value).rounded()))
            return "1/\(denom)s"
        }
        let iso = (exif?[kCGImagePropertyExifISOSpeedRatings] as? [Int])?.first
        let meta = PhotoMeta(camera: camera, focal: focal, aperture: aperture, shutter: shutter, iso: iso, width: width, height: height)
        return (camera != nil || !meta.specs.isEmpty || meta.resolution != nil) ? meta : nil
    }
}
