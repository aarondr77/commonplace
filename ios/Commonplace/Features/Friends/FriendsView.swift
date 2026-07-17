import SwiftUI
import Contacts

struct FriendsView: View {
    @EnvironmentObject private var contacts: ContactsService

    var body: some View {
        NavigationStack {
            List {
                if contacts.authorizationStatus != .authorized {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Find your friends").font(.headline)
                            Text("Commonplace connects you with friends who already have the app and have you in their contacts. Your contacts are used only for matching.")
                                .font(.subheadline).foregroundStyle(.secondary)
                            Button {
                                Task { await connect() }
                            } label: {
                                Label("Connect contacts", systemImage: "person.crop.circle.badge.plus")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Friends on Commonplace") {
                    if contacts.friends.isEmpty {
                        Text(contacts.isSyncing ? "Matching contacts…" : "No mutual friends yet. Once a contact joins and has you saved, they'll appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(contacts.friends) { friend in
                            HStack(spacing: 12) {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.title2).foregroundStyle(.tint)
                                VStack(alignment: .leading) {
                                    Text(friend.displayName).font(.body)
                                    if let phone = friend.phone {
                                        Text(phone).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if let error = contacts.lastError {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Friends")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await connect() }
                    } label: { Image(systemName: "arrow.clockwise") }
                }
            }
            .refreshable { await connect() }
            .task { try? await contacts.refreshFriends() }
        }
    }

    private func connect() async {
        if contacts.authorizationStatus != .authorized {
            let granted = await contacts.requestAccess()
            guard granted else { return }
        }
        await contacts.syncContactsAndRefresh()
    }
}
