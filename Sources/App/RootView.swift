import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads

    @State private var chrome = TabChrome.shared

    var body: some View {
        Group {
            if !settings.hasOnboarded {
                ZStack {
                    AppBackground()
                    OnboardingView {
                        settings.hasOnboarded = true
                    }
                }
            } else {
                TabView(selection: $chrome.selection) {
                    NavigationStack {
                        HomeView()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(0)
                    NavigationStack {
                        BrowseView()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(1)
                    NavigationStack {
                        SearchView()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(2)
                    NavigationStack {
                        LibraryView()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(3)
                }
                .overlay(alignment: .bottom) {
                    TabChromeBar()
                }
            }
        }
        .preferredColorScheme(settings.themeMode.colorScheme)
        .onAppear {
            downloads.configure(baseURL: settings.apiBaseURL)
        }
    }
}

private extension View {
    @ViewBuilder
    func adaptableSidebar() -> some View {
        if #available(iOS 18.0, *) {
            self.tabViewStyle(.sidebarAdaptable)
        } else {
            self
        }
    }
}
