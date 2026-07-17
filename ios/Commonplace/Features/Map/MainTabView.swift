import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var mapStore = MapStore()
    @StateObject private var contacts = ContactsService()
    @StateObject private var location = LocationManager.shared

    var body: some View {
        TabView {
            MapScreen()
                .tabItem { Label("Map", systemImage: "map") }
            FriendsView()
                .tabItem { Label("Friends", systemImage: "person.2") }
            ProfileView()
                .tabItem { Label("You", systemImage: "person.crop.circle") }
        }
        .environmentObject(mapStore)
        .environmentObject(contacts)
        .environmentObject(location)
        .task {
            await onAppear()
        }
    }

    private func onAppear() async {
        location.requestWhenInUse()
        _ = await NotificationManager.shared.requestAuthorization()
        SongDropMonitor.shared.start()
        await mapStore.refresh()
        try? await contacts.refreshFriends()
    }
}
