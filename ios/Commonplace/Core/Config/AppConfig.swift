import Foundation

/// Reads build-time configuration injected into Info.plist from Secrets.xcconfig.
enum AppConfig {
    static let supabaseURL: URL = {
        guard
            let raw = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
            let url = URL(string: raw.trimmingCharacters(in: .whitespaces)),
            url.scheme?.hasPrefix("http") == true
        else {
            fatalError("""
            SUPABASE_URL is missing or malformed. Copy ios/Secrets.example.xcconfig to \
            ios/Secrets.xcconfig and set your project URL (remember the "//" escaping note).
            """)
        }
        return url
    }()

    static let supabaseAnonKey: String = {
        guard
            let key = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String,
            !key.isEmpty, key != "YOUR_SUPABASE_ANON_KEY"
        else {
            fatalError("SUPABASE_ANON_KEY is missing. Set it in ios/Secrets.xcconfig.")
        }
        return key
    }()

    /// URL scheme used for deep links (matches Info.plist CFBundleURLSchemes).
    static let urlScheme = "commonplace"
}
