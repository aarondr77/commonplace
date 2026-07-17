import SwiftUI
import CoreLocation

/// Entry point for creating content. Lets the user pick what to leave on the map.
struct ComposeSheet: View {
    let defaultCoordinate: CLLocationCoordinate2D?
    @EnvironmentObject private var mapStore: MapStore
    @Environment(\.dismiss) private var dismiss

    private func finish() {
        Task { await mapStore.refresh() }
        dismiss()
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        CreatePhotoView(coordinate: defaultCoordinate, onComplete: finish)
                    } label: {
                        ComposeRow(icon: "camera.fill", tint: .blue,
                                   title: "Take a photo",
                                   subtitle: "Pin a moment where it happened")
                    }
                    NavigationLink {
                        CreateReviewView(coordinate: defaultCoordinate, onComplete: finish)
                    } label: {
                        ComposeRow(icon: "fork.knife", tint: .orange,
                                   title: "Leave a review",
                                   subtitle: "Rate a spot for your friends")
                    }
                    NavigationLink {
                        CreateSongDropView(coordinate: defaultCoordinate, onComplete: finish)
                    } label: {
                        ComposeRow(icon: "music.note", tint: .purple,
                                   title: "Drop a song",
                                   subtitle: "A friend gets notified when they arrive here")
                    }
                }
            }
            .navigationTitle("Add to the map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

private struct ComposeRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3).foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(tint, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}
