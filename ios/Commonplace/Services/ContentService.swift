import Foundation
import CoreLocation
import Supabase

/// Reads friends' content and creates new items via RPCs.
enum ContentService {
    // MARK: Reads

    static func fetchPhotos() async throws -> [PhotoItem] {
        try await Supa.client.from("v_photos").select().order("created_at", ascending: false).execute().value
    }

    static func fetchReviews() async throws -> [ReviewItem] {
        try await Supa.client.from("v_reviews").select().order("created_at", ascending: false).execute().value
    }

    static func fetchSongDrops() async throws -> [SongDropItem] {
        try await Supa.client.from("v_song_drops").select().order("created_at", ascending: false).execute().value
    }

    /// Public URL for a stored photo path in the `photos` bucket.
    static func publicPhotoURL(path: String) -> URL? {
        try? Supa.client.storage.from("photos").getPublicURL(path: path)
    }

    // MARK: Writes

    static func createPhoto(coordinate: CLLocationCoordinate2D, imagePath: String,
                            caption: String?, placeName: String?) async throws {
        let params = CreatePhotoParams(lat: coordinate.latitude, lng: coordinate.longitude,
                                       imagePath: imagePath, caption: caption, placeName: placeName)
        _ = try await Supa.client.rpc("create_photo", params: params).execute()
    }

    static func createReview(coordinate: CLLocationCoordinate2D, placeName: String,
                             rating: Int, body: String?) async throws {
        let params = CreateReviewParams(lat: coordinate.latitude, lng: coordinate.longitude,
                                        placeName: placeName, rating: rating, body: body)
        _ = try await Supa.client.rpc("create_review", params: params).execute()
    }

    static func createSongDrop(coordinate: CLLocationCoordinate2D, title: String, artist: String,
                               artworkURL: String?, songURL: String?, message: String?,
                               radiusM: Double, placeName: String?) async throws {
        let params = CreateSongDropParams(
            lat: coordinate.latitude, lng: coordinate.longitude,
            songTitle: title, songArtist: artist, artworkURL: artworkURL, songURL: songURL,
            message: message, radiusM: radiusM, placeName: placeName)
        _ = try await Supa.client.rpc("create_song_drop", params: params).execute()
    }

    // MARK: Song-drop geofencing

    static func undeliveredSongDropsNear(_ coordinate: CLLocationCoordinate2D,
                                         radiusM: Double = 5000) async throws -> [SongDropItem] {
        let params = NearParams(lat: coordinate.latitude, lng: coordinate.longitude, radiusM: radiusM)
        return try await Supa.client.rpc("undelivered_song_drops_near", params: params).execute().value
    }

    static func markSongDropDelivered(_ id: UUID) async throws {
        _ = try await Supa.client.rpc("mark_song_drop_delivered", params: MarkParams(dropID: id)).execute()
    }
}

// MARK: - RPC parameter payloads

private struct CreatePhotoParams: Encodable, Sendable {
    let lat, lng: Double
    let imagePath: String
    let caption, placeName: String?
    enum CodingKeys: String, CodingKey {
        case lat, lng
        case imagePath = "image_path"
        case caption
        case placeName = "place_name"
    }
}

private struct CreateReviewParams: Encodable, Sendable {
    let lat, lng: Double
    let placeName: String
    let rating: Int
    let body: String?
    enum CodingKeys: String, CodingKey {
        case lat, lng
        case placeName = "place_name"
        case rating, body
    }
}

private struct CreateSongDropParams: Encodable, Sendable {
    let lat, lng: Double
    let songTitle, songArtist: String
    let artworkURL, songURL, message: String?
    let radiusM: Double
    let placeName: String?
    enum CodingKeys: String, CodingKey {
        case lat, lng
        case songTitle = "song_title"
        case songArtist = "song_artist"
        case artworkURL = "artwork_url"
        case songURL = "song_url"
        case message
        case radiusM = "radius_m"
        case placeName = "place_name"
    }
}

private struct NearParams: Encodable, Sendable {
    let lat, lng, radiusM: Double
    enum CodingKeys: String, CodingKey {
        case lat = "in_lat"
        case lng = "in_lng"
        case radiusM = "in_radius_m"
    }
}

private struct MarkParams: Encodable, Sendable {
    let dropID: UUID
    enum CodingKeys: String, CodingKey { case dropID = "drop_id" }
}
