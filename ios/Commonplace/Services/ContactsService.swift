import Foundation
import Contacts
import Supabase

/// Reads the address book, uploads normalized phone numbers, and resolves mutual friends.
@MainActor
final class ContactsService: ObservableObject {
    @Published private(set) var friends: [Friend] = []
    @Published private(set) var isSyncing = false
    @Published var lastError: String?

    private let store = CNContactStore()

    var authorizationStatus: CNAuthorizationStatus {
        CNContactStore.authorizationStatus(for: .contacts)
    }

    func requestAccess() async -> Bool {
        do {
            return try await store.requestAccess(for: .contacts)
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    /// Reads contacts, uploads them, then refreshes the mutual-friends list.
    func syncContactsAndRefresh() async {
        isSyncing = true
        defer { isSyncing = false }
        let phones = readNormalizedPhones()
        do {
            _ = try await Supa.client.rpc("sync_contacts", params: SyncParams(phones: phones)).execute()
            try await refreshFriends()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshFriends() async throws {
        let rows: [Friend] = try await Supa.client.rpc("my_friends").execute().value
        friends = rows.sorted { $0.displayName.lowercased() < $1.displayName.lowercased() }
    }

    private func readNormalizedPhones() -> [String] {
        let keys = [CNContactPhoneNumbersKey as CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var result = Set<String>()
        do {
            try store.enumerateContacts(with: request) { contact, _ in
                for number in contact.phoneNumbers {
                    if let e164 = PhoneNumber.normalize(number.value.stringValue) {
                        result.insert(e164)
                    }
                }
            }
        } catch {
            lastError = error.localizedDescription
        }
        return Array(result)
    }
}

private struct SyncParams: Encodable, Sendable {
    let phones: [String]
}
