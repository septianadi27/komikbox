import SwiftUI
import SwiftData

struct SearchView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Query(sort: \SearchHistory.at, order: .reverse) private var history: [SearchHistory]
    @State private var vm = SearchViewModel()
    @State private var window = LoadWindow()
    @State private var scrollController = ScrollOffsetController()

    private var trimmed: String {
        vm.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        @Bindable var vm = vm

        Group {
            ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.l) {
                        ScrollPin(controller: scrollController)
                        Picker("Cari berdasarkan", selection: $vm.field) {
                            ForEach(SearchField.allCases) { field in
                                Text(field.label).tag(field)
                            }
                        }
                        .pickerStyle(.segmented)

                        if trimmed.isEmpty {
                            historySection
                            suggestionsSection
                        } else {
                            resultsSection
                        }
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, 4)
                    .padding(.bottom, 84)
                    .frame(maxWidth: 700)
                    .frame(maxWidth: .infinity)
                }
            .background { AppBackground() }
            .navigationTitle("Cari")
            .navigationBarTitleDisplayMode(.inline)
            .coordinateSpace(name: "tabScroll")
            .onPreferenceChange(ScrollYKey.self) { value in
                TabChrome.shared.updateOffset(-value)
            }
            .onAppear { TabChrome.shared.setController(scrollController, tab: 2) }
            .searchable(text: $vm.text, placement: .navigationBarDrawer(displayMode: .always), prompt: vm.field.placeholder)
            .task(id: "\(vm.field.rawValue)|\(vm.text)") {
                let current = vm.text
                try? await Task.sleep(nanoseconds: 300_000_000)
                if Task.isCancelled { return }
                await vm.search(current, store: store)
            }
            .task {
                vm.configure(baseURL: settings.apiBaseURL)
                await vm.loadSuggestions()
            }
        }
    }

    @ViewBuilder
    private var historySection: some View {
        if !history.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack {
                    SectionHeader(title: "Riwayat pencarian", icon: Ph.clockCounterClockwise)
                    Button("Hapus semua") {
                        store.clearSearchHistory()
                    }
                    .font(.caption)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(history) { item in
                            FilterChip(title: item.query, isOn: false) {
                                vm.text = item.query
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    store.removeSearch(item.query)
                                } label: {
                                    IconLabel(title: Strings.Common.delete, icon: Ph.trash)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var suggestionsSection: some View {
        if !vm.suggestions.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Saran", icon: Ph.sparkle)
                LazyVStack(alignment: .leading, spacing: Spacing.l) {
                    ForEach(Array(vm.suggestions.enumerated()), id: \.element.id) { index, card in
                        NavigationLink {
                            SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                        } label: {
                            MangaRow(card: card, shouldLoad: window.shouldLoad(index))
                        }
                        .buttonStyle(.plain)
                        .onAppear { window.appear(index) }
                        .onDisappear { window.disappear(index) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var resultsSection: some View {
        if vm.isSearching {
            ProgressView().frame(maxWidth: .infinity).padding()
        } else if let message = vm.errorMessage {
            MessageView(icon: Ph.warning, title: "Pencarian gagal", message: message) {
                Task { await vm.search(vm.text, store: store) }
            }
        } else if vm.results.isEmpty {
            MessageView(icon: Ph.magnifyingGlass, title: "Tidak ada hasil", message: "Coba kata kunci lain atau ganti mode pencarian.")
        } else {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text("\(vm.results.count) hasil")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if let first = vm.results.first {
                    Text("PALING COCOK")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppColor.accent)
                    NavigationLink {
                        SeriesDetailView(mangaID: first.mangaID, title: first.title, coverURL: first.coverURL?.absoluteString)
                    } label: {
                        MangaRow(card: first, shouldLoad: window.shouldLoad(0))
                            .padding(Spacing.s)
                            .background(
                                RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                                    .fill(AppColor.accent.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                    .onAppear { window.appear(0) }
                    .onDisappear { window.disappear(0) }
                }
                if vm.results.count > 1 {
                    Text("LAINNYA")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                    LazyVStack(alignment: .leading, spacing: Spacing.l) {
                        ForEach(Array(vm.results.enumerated()), id: \.element.id) { index, card in
                            if index > 0 {
                                NavigationLink {
                                    SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                                } label: {
                                    MangaRow(card: card, shouldLoad: window.shouldLoad(index))
                                }
                                .buttonStyle(.plain)
                                .onAppear { window.appear(index) }
                                .onDisappear { window.disappear(index) }
                            }
                        }
                    }
                }
                if vm.hasNext {
                    Button {
                        Task { await vm.loadMore() }
                    } label: {
                        if vm.isLoadingMore {
                            ProgressView()
                        } else {
                            Text("Muat lebih")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)
                }
            }
        }
    }
}
