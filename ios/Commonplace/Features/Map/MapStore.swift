import Foundation
import CoreLocation

/// Loads friends' content and exposes it as unified map annotations.
@MainActor
final class MapStore: ObservableObject {
    @Published private(set) var photos: [PhotoItem] = []
    @Published private(set) var reviews: [ReviewItem] = []
    @Published private(set) var songDrops: [SongDropItem] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    /// Which item kinds are currently shown on the map.
    @Published var visibleKinds: Set<MapItemKind> = Set(MapItemKind.allCases)

    var annotations: [AnyMapAnnotation] {
        var out: [AnyMapAnnotation] = []
        if visibleKinds.contains(.photo) {
            out += photos.map {
                AnyMapAnnotation(id: $0.id, kind: .photo, coordinate: $0.coordinate,
                                 title: $0.placeName ?? "Photo", subtitle: $0.authorName,
                                 photo: $0, review: nil, song: nil)
            }
        }
        if visibleKinds.contains(.review) {
            out += reviews.map {
                AnyMapAnnotation(id: $0.id, kind: .review, coordinate: $0.coordinate,
                                 title: $0.placeName, subtitle: "\($0.rating)★ · \($0.authorName)",
                                 photo: nil, review: $0, song: nil)
            }
        }
        if visibleKinds.contains(.song) {
            out += songDrops.map {
                AnyMapAnnotation(id: $0.id, kind: .song, coordinate: $0.coordinate,
                                 title: $0.songTitle, subtitle: $0.authorName,
                                 photo: nil, review: nil, song: $0)
            }
        }
        return out
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let p = ContentService.fetchPhotos()
            async let r = ContentService.fetchReviews()
            async let s = ContentService.fetchSongDrops()
            let (photos, reviews, songs) = try await (p, r, s)
            self.photos = photos
            self.reviews = reviews
            self.songDrops = songs
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
