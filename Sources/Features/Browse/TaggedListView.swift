import SwiftUI

/// Daftar komik untuk satu tag (genre/tema/subformat) yang dipilih dari Detail.
struct TaggedListView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var chromeToken: UUID?
    let title: String
    let initialQuery: BrowseQuery

    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()
    @State private var window = LoadWindow()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.l) {
                ForEach(Array(vm.items.enumerated()), id: \.element.id) { index, card in
                    NavigationLink {
                        SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                    } label: {
                        MangaRow(card: card, shouldLoad: window.shouldLoad(index))
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        window.appear(index)
                        if card.mangaID == vm.items.last?.mangaID {
                            Task { await vm.loadMore() }
                        }
                    }
                    .onDisappear {
                        window.disappear(index)
                    }
                }

                if vm.isLoading || vm.isLoadingMore {
                    ProgressView().frame(maxWidth: .infinity).padding()
                }

                if let message = vm.errorMessage, vm.items.isEmpty {
                    MessageView(
                        icon: Ph.cloudSlash,
                        title: "Gagal memuat",
                        message: message,
                        retry: { Task { await vm.reload() } }
                    )
                }
            }
            .padding(Spacing.l)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background { AppBackground() }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            if chromeToken == nil {
                chromeToken = TabChrome.shared.registerBack { dismiss() }
            }
        }
        .onDisappear {
            if let token = chromeToken {
                TabChrome.shared.unregisterBack(token)
                chromeToken = nil
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            vm.query = initialQuery
            vm.configure(baseURL: settings.apiBaseURL)
            if vm.items.isEmpty {
                await vm.reload()
            }
        }
    }
}
