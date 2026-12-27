import SwiftUI
import SwiftData

struct SearchView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Query(sort: \SearchHistory.at, order: .reverse) private var history: [SearchHistory]
    @State private var vm = SearchViewModel()

    private var trimmed: String {
        vm.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        @Bindable var vm = vm

        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.l) {
                        Picker("Cari berdasarkan", selection: $vm.field) {
                            ForEach(SearchField.allCases) { field in
                                Text(field.label).tag(field)
                            }
                        }
                        .pickerStyle(.segmented)

                        if trimmed.isEmpty {
                            historySection
                            suggestionsSection(width: geo.size.width - 32)
                        } else {
                            resultsSection(width: geo.size.width - 32)
                        }
                    }
                    .padding(Spacing.l)
                }
            }
            .navigationTitle("Cari")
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
                SectionHeader(title: "Riwayat pencarian")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(history) { item in
                        FilterChip(title: item.query, isOn: false) {
                            vm.text = item.query
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                store.removeSearch(item.query)
                            } label: {
                                Label(Strings.Common.delete, systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func suggestionsSection(width: CGFloat) -> some View {
        if !vm.suggestions.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Saran")
                LazyVGrid(columns: Layout.gridColumns(for: width), alignment: .leading, spacing: Spacing.l) {
                    ForEach(vm.suggestions) { card in
                        NavigationLink {
                            SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                        } label: {
                            CoverCard(title: card.title, coverURL: card.coverURL, subtitle: card.latestChapterNumber.map { "Ch. \($0)" })
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultsSection(width: CGFloat) -> some View {
        if vm.isSearching {
            ProgressView().frame(maxWidth: .infinity).padding()
        } else if let message = vm.errorMessage {
            MessageView(icon: "exclamationmark.triangle", title: "Pencarian gagal", message: message) {
                Task { await vm.search(vm.text, store: store) }
            }
        } else if vm.results.isEmpty {
            MessageView(icon: "magnifyingglass", title: "Tidak ada hasil", message: "Coba kata kunci lain atau ganti mode pencarian.")
        } else {
            LazyVGrid(columns: Layout.gridColumns(for: width), alignment: .leading, spacing: Spacing.l) {
                ForEach(vm.results) { card in
                    NavigationLink {
                        SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                    } label: {
                        CoverCard(title: card.title, coverURL: card.coverURL, subtitle: card.latestChapterNumber.map { "Ch. \($0)" })
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
