import Foundation
import Supabase

/// Single shared Supabase client for the app.
enum Supa {
    static let client = SupabaseClient(
        supabaseURL: AppConfig.supabaseURL,
        supabaseKey: AppConfig.supabaseAnonKey
    )

    /// The current authenticated user, or nil if there is no valid session.
    static func currentUser() async -> User? {
        try? await client.auth.session.user
    }

    static func currentUserID() async -> UUID? {
        await currentUser()?.id
    }
}
