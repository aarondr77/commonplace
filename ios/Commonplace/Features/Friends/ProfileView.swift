import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var contacts: ContactsService

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 48)).foregroundStyle(.tint)
                        VStack(alignment: .leading) {
                            Text(session.profile?.displayName ?? "You").font(.title3.bold())
                            if let phone = session.profile?.phone {
                                Text(phone).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Stats") {
                    LabeledContent("Friends", value: "\(contacts.friends.count)")
                }

                Section {
                    Button(role: .destructive) {
                        Task { await session.signOut() }
                    } label: { Label("Sign out", systemImage: "arrow.right.square") }
                }
            }
            .navigationTitle("You")
        }
    }
}
