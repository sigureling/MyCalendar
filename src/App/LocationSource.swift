import Foundation
import CoreLocation

@MainActor
protocol PositionSource: AnyObject {
    func start(_ completion: @escaping (CLLocationCoordinate2D?) -> Void)
}

@MainActor
final class LocationSource: NSObject, PositionSource, @preconcurrency CLLocationManagerDelegate {
    private lazy var manager: CLLocationManager = {
        let value = CLLocationManager()
        value.desiredAccuracy = kCLLocationAccuracyKilometer
        value.delegate = self
        return value
    }()
    private var completion: ((CLLocationCoordinate2D?) -> Void)?
    private var requested = false
    private var authorizationRequested = false

    func start(_ completion: @escaping (CLLocationCoordinate2D?) -> Void) {
        self.completion = completion
        authorize()
    }

    private func authorize() {
        guard completion != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            guard !authorizationRequested else { return }
            authorizationRequested = true
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            guard !requested else { return }
            requested = true
            manager.requestLocation()
        default: finish(nil)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { authorize() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last(where: { $0.horizontalAccuracy >= 0 })?.coordinate)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(nil) }

    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        let callback = completion
        completion = nil
        manager.stopUpdatingLocation()
        callback?(coordinate)
    }
}
