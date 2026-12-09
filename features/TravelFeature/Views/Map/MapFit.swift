import MapKit
import SwiftUI

enum MapFit {
    static let defaultRegion = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 51.5, longitude: 8),
        span: MKCoordinateSpan(latitudeDelta: 28, longitudeDelta: 40)
    )

    static func position(_ coords: [CLLocationCoordinate2D]) -> MapCameraPosition? {
        rect(coords).map { .rect($0) }
    }

    static func rect(_ coords: [CLLocationCoordinate2D], paddingRatio: Double = 0.25) -> MKMapRect? {
        guard !coords.isEmpty else { return nil }
        if coords.count == 1 {
            let region = MKCoordinateRegion(center: coords[0], span: MKCoordinateSpan(latitudeDelta: 2, longitudeDelta: 3))
            return mapRect(for: region)
        }
        var rect = MKMapRect.null
        for c in coords {
            rect = rect.union(MKMapRect(origin: MKMapPoint(c), size: MKMapSize(width: 0, height: 0)))
        }
        let latitudes = coords.map(\.latitude)
        let midLatitude = ((latitudes.min() ?? 0) + (latitudes.max() ?? 0)) / 2
        let minSize = MKMapPointsPerMeterAtLatitude(midLatitude) * 20_000
        let w = max(rect.size.width, minSize), h = max(rect.size.height, minSize)
        rect = MKMapRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        return rect.insetBy(dx: -w * paddingRatio, dy: -h * paddingRatio)
    }

    static func mapRect(for region: MKCoordinateRegion) -> MKMapRect {
        let a = MKMapPoint(CLLocationCoordinate2D(latitude: region.center.latitude + region.span.latitudeDelta / 2,
                                                  longitude: region.center.longitude - region.span.longitudeDelta / 2))
        let b = MKMapPoint(CLLocationCoordinate2D(latitude: region.center.latitude - region.span.latitudeDelta / 2,
                                                  longitude: region.center.longitude + region.span.longitudeDelta / 2))
        return MKMapRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    static func midpoint(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        let p = MKMapPoint(a), q = MKMapPoint(b)
        return MKMapPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2).coordinate
    }
}
