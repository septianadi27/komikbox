import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            placeholder("Beranda")
                .tabItem { Label(Strings.Tab.home, systemImage: "house") }
            placeholder("Jelajah")
                .tabItem { Label(Strings.Tab.browse, systemImage: "square.grid.2x2") }
            placeholder("Cari")
                .tabItem { Label(Strings.Tab.search, systemImage: "magnifyingglass") }
            placeholder("Rak")
                .tabItem { Label(Strings.Tab.library, systemImage: "books.vertical") }
        }
    }

    private func placeholder(_ title: String) -> some View {
        NavigationStack {
            Text(title)
                .navigationTitle(title)
        }
    }
}

#Preview {
    RootView()
}
