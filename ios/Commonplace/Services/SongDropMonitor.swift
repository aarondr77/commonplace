import Foundation
import CoreLocation

/// Coordinates background song-drop delivery:
///  1. As the user moves, fetch the nearest undelivered friend song drops.
///  2. Register them as geofences (max 20).
///  3. On entry, present a local notification and mark the drop delivered.
@MainActor
final class SongDropMonitor: ObservableObject {
    static let shared = SongDropMonitor()

    private let location = LocationManager.shared
    private var knownDrops: [UUID: SongDropItem] = [:]
    private var lastRefresh: Date = .distantPast
    private var refreshing = false

    func start() {
        location.onSignificantLocation = { [weak self] loc in
            Task { await self?.refreshGeofences(around: loc.coordinate) }
        }
        location.onRegionEntered = { [weak self] id in
            Task { await self?.handleEntry(dropID: id) }
        }
        if let loc = location.currentLocation {
            Task { await refreshGeofences(around: loc.coordinate) }
        }
    }

    /// Refreshes nearby geofences, throttled to avoid hammering the network.
    func refreshGeofences(around coordinate: CLLocationCoordinate2D, force: Bool = false) async {
        if refreshing { return }
        if !force, Date().timeIntervalSince(lastRefresh) < 60 { return }
        refreshing = true
        defer { refreshing = false }
        do {
            let drops = try await ContentService.undeliveredSongDropsNear(coordinate)
            knownDrops = Dictionary(uniqueKeysWithValues: drops.map { ($0.id, $0) })
            location.updateMonitoredRegions(drops)
            lastRefresh = Date()
        } catch {
            // Ignore transient errors; will retry on next location update.
        }
    }

    private func handleEntry(dropID: UUID) async {
        guard let drop = knownDrops[dropID] else {
            // We entered a region we no longer have details for; refresh and bail.
            if let loc = location.currentLocation {
                await refreshGeofences(around: loc.coordinate, force: true)
            }
            return
        }
        NotificationManager.shared.presentSongDrop(drop)
        try? await ContentService.markSongDropDelivered(dropID)
        knownDrops[dropID] = nil
    }
}
