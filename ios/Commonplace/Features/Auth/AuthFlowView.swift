import SwiftUI

struct AuthFlowView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        NavigationStack {
            if session.pendingPhone == nil {
                PhoneEntryView()
            } else {
                OTPVerifyView()
            }
        }
    }
}

private struct PhoneEntryView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var phone = ""
    @State private var isSending = false
    @State private var error: String?

    private var normalized: String? { PhoneNumber.normalize(phone) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer().frame(height: 24)
            Image(systemName: "mappin.and.ellipse").font(.system(size: 48)).foregroundStyle(.tint)
            Text("Welcome to Commonplace").font(.largeTitle.bold())
            Text("A living map of your friends' memories, favorite spots, and the songs they leave around the city.")
                .foregroundStyle(.secondary)

            TextField("Phone number", text: $phone)
                .textContentType(.telephoneNumber)
                .keyboardType(.phonePad)
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

            if let normalized { Text("Sending code to \(normalized)").font(.footnote).foregroundStyle(.secondary) }
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }

            Button {
                Task { await send() }
            } label: {
                HStack {
                    if isSending { ProgressView().tint(.white) }
                    Text("Send code")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(normalized == nil || isSending)

            Spacer()
        }
        .padding()
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
    }

    private func send() async {
        guard let normalized else { return }
        isSending = true; error = nil
        defer { isSending = false }
        do { try await session.sendOTP(phone: normalized) }
        catch { self.error = error.localizedDescription }
    }
}

private struct OTPVerifyView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var code = ""
    @State private var isVerifying = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer().frame(height: 24)
            Text("Enter the code").font(.largeTitle.bold())
            if let phone = session.pendingPhone {
                Text("We texted a 6-digit code to \(phone).").foregroundStyle(.secondary)
            }

            TextField("123456", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .font(.title2.monospacedDigit())
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

            if let error { Text(error).font(.footnote).foregroundStyle(.red) }

            Button {
                Task { await verify() }
            } label: {
                HStack {
                    if isVerifying { ProgressView().tint(.white) }
                    Text("Verify")
                }.frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(code.count < 4 || isVerifying)

            Button("Use a different number") { session.pendingPhone = nil }
                .font(.footnote)

            Spacer()
        }
        .padding()
    }

    private func verify() async {
        isVerifying = true; error = nil
        defer { isVerifying = false }
        do { try await session.verifyOTP(code: code) }
        catch { self.error = error.localizedDescription }
    }
}
