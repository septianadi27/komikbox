import SwiftUI
import PhosphorSwift

struct BrowseView: View {
    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()
    @State private var showFilter = false

    private let sortOptions: [(value: String, label: String)] = [
        ("latest", "Update terbaru"),
        ("new_manga", "Seri terbaru"),
        ("popularity", "Paling populer"),
        ("rating", "Rating tertinggi"),
        ("title", "A-Z")
    ]

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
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
                    }
                    .padding(Spacing.l)

                    if vm.isLoading {
                        ProgressView().padding(Spacing.l)
                    }

                    if let message = vm.errorMessage, vm.items.isEmpty {
                        MessageView(
                            icon: Ph.cloudSlash,
                            title: "Gagal memuat katalog",
                            message: message,
                            retry: { Task { await vm.reload() } }
                        )
                    }

                    if vm.isLoadingMore {
                        ProgressView().padding(.bottom, Spacing.l)
                    }
                }
            }
            .navigationTitle("Jelajah")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(sortOptions, id: \.value) { option in
                            Button {
                                vm.query.sort = option.value
                                Task { await vm.reload() }
                            } label: {
                                if vm.query.sort == option.value {
                                    Label(option.label, systemImage: "checkmark")
                                } else {
                                    Text(option.label)
                                }
                            }
                        }
                    } label: {
                        PIcon(icon: Ph.arrowsDownUp)
                    }
                    .accessibilityLabel("Urutan")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showFilter = true
                    } label: {
                        Label { Text("Filter") } icon: { PIcon(icon: Ph.funnelSimple, size: 18) }
                    }
                    .accessibilityLabel("Filter")
                }
            }
            .sheet(isPresented: $showFilter) {
                FilterSheet(query: vm.query, taxonomies: vm.taxonomies) { newQuery in
                    vm.query = newQuery
                    Task { await vm.reload() }
                }
            }
            .task {
                vm.configure(baseURL: settings.apiBaseURL)
                await vm.loadTaxonomies()
                if vm.items.isEmpty {
                    await vm.reload()
                }
            }
        }
    }
}
