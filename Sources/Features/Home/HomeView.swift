import SwiftUI

struct HomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @State private var vm = HomeViewModel()
    @State private var showSettings = false

    var body: some View {
        @Bindable var vm = vm

        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                    if vm.isOffline {
                        OfflineBanner()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    if let message = vm.errorMessage, vm.recommendations.isEmpty, vm.top.isEmpty {
                        MessageView(
                            icon: "wifi.exclamationmark",
                            title: "Gagal memuat beranda",
                            message: message,
                            retry: { Task { await vm.load(store: store) } }
                        )
                    }

                    continueSection
                    updateSection
                    recommendationsSection
                    rankSection
                }
                .padding(Spacing.l)
            }
            .navigationTitle(Strings.appName)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Pengaturan")
                }
            }
            .refreshable {
                await vm.load(store: store)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .overlay {
                if vm.isLoading && !vm.hasLoaded {
                    ProgressView()
                }
            }
            .task {
                vm.configure(baseURL: settings.apiBaseURL)
                if !vm.hasLoaded {
                    await vm.load(store: store)
                }
            }
        }
    }

    @ViewBuilder
    private var continueSection: some View {
        if !vm.continueItems.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Lanjutkan")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        ForEach(vm.continueItems) { item in
                            NavigationLink {
                                ReaderView(
                                    chapterID: item.chapterID,
                                    mangaID: item.mangaID,
                                    mangaTitle: item.title,
                                    coverURL: item.coverURL?.absoluteString
                                )
                            } label: {
                                continueCard(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func continueCard(_ item: ContinueItem) -> some View {
        HStack(spacing: Spacing.m) {
            RemoteImage(url: item.coverURL)
                .frame(width: 56, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text("Ch. \(item.chapterNumber)" + (item.pageCount > 0 ? " · hal \(item.pageIndex + 1)/\(item.pageCount)" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if item.pageCount > 0 {
                    ProgressView(value: Double(item.pageIndex + 1), total: Double(max(item.pageCount, 1)))
                        .tint(.accentColor)
                }
            }
            .frame(maxWidth: 170, alignment: .leading)
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    @ViewBuilder
    private var updateSection: some View {
        if !vm.updateItems.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Update")
                ForEach(vm.updateItems, id: \.mangaID) { item in
                    NavigationLink {
                        SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                    } label: {
                        HStack(spacing: Spacing.m) {
                            RemoteImage(url: URL(string: item.coverURL ?? ""))
                                .frame(width: 44, height: 66)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                if let latest = item.latestChapterNumber {
                                    Text("Chapter \(latest) baru")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var recommendationsSection: some View {
        if !vm.recommendations.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Rekomendasi")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        ForEach(vm.recommendations) { card in
                            NavigationLink {
                                SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                            } label: {
                                CoverCard(title: card.title, coverURL: card.coverURL)
                                    .frame(width: 112)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var rankSection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Populer")
            Picker("Rank", selection: $vm.rankPeriod) {
                ForEach(RankPeriod.allCases) { period in
                    Text(period.label).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: vm.rankPeriod) { _, _ in
                Task { await vm.loadRank(store: store) }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.m, alignment: .top), GridItem(.flexible(), spacing: Spacing.m, alignment: .top)], spacing: Spacing.l) {
                ForEach(vm.top) { card in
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
