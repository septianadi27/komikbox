import SwiftUI

struct BrowseView: View {
    @Environment(AppSettings.self) private var settings
    @State private var vm = BrowseViewModel()
    @State private var showFilter = false
    @State private var window = LoadWindow()
    @State private var scrollController = ScrollOffsetController()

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

    private func controlPill(icon: Ph, text: String, badge: Int = 0, chevron: Bool = false) -> some View {
        HStack(spacing: 5) {
            PIcon(icon: icon, color: AppColor.textSecondary, size: 12)
            Text(text)
                .font(.caption.weight(.medium))
            if badge > 0 {
                Text("\(badge)")
                    .font(.caption2.bold())
                    .padding(.horizontal, 4)
                    .background(Capsule().fill(AppColor.accent))
                    .foregroundStyle(.white)
            }
            if chevron {
                PIcon(icon: Ph.caretDown, weight: .bold, color: AppColor.textSecondary, size: 9)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .foregroundStyle(AppColor.textPrimary)
        .background(Capsule().fill(AppColor.surface))
    }

    var body: some View {
        Group {
            ScrollView {
                    ScrollPin(controller: scrollController)
                    HStack(alignment: .center) {
                        Text("Jelajah")
                            .font(.title3.bold())
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, 4)

                    HStack(spacing: 8) {
                        Button {
                            showFilter = true
                        } label: {
                            controlPill(icon: Ph.funnelSimple, text: "Filter", badge: vm.query.activeFilterCount)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Filter")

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
                            controlPill(icon: Ph.arrowsDownUp, text: sortLabel, chevron: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, 4)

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
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, 8)
                    .padding(.bottom, 84)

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
            .toolbar(.hidden, for: .navigationBar)
            .coordinateSpace(name: "tabScroll")
            .onPreferenceChange(ScrollYKey.self) { value in
                TabChrome.shared.updateOffset(-value)
            }
            .onAppear { TabChrome.shared.setController(scrollController, tab: 1) }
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
