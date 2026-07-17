import Foundation
import UserNotifications
import UIKit
import Supabase

/// Local + remote notification handling.
@MainActor
final class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let center = UNUserNotificationCenter.current()

    func configure() {
        center.delegate = self
        Task { await refreshStatus() }
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
            if granted {
                await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
            }
            return granted
        } catch {
            return false
        }
    }

    func refreshStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    /// Fires a local notification for an arrived-at song drop.
    func presentSongDrop(_ drop: SongDropItem) {
        let content = UNMutableNotificationContent()
        content.title = "A song is waiting for you here"
        let who = drop.authorName
        if let message = drop.message, !message.isEmpty {
            content.body = "\(who) left “\(drop.songTitle)” by \(drop.songArtist): \(message)"
        } else {
            content.body = "\(who) shared “\(drop.songTitle)” by \(drop.songArtist) here — they think you'll love it."
        }
        content.sound = .default
        content.userInfo = ["song_drop_id": drop.id.uuidString, "song_url": drop.songURL ?? ""]

        let request = UNNotificationRequest(
            identifier: "songdrop-\(drop.id.uuidString)",
            content: content,
            trigger: nil   // deliver immediately
        )
        center.add(request)
    }

    /// Stores the APNs device token for future server-driven pushes.
    func registerDeviceToken(_ deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task {
            guard let uid = await Supa.currentUserID() else { return }
            let payload = DeviceTokenUpsert(userID: uid, token: token, platform: "ios")
            _ = try? await Supa.client.from("device_tokens").upsert(payload).execute()
        }
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    // Show notifications even when the app is foregrounded.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

private struct DeviceTokenUpsert: Encodable, Sendable {
    let userID: UUID
    let token: String
    let platform: String
    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case token, platform
    }
}
