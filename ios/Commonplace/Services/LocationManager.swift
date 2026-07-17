import Foundation
import CoreLocation

/// Wraps CLLocationManager: authorization, current location, and geofence monitoring.
@MainActor
final class LocationManager: NSObject, ObservableObject {
    static let shared = LocationManager()

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var currentLocation: CLLocation?

    /// Called (with a song-drop id) when the user enters a monitored region.
    var onRegionEntered: ((UUID) -> Void)?
    /// Called when a fresh location arrives — used to refresh nearby geofences.
    var onSignificantLocation: ((CLLocation) -> Void)?

    private let manager = CLLocationManager()

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.allowsBackgroundLocationUpdates = false
        manager.pausesLocationUpdatesAutomatically = true
    }

    func requestWhenInUse() { manager.requestWhenInUseAuthorization() }

    /// "Always" is required for background geofence entry notifications.
    func requestAlways() { manager.requestAlwaysAuthorization() }

    func startUpdating() {
        manager.startUpdatingLocation()
        // Wakes the app on meaningful moves so we can refresh geofences in the background.
        manager.startMonitoringSignificantLocationChanges()
    }

    func stopUpdating() {
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
    }

    func requestOneShotLocation() { manager.requestLocation() }

    /// Replaces the set of monitored song-drop regions (max 20 enforced by iOS).
    func updateMonitoredRegions(_ drops: [SongDropItem]) {
        for region in manager.monitoredRegions {
            manager.stopMonitoring(for: region)
        }
        for drop in drops.prefix(20) {
            let region = CLCircularRegion(
                center: drop.coordinate,
                radius: max(50, min(drop.radiusM, 400)),   // clamp to CL-friendly range
                identifier: drop.id.uuidString
            )
            region.notifyOnEntry = true
            region.notifyOnExit = false
            manager.startMonitoring(for: region)
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse
                || manager.authorizationStatus == .authorizedAlways {
                self.startUpdating()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            self.currentLocation = loc
            self.onSignificantLocation?(loc)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard let id = UUID(uuidString: region.identifier) else { return }
        Task { @MainActor in self.onRegionEntered?(id) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Non-fatal; location will retry.
    }
}
