import Foundation

/// A song result from the public iTunes Search API (no auth/entitlement required).
struct SongResult: Identifiable, Hashable {
    let id: Int
    let title: String
    let artist: String
    let artworkURL: String?
    let storeURL: String?
}

/// Searches Apple's public catalog so users can attach real song metadata + artwork.
enum MusicSearchService {
    static func search(_ term: String) async throws -> [SongResult] {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            .init(name: "term", value: trimmed),
            .init(name: "entity", value: "song"),
            .init(name: "limit", value: "20")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let decoded = try JSONDecoder().decode(ITunesResponse.self, from: data)
        return decoded.results.map {
            SongResult(
                id: $0.trackId,
                title: $0.trackName,
                artist: $0.artistName,
                // Ask for higher-res artwork by swapping the size suffix.
                artworkURL: $0.artworkUrl100?.replacingOccurrences(of: "100x100", with: "300x300"),
                storeURL: $0.trackViewUrl)
        }
    }

    private struct ITunesResponse: Decodable { let results: [Track] }
    private struct Track: Decodable {
        let trackId: Int
        let trackName: String
        let artistName: String
        let artworkUrl100: String?
        let trackViewUrl: String?
    }
}
