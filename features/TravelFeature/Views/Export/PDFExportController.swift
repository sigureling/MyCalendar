import AppKit
import MapKit
import UniformTypeIdentifiers

@MainActor
enum PDFExportController {
    static func render(tripID: UUID, store: TravelStore) async -> Data? {
        guard let content = TripPDFContent.make(store: store, tripID: tripID) else { return nil }
        let map = await routeMapImage(places: store.itinerary(in: tripID).map(\.place),
                                      modes: store.activeSegments(in: tripID).map(\.mode), size: TripPDFRenderer.mapSize)
        return TripPDFRenderer(content: content, mapImage: map).render()
    }

    static func export(tripID: UUID, store: TravelStore) async throws -> URL? {
        guard let trip = store.trip(tripID), let data = await render(tripID: tripID, store: store) else { return nil }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = (trip.name.isEmpty ? "旅行" : trip.name)
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-") + ".pdf"
        panel.title = "导出旅行 PDF"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        try data.write(to: url, options: .atomic)
        return url
    }

    static func routeMapImage(places: [Place], modes: [TransportMode?], size: CGSize) async -> CGImage? {
        guard let rect = MapFit.rect(places.map(\.coordinate), paddingRatio: 0.18) else { return nil }
        let options = MKMapSnapshotter.Options()
        options.mapRect = rect
        options.size = size
        options.appearance = NSAppearance(named: .aqua)
        let config = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        config.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = config

        let snapshot: MKMapSnapshotter.Snapshot
        do {
            snapshot = try await MKMapSnapshotter(options: options).start()
        } catch {
            return nil
        }

        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = context

        snapshot.image.draw(in: CGRect(origin: .zero, size: size))

        let points = places.map { snapshot.point(for: $0.coordinate) }

        for i in 0..<max(0, points.count - 1) {
            let path = NSBezierPath()
            path.move(to: points[i])
            path.line(to: points[i + 1])
            path.lineCapStyle = .round
            path.lineWidth = 6
            NSColor.white.withAlphaComponent(0.9).setStroke()
            path.stroke()
            path.lineWidth = 3
            if i < modes.count, modes[i] == .flight {
                path.setLineDash([7, 6], count: 2, phase: 0)
            }
            TripPDFRenderer.accent.setStroke()
            path.stroke()
        }

        for (i, point) in points.enumerated() {
            let r: CGFloat = 11
            let circle = NSBezierPath(ovalIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
            TripPDFRenderer.stopColor(i).setFill()
            circle.fill()
            circle.lineWidth = 2
            NSColor.white.setStroke()
            circle.stroke()
            let label = NSAttributedString(string: "\(i + 1)", attributes: [
                .font: NSFont.systemFont(ofSize: i + 1 > 9 ? 9 : 11, weight: .bold),
                .foregroundColor: NSColor.white,
            ])
            let s = label.size()
            label.draw(at: CGPoint(x: point.x - s.width / 2, y: point.y - s.height / 2))
        }

        context.flushGraphics()
        return rep.cgImage
    }
}
