import SwiftUI
import MapKit

struct MapScreen: View {
    @EnvironmentObject private var mapStore: MapStore
    @EnvironmentObject private var location: LocationManager

    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var selected: AnyMapAnnotation?
    @State private var showCompose = false
    @State private var didFrameContent = false

    var body: some View {
        NavigationStack {
            Map(position: $camera) {
                UserAnnotation()
                ForEach(mapStore.annotations) { ann in
                    Annotation(ann.title, coordinate: ann.coordinate) {
                        ItemMarker(kind: ann.kind)
                            .onTapGesture { selected = ann }
                    }
                }
            }
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            .overlay(alignment: .top) { KindFilterBar() }
            .overlay { emptyStateOverlay }
            .overlay(alignment: .bottomTrailing) { composeButton }
            .onChange(of: mapStore.annotations.count) { _, _ in frameContentIfNeeded() }
            .sheet(item: $selected) { ann in
                MapItemDetailView(annotation: ann)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showCompose) {
                ComposeSheet(defaultCoordinate: location.currentLocation?.coordinate)
                    .presentationDetents([.medium])
            }
            .navigationTitle("Commonplace")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await mapStore.refresh() }
            .task { await mapStore.refresh() }
        }
    }

    private var composeButton: some View {
        Button {
            showCompose = true
        } label: {
            Image(systemName: "plus")
                .font(.title2.bold())
                .frame(width: 56, height: 56)
                .background(.tint, in: Circle())
                .foregroundStyle(.white)
                .shadow(radius: 4, y: 2)
        }
        .padding(20)
    }

    @ViewBuilder private var emptyStateOverlay: some View {
        if mapStore.annotations.isEmpty && !mapStore.isLoading {
            VStack(spacing: 10) {
                Image(systemName: "map")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text("Nothing here yet")
                    .font(.headline)
                Text("Tap ")
                    .foregroundStyle(.secondary)
                + Text(Image(systemName: "plus.circle.fill")).foregroundStyle(.tint)
                + Text(" to leave a photo, review, or song — or connect contacts to see friends' spots.")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 320)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            .padding(40)
            .allowsHitTesting(false)
        }
    }

    /// Frames all annotations once, so content is visible even without a location fix.
    private func frameContentIfNeeded() {
        guard !didFrameContent, location.currentLocation == nil else { return }
        let coords = mapStore.annotations.map(\.coordinate)
        guard !coords.isEmpty else { return }
        didFrameContent = true
        let lats = coords.map(\.latitude), lngs = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: (lats.min()! + lats.max()!) / 2,
            longitude: (lngs.min()! + lngs.max()!) / 2)
        let span = MKCoordinateSpan(
            latitudeDelta: max((lats.max()! - lats.min()!) * 1.4, 0.02),
            longitudeDelta: max((lngs.max()! - lngs.min()!) * 1.4, 0.02))
        withAnimation {
            camera = .region(MKCoordinateRegion(center: center, span: span))
        }
    }
}

/// Colored map marker per item kind.
struct ItemMarker: View {
    let kind: MapItemKind
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)
            .padding(8)
            .background(color, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(radius: 2)
    }
    private var symbol: String {
        switch kind {
        case .photo: return "camera.fill"
        case .review: return "fork.knife"
        case .song: return "music.note"
        }
    }
    private var color: Color {
        switch kind {
        case .photo: return .blue
        case .review: return .orange
        case .song: return .purple
        }
    }
}

private struct KindFilterBar: View {
    @EnvironmentObject private var mapStore: MapStore
    var body: some View {
        HStack(spacing: 8) {
            ForEach(MapItemKind.allCases, id: \.self) { kind in
                let on = mapStore.visibleKinds.contains(kind)
                Button {
                    if on { mapStore.visibleKinds.remove(kind) }
                    else { mapStore.visibleKinds.insert(kind) }
                } label: {
                    Label(label(kind), systemImage: icon(kind))
                        .font(.caption.bold())
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(on ? Color.accentColor : Color(.systemBackground),
                                    in: Capsule())
                        .foregroundStyle(on ? .white : .primary)
                }
            }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.top, 8)
    }
    private func label(_ k: MapItemKind) -> String {
        switch k { case .photo: "Photos"; case .review: "Reviews"; case .song: "Songs" }
    }
    private func icon(_ k: MapItemKind) -> String {
        switch k { case .photo: "camera"; case .review: "fork.knife"; case .song: "music.note" }
    }
}
