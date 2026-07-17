import SwiftUI
import CoreLocation

struct CreateReviewView: View {
    let coordinate: CLLocationCoordinate2D?
    let onComplete: () -> Void

    @ObservedObject private var location = LocationManager.shared
    @State private var placeName = ""
    @State private var rating = 4
    @State private var body_ = ""
    @State private var pin: CLLocationCoordinate2D?
    @State private var isSaving = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Place") {
                TextField("Restaurant or spot name", text: $placeName)
            }
            Section("Rating") {
                Picker("Rating", selection: $rating) {
                    ForEach(1...5, id: \.self) { Text("\($0) ★").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section("Review") {
                TextField("What did you think?", text: $body_, axis: .vertical).lineLimit(3...8)
            }
            Section("Location") {
                LocationField(pin: $pin, fallback: coordinate)
            }
            if let error { Text(error).foregroundStyle(.red) }
        }
        .navigationTitle("New review")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Post") { Task { await save() } }
                    .disabled(placeName.trimmingCharacters(in: .whitespaces).isEmpty || pin == nil || isSaving)
            }
        }
        .onAppear { if pin == nil { pin = coordinate ?? location.currentLocation?.coordinate } }
    }

    private func save() async {
        guard let pin else { return }
        isSaving = true; error = nil
        defer { isSaving = false }
        do {
            try await ContentService.createReview(
                coordinate: pin,
                placeName: placeName.trimmingCharacters(in: .whitespaces),
                rating: rating,
                body: body_.isEmpty ? nil : body_)
            onComplete()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
