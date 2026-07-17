import SwiftUI
import MapKit

/// A small draggable map used to confirm/fine-tune where an item is pinned.
/// The center of the map is the chosen coordinate (a fixed crosshair marks it).
struct LocationPreview: View {
    @Binding var coordinate: CLLocationCoordinate2D
    @State private var camera: MapCameraPosition

    init(coordinate: Binding<CLLocationCoordinate2D>) {
        _coordinate = coordinate
        _camera = State(initialValue: .region(MKCoordinateRegion(
            center: coordinate.wrappedValue,
            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005))))
    }

    var body: some View {
        Map(position: $camera)
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                Image(systemName: "mappin")
                    .font(.title)
                    .foregroundStyle(.red)
                    .shadow(radius: 2)
            }
            .overlay(alignment: .bottom) {
                Text("Drag the map to adjust the pin")
                    .font(.caption2).padding(4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(6)
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                coordinate = context.region.center
            }
    }
}
