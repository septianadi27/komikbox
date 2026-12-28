import SwiftUI
import PhosphorSwift

/// Daftar komik untuk satu tag (genre/tema/subformat) yang dipilih dari Detail.
struct TaggedListView: View {
    let title: String
    let initialQuery: BrowseQuery

    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.l) {
                ForEach(vm.items) { card in
                    NavigationLink {
                        SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                    } label: {
                        MangaRow(card: card)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        if card.mangaID == vm.items.last?.mangaID {
                            Task { await vm.loadMore() }
                        }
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
        .navigationTitle(title)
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
