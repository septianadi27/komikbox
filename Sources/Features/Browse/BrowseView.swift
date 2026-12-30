import SwiftUI

struct BrowseView: View {
    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()
    @State private var showFilter = false
    @State private var searchText = ""
    @State private var window = LoadWindow()

    private var sortLabel: String {
        sortOptions.first(where: { $0.value == vm.query.sort })?.label ?? "Urutan"
    }

    private let sortOptions: [(value: String, label: String, order: String)] = [
        ("latest", "Update terbaru", "desc"),
        ("new_manga", "Seri terbaru", "desc"),
        ("popularity", "Paling populer", "desc"),
        ("rating", "Rating tertinggi", "desc"),
        ("title", "A-Z", "asc")
    ]

    var body: some View {
        Group {
            ScrollView {
                    if !vm.query.activeChips.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(vm.query.activeChips.enumerated()), id: \.offset) { _, chip in
                                Button {
                                    var updated = vm.query
                                    chip.clear(&updated)
                                    vm.query = updated
                                    Task { await vm.reload() }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(chip.label).font(.caption)
                                        PIcon(icon: Ph.x, weight: .bold, size: 10)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(AppColor.accent.opacity(0.14)))
                                    .foregroundStyle(AppColor.accent)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Spacing.l)
                    }
                    }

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
            .background { AppBackground() }
            .navigationTitle("Jelajah")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(sortOptions, id: \.value) { option in
                            Button {
                                vm.query.sort = option.value
                                vm.query.order = option.order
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
                        HStack(spacing: 4) {
                            PIcon(icon: Ph.arrowsDownUp, size: 16)
                            Text(sortLabel)
                                .font(.caption)
                        }
                    }
                    .accessibilityLabel("Urutan")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showFilter = true
                    } label: {
                        HStack(spacing: 4) {
                            PIcon(icon: Ph.funnelSimple, size: 18)
                            if vm.query.activeFilterCount > 0 {
                                Text("\(vm.query.activeFilterCount)")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 4)
                                    .background(Capsule().fill(AppColor.accent))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .accessibilityLabel("Filter")
                }
            }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cari judul manga...")
            .task(id: searchText) {
                let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                let next: String? = trimmed.isEmpty ? nil : trimmed
                guard next != vm.query.q else { return }
                try? await Task.sleep(nanoseconds: 400_000_000)
                if Task.isCancelled { return }
                vm.query.q = next
                await vm.reload()
            }
            .sheet(isPresented: $showFilter) {
                FilterSheet(query: vm.query, taxonomies: vm.taxonomies) { newQuery in
                    vm.query = newQuery
                    Task { await vm.reload() }
                }
            }
            .task(id: settings.baseURLString) {
                vm.configure(baseURL: settings.apiBaseURL)
                await vm.loadTaxonomies()
                if vm.items.isEmpty {
                    await vm.reload()
                }
            }
        }
    }
}
