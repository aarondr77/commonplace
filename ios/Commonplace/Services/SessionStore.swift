import Foundation
import Supabase

/// App-wide authentication + current-profile state.
@MainActor
final class SessionStore: ObservableObject {
    enum State: Equatable {
        case loading
        case signedOut
        case needsProfile          // authenticated but no profile row yet
        case signedIn
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var profile: Profile?
    @Published var pendingPhone: String?      // phone awaiting OTP verification

    private var authTask: Task<Void, Never>?

    func start() {
        authTask?.cancel()
        authTask = Task { await observeAuth() }
    }

    private func observeAuth() async {
        for await change in Supa.client.auth.authStateChanges {
            switch change.event {
            case .signedIn, .initialSession, .tokenRefreshed, .userUpdated:
                await refreshProfile()
            case .signedOut:
                profile = nil
                state = .signedOut
            default:
                break
            }
        }
    }

    /// Loads the profile row for the current user, deciding signedIn vs needsProfile.
    func refreshProfile() async {
        guard let uid = await Supa.currentUserID() else {
            state = .signedOut
            return
        }
        do {
            let rows: [Profile] = try await Supa.client
                .from("profiles")
                .select()
                .eq("id", value: uid.uuidString)
                .limit(1)
                .execute()
                .value
            if let p = rows.first {
                profile = p
                state = .signedIn
            } else {
                state = .needsProfile
            }
        } catch {
            // Network hiccup: keep the user authenticated but without a profile yet.
            state = profile == nil ? .needsProfile : .signedIn
        }
    }

    // MARK: - Phone OTP

    func sendOTP(phone: String) async throws {
        try await Supa.client.auth.signInWithOTP(phone: phone)
        pendingPhone = phone
    }

    func verifyOTP(code: String) async throws {
        guard let phone = pendingPhone else { return }
        try await Supa.client.auth.verifyOTP(phone: phone, token: code, type: .sms)
        pendingPhone = nil
        await refreshProfile()
    }

    /// Creates/updates the caller's profile row after first sign-in.
    func completeProfile(displayName: String) async throws {
        guard let user = await Supa.currentUser(), let phone = user.phone else { return }
        let payload = ProfileUpsert(
            id: user.id,
            phone: PhoneNumber.normalize(phone) ?? phone,
            displayName: displayName
        )
        try await Supa.client.from("profiles").upsert(payload).execute()
        await refreshProfile()
    }

    func signOut() async {
        try? await Supa.client.auth.signOut()
        profile = nil
        state = .signedOut
    }
}

private struct ProfileUpsert: Encodable, Sendable {
    let id: UUID
    let phone: String
    let displayName: String
    enum CodingKeys: String, CodingKey {
        case id, phone
        case displayName = "display_name"
    }
}
