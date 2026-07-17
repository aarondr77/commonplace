import SwiftUI
import CoreLocation

struct CreateSongDropView: View {
    let coordinate: CLLocationCoordinate2D?
    let onComplete: () -> Void

    @ObservedObject private var location = LocationManager.shared
    @State private var query = ""
    @State private var results: [SongResult] = []
    @State private var selected: SongResult?
    @State private var message = ""
    @State private var radius: Double = 120
    @State private var pin: CLLocationCoordinate2D?
    @State private var isSearching = false
    @State private var isSaving = false
    @State private var error: String?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        Form {
            Section("Song") {
                if let selected {
                    SelectedSongRow(song: selected) { self.selected = nil }
                } else {
                    TextField("Search a song or artist", text: $query)
                        .onChange(of: query) { _, newValue in scheduleSearch(newValue) }
                    if isSearching { ProgressView() }
                    ForEach(results) { song in
                        Button { select(song) } label: { SongResultRow(song: song) }
                            .buttonStyle(.plain)
                    }
                }
            }

            Section("Note for your friend") {
                TextField("Why they'll love it here…", text: $message, axis: .vertical).lineLimit(2...5)
            }

            Section("Trigger radius") {
                VStack(alignment: .leading) {
                    Text("\(Int(radius)) m").font(.subheadline).foregroundStyle(.secondary)
                    Slider(value: $radius, in: 50...400, step: 10)
                    Text("A friend gets notified when they come within this distance.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Location") {
                LocationField(pin: $pin, fallback: coordinate)
            }

            if let error { Text(error).foregroundStyle(.red) }
        }
        .navigationTitle("Drop a song")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Drop") { Task { await save() } }
                    .disabled(selected == nil || pin == nil || isSaving)
            }
        }
        .onAppear { if pin == nil { pin = coordinate ?? location.currentLocation?.coordinate } }
    }

    private func scheduleSearch(_ term: String) {
        searchTask?.cancel()
        guard term.count >= 2 else { results = []; return }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)   // debounce
            if Task.isCancelled { return }
            await runSearch(term)
        }
    }

    private func runSearch(_ term: String) async {
        isSearching = true
        defer { isSearching = false }
        do { results = try await MusicSearchService.search(term) }
        catch { /* keep previous results on transient error */ }
    }

    private func select(_ song: SongResult) {
        selected = song
        results = []
        query = ""
    }

    private func save() async {
        guard let selected, let pin else { return }
        isSaving = true; error = nil
        defer { isSaving = false }
        do {
            try await ContentService.createSongDrop(
                coordinate: pin,
                title: selected.title, artist: selected.artist,
                artworkURL: selected.artworkURL, songURL: selected.storeURL,
                message: message.isEmpty ? nil : message,
                radiusM: radius, placeName: nil)
            onComplete()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct SongResultRow: View {
    let song: SongResult
    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: song.artworkURL, size: 44)
            VStack(alignment: .leading) {
                Text(song.title).font(.body)
                Text(song.artist).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct SelectedSongRow: View {
    let song: SongResult
    let onClear: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: song.artworkURL, size: 52)
            VStack(alignment: .leading) {
                Text(song.title).font(.headline)
                Text(song.artist).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onClear) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
        }
    }
}

private struct Artwork: View {
    let url: String?
    let size: CGFloat
    var body: some View {
        Group {
            if let url, let u = URL(string: url) {
                AsyncImage(url: u) { $0.resizable().scaledToFill() } placeholder: { Color(.systemGray5) }
            } else {
                Image(systemName: "music.note").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGray6))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
