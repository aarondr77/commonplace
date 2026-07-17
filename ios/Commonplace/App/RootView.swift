import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        switch session.state {
        case .loading:
            SplashView()
        case .signedOut:
            AuthFlowView()
        case .needsProfile:
            ProfileSetupView()
        case .signedIn:
            MainTabView()
        }
    }
}

private struct SplashView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Commonplace").font(.largeTitle.bold())
            ProgressView().padding(.top, 8)
        }
    }
}
