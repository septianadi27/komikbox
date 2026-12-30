import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads

    @State private var selection = 0
    @State private var badge = 0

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
                TabView(selection: $selection) {
                    NavigationStack {
                        HomeView()
                    }
                    .tabItem { Label(Strings.Tab.home, systemImage: "house") }
                    .tag(0)
                    NavigationStack {
                        BrowseView()
                    }
                    .tabItem { Label(Strings.Tab.browse, systemImage: "square.grid.2x2") }
                    .tag(1)
                    NavigationStack {
                        SearchView()
                    }
                    .tabItem { Label(Strings.Tab.search, systemImage: "magnifyingglass") }
                    .tag(2)
                    NavigationStack {
                        LibraryView()
                    }
                    .tabItem { Label(Strings.Tab.library, systemImage: "books.vertical") }
                    .badge(badge)
                    .tag(3)
                }
                .adaptableSidebar()
            }
        }
        .preferredColorScheme(settings.themeMode.colorScheme)
        .onAppear {
            downloads.configure(baseURL: settings.apiBaseURL)
            badge = store.badgeCount()
        }
        .onChange(of: selection) { _, _ in
            badge = store.badgeCount()
        }
        .task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            badge = store.badgeCount()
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
