import SwiftUI

/// アプリのルートタブビューと下部バナー広告レイアウト
struct ContentView: View {
    @StateObject private var appState = AppState()

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $appState.selectedTab) {
                AvatarCreatorView(appState: appState)
                    .tabItem {
                        Label(String(localized: "tab.creator"), systemImage: "wand.and.stars")
                    }
                    .tag(AppState.Tab.creator)

                AvatarGalleryView(appState: appState)
                    .tabItem {
                        Label(String(localized: "tab.gallery"), systemImage: "photo.stack")
                    }
                    .tag(AppState.Tab.gallery)

                SettingsView(adService: appState.adService, storeService: appState.storeService)
                    .tabItem {
                        Label(String(localized: "tab.settings"), systemImage: "gearshape")
                    }
                    .tag(AppState.Tab.settings)
            }

            if !appState.storeService.isProUnlocked {
                AdBannerView()
            }
        }
    }
}
