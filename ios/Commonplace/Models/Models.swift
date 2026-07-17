import Foundation
import CoreLocation

// MARK: - Profile / Friend

struct Profile: Codable, Identifiable, Hashable {
    let id: UUID
    var displayName: String
    var avatarURL: String?
    var phone: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case avatarURL = "avatar_url"
        case phone
    }
}

/// A mutual friend (return shape of the `my_friends` RPC).
typealias Friend = Profile

// MARK: - Map items

enum MapItemKind: String, Codable, CaseIterable {
    case photo, review, song
}

/// Common surface for anything rendered on the map.
protocol MapItem: Identifiable {
    var id: UUID { get }
    var kind: MapItemKind { get }
    var authorName: String { get }
    var coordinate: CLLocationCoordinate2D { get }
    var createdAt: Date { get }
}

private let isoFormatter: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()

/// Postgres timestamptz → Date, tolerant of missing fractional seconds.
func parseTimestamp(_ raw: String) -> Date {
    if let d = isoFormatter.date(from: raw) { return d }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: raw) ?? Date()
}

struct PhotoItem: Codable, Identifiable, MapItem {
    let id: UUID
    let authorID: UUID
    let authorName: String
    let authorAvatar: String?
    let lat: Double
    let lng: Double
    let imagePath: String
    let caption: String?
    let placeName: String?
    let createdAtRaw: String

    var kind: MapItemKind { .photo }
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
    var createdAt: Date { parseTimestamp(createdAtRaw) }

    enum CodingKeys: String, CodingKey {
        case id
        case authorID = "author_id"
        case authorName = "author_name"
        case authorAvatar = "author_avatar"
        case lat, lng
        case imagePath = "image_path"
        case caption
        case placeName = "place_name"
        case createdAtRaw = "created_at"
    }
}

struct ReviewItem: Codable, Identifiable, MapItem {
    let id: UUID
    let authorID: UUID
    let authorName: String
    let authorAvatar: String?
    let lat: Double
    let lng: Double
    let placeName: String
    let rating: Int
    let body: String?
    let createdAtRaw: String

    var kind: MapItemKind { .review }
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
    var createdAt: Date { parseTimestamp(createdAtRaw) }

    enum CodingKeys: String, CodingKey {
        case id
        case authorID = "author_id"
        case authorName = "author_name"
        case authorAvatar = "author_avatar"
        case lat, lng
        case placeName = "place_name"
        case rating, body
        case createdAtRaw = "created_at"
    }
}

struct SongDropItem: Codable, Identifiable, MapItem {
    let id: UUID
    let authorID: UUID
    let authorName: String
    let authorAvatar: String?
    let lat: Double
    let lng: Double
    let songTitle: String
    let songArtist: String
    let artworkURL: String?
    let songURL: String?
    let message: String?
    let radiusM: Double
    let placeName: String?
    let createdAtRaw: String

    var kind: MapItemKind { .song }
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lng) }
    var createdAt: Date { parseTimestamp(createdAtRaw) }

    enum CodingKeys: String, CodingKey {
        case id
        case authorID = "author_id"
        case authorName = "author_name"
        case authorAvatar = "author_avatar"
        case lat, lng
        case songTitle = "song_title"
        case songArtist = "song_artist"
        case artworkURL = "artwork_url"
        case songURL = "song_url"
        case message
        case radiusM = "radius_m"
        case placeName = "place_name"
        case createdAtRaw = "created_at"
    }
}

/// Type-erased map annotation used by the map view.
struct AnyMapAnnotation: Identifiable {
    let id: UUID
    let kind: MapItemKind
    let coordinate: CLLocationCoordinate2D
    let title: String
    let subtitle: String
    let photo: PhotoItem?
    let review: ReviewItem?
    let song: SongDropItem?
}
