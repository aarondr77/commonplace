import SwiftUI

/// Shown once, right after first sign-in, to capture a display name.
struct ProfileSetupView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var name = ""
    @State private var isSaving = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Spacer().frame(height: 24)
                Text("What should friends call you?").font(.largeTitle.bold())
                Text("This name shows up on the memories, reviews, and songs you leave on the map.")
                    .foregroundStyle(.secondary)

                TextField("Your name", text: $name)
                    .textContentType(.name)
                    .padding()
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

                if let error { Text(error).font(.footnote).foregroundStyle(.red) }

                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        if isSaving { ProgressView().tint(.white) }
                        Text("Continue")
                    }.frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)

                Spacer()
            }
            .padding()
        }
    }

    private func save() async {
        isSaving = true; error = nil
        defer { isSaving = false }
        do { try await session.completeProfile(displayName: name.trimmingCharacters(in: .whitespaces)) }
        catch { self.error = error.localizedDescription }
    }
}
