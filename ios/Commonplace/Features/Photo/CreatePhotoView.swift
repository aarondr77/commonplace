import SwiftUI
import UIKit
import CoreLocation

struct CreatePhotoView: View {
    let coordinate: CLLocationCoordinate2D?
    let onComplete: () -> Void

    @ObservedObject private var location = LocationManager.shared
    @State private var image: UIImage?
    @State private var caption = ""
    @State private var placeName = ""
    @State private var pin: CLLocationCoordinate2D?
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var isSaving = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Photo") {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxHeight: 260)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                Button {
                    showCamera = true
                } label: { Label(image == nil ? "Take photo" : "Retake", systemImage: "camera") }
                Button {
                    showLibrary = true
                } label: { Label("Choose from library", systemImage: "photo.on.rectangle") }
            }

            Section("Details") {
                TextField("Caption (optional)", text: $caption, axis: .vertical).lineLimit(1...4)
                TextField("Place name (optional)", text: $placeName)
            }

            Section("Location") {
                LocationField(pin: $pin, fallback: coordinate)
            }

            if let error { Text(error).foregroundStyle(.red) }
        }
        .navigationTitle("New photo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Share") { Task { await save() } }
                    .disabled(image == nil || pin == nil || isSaving)
            }
        }
        .overlay { if isSaving { ProgressView("Uploading…").padding().background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
        .sheet(isPresented: $showCamera) { ImagePicker(sourceType: .camera) { image = $0 } }
        .sheet(isPresented: $showLibrary) { ImagePicker(sourceType: .photoLibrary) { image = $0 } }
        .onAppear { if pin == nil { pin = coordinate ?? location.currentLocation?.coordinate } }
    }

    private func save() async {
        guard let image, let pin else { return }
        isSaving = true; error = nil
        defer { isSaving = false }
        do {
            let path = try await MediaService.uploadPhoto(image)
            try await ContentService.createPhoto(
                coordinate: pin, imagePath: path,
                caption: caption.isEmpty ? nil : caption,
                placeName: placeName.isEmpty ? nil : placeName)
            onComplete()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Shows the location picker once a coordinate is available, else a hint.
struct LocationField: View {
    @Binding var pin: CLLocationCoordinate2D?
    var fallback: CLLocationCoordinate2D?
    @ObservedObject private var location = LocationManager.shared

    var body: some View {
        Group {
            if let bound = Binding($pin) {
                LocationPreview(coordinate: bound)
            } else {
                HStack {
                    ProgressView()
                    Text("Finding your location…").foregroundStyle(.secondary)
                }
                .onAppear {
                    location.requestWhenInUse()
                    location.requestOneShotLocation()
                    pin = fallback ?? location.currentLocation?.coordinate
                }
            }
        }
    }
}
