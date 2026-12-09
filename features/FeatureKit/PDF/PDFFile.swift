import AppKit
import PDFKit
import UniformTypeIdentifiers

public struct TOCEntry: Sendable {
    public var title: String
    public var chapter: Int
    public var level = 0
}

public struct PDFFileError: LocalizedError {
    public let message: String
    init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

@MainActor
public enum PDFFile {
    public static func open(_ url: URL) throws -> PDFDocument {
        try checked(PDFDocument(url: url), name: url.lastPathComponent)
    }

    public static func open(data: Data, name: String) throws -> PDFDocument {
        try checked(PDFDocument(data: data), name: name)
    }

    private static func checked(_ document: PDFDocument?, name: String) throws -> PDFDocument {
        guard let document, document.pageCount > 0 else { throw PDFFileError("PDF 无法打开：\(name)") }
        return document
    }

    nonisolated public static func attribute(_ document: PDFDocument, _ key: PDFDocumentAttribute) -> String? {
        guard let value = (document.documentAttributes?[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }

    public static func outline(_ document: PDFDocument) -> [TOCEntry] {
        guard let root = document.outlineRoot else { return [] }
        func walk(_ node: PDFOutline, level: Int) -> [TOCEntry] {
            (0..<node.numberOfChildren).flatMap { i -> [TOCEntry] in
                guard let child = node.child(at: i) else { return [] }
                let own = child.destination?.page.map { TOCEntry(title: child.label ?? "", chapter: document.index(for: $0), level: level) }
                return (own.map { [$0] } ?? []) + walk(child, level: level + 1)
            }
        }
        return walk(root, level: 0).filter { !$0.title.isEmpty }
    }

    public static func thumbnailPNG(_ document: PDFDocument, size: NSSize) -> Data? {
        guard let page = document.page(at: 0) else { return nil }
        let image = page.thumbnail(of: size, for: .cropBox)
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    public static func pick(prompt: String? = nil) -> [URL] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if let prompt { panel.prompt = prompt }
        return panel.runModal() == .OK ? panel.urls : []
    }
}
