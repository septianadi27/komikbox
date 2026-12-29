import SwiftUI

/// Daftar komik untuk satu tag (genre/tema/subformat) yang dipilih dari Detail.
struct TaggedListView: View {
    let title: String
    let initialQuery: BrowseQuery

    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()
    @State private var window = LoadWindow()

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Layout.coverGridColumns, alignment: .leading, spacing: Spacing.l) {
                ForEach(Array(vm.items.enumerated()), id: \.element.id) { index, card in
                    NavigationLink {
                        SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                    } label: {
                        CoverCard(
                            title: card.title,
                            coverURL: card.coverURL,
                            subtitle: card.latestChapterNumber.map { "Ch. \(Formatters.chapter($0))" },
                            rating: card.userRate,
                            topLeftText: card.coverBadgePrimary?.text,
                            topLeftIcon: card.coverBadgePrimary?.icon,
                            topLeftTint: card.coverBadgePrimary?.tint ?? AppColor.accent,
                            secondaryText: card.coverBadgeSecondary?.text,
                            secondaryIcon: card.coverBadgeSecondary?.icon,
                            secondaryTint: card.coverBadgeSecondary?.tint ?? AppColor.textSecondary,
                            shouldLoad: window.shouldLoad(index)
                        )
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
