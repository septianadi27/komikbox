import SwiftUI

struct HomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @State private var vm = HomeViewModel()
    @State private var showSettings = false
    @State private var windowContinue = LoadWindow()
    @State private var windowUpdate = LoadWindow()
    @State private var windowHero = LoadWindow()
    @State private var windowReco = LoadWindow()
    @State private var windowRank = LoadWindow()
    @State private var windowFeed = LoadWindow()
    @State private var heroPosition: Int?
    @State private var scrollController = ScrollOffsetController()

    var body: some View {
        @Bindable var vm = vm

        Group {
            GeometryReader { geo in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Spacing.l) {
                        ScrollPin(controller: scrollController)
                        HStack(alignment: .center) {
                            Text(Strings.appName)
                                .font(.title2.bold())
                            Spacer(minLength: 0)
                            Button {
                                showSettings = true
                            } label: {
                                PIcon(icon: Ph.gearSix, size: 19)
                                    .frame(width: 40, height: 40)
                                    .background(Circle().fill(AppColor.surface))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Pengaturan")
                        }

                        if vm.isOffline {
                            OfflineBanner()
                                .clipShape(RoundedRectangle(cornerRadius: Layout.radiusS))
                        }

                        if let message = vm.errorMessage, vm.recommendations.isEmpty, vm.hero.isEmpty {
                            MessageView(
                                icon: Ph.cloudSlash,
                                title: "Gagal memuat beranda",
                                message: message,
                                retry: { Task { await vm.load(store: store) } }
                            )
                        }

                        continueSection
                        updateSection

                        if !vm.hero.isEmpty {
                            heroSlider(width: geo.size.width - 32)
                        }

                        tabPicker

                        switch vm.tab {
                        case .recommendation:
                            recommendationRail
                        default:
                            rankList
                        }

                        feedSection
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, 4)
                    .padding(.bottom, 84)
                    .frame(maxWidth: 700)
                    .frame(maxWidth: .infinity)
                }
            }
            .background { AppBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .coordinateSpace(name: "tabScroll")
            .onPreferenceChange(ScrollYKey.self) { value in
                TabChrome.shared.updateOffset(-value)
            }
            .onAppear { TabChrome.shared.setController(scrollController, tab: 0) }
            .refreshable {
                APIClient.clearURLCache()
                await vm.load(store: store, forceRefresh: true)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .overlay {
                if vm.isLoading && !vm.hasLoaded {
                    ProgressView()
                }
            }
            .task(id: settings.baseURLString) {
                vm.configure(baseURL: settings.apiBaseURL)
                await vm.load(store: store)
            }
        }
    }

    // MARK: - Local shelves

    @ViewBuilder
    private var continueSection: some View {
        if !vm.continueItems.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Lanjutkan", icon: Ph.bookOpen)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: Spacing.m) {
                        ForEach(Array(vm.continueItems.enumerated()), id: \.element.id) { index, item in
                            NavigationLink {
                                ReaderView(
                                    chapterID: item.chapterID,
                                    mangaID: item.mangaID,
                                    mangaTitle: item.title,
                                    coverURL: item.coverURL?.absoluteString
                                )
                            } label: {
                                continueCard(item, shouldLoad: windowContinue.shouldLoad(index))
                            }
                            .buttonStyle(.plain)
                            .onAppear { windowContinue.appear(index) }
                            .onDisappear { windowContinue.disappear(index) }
                        }
                    }
                }
            }
        }
    }

    private func continueCard(_ item: ContinueItem, shouldLoad: Bool = true) -> some View {
        HStack(spacing: Spacing.m) {
            CoverThumb(url: item.coverURL, width: 56, height: 84, shouldLoad: shouldLoad)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text("Ch. \(Formatters.chapter(item.chapterNumber))" + (item.pageCount > 0 ? " · hal \(item.pageIndex + 1)/\(item.pageCount)" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if item.pageCount > 0 {
                    ProgressView(value: Double(item.pageIndex + 1), total: Double(max(item.pageCount, 1)))
                }
            }
            .frame(maxWidth: 170, alignment: .leading)
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                .fill(AppColor.surface)
        )
    }

    @ViewBuilder
    private var updateSection: some View {
        if !vm.updateItems.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionHeader(title: "Update", icon: Ph.sparkle)
                ForEach(Array(vm.updateItems.enumerated()), id: \.element.mangaID) { index, item in
                    HStack(spacing: Spacing.m) {
                        NavigationLink {
                            SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                        } label: {
                            HStack(spacing: Spacing.m) {
                                CoverThumb(url: URL(string: item.coverURL ?? ""), width: 44, height: 66, shouldLoad: windowUpdate.shouldLoad(index))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    if let latest = item.latestNumber {
                                        BadgeView(text: "Chapter \(Formatters.chapter(latest)) baru", icon: Ph.sparkle, tint: .orange)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        if let chapterID = item.latestChapterID, !chapterID.isEmpty {
                            NavigationLink {
                                ReaderView(chapterID: chapterID, mangaID: item.mangaID, mangaTitle: item.title, coverURL: item.coverURL)
                            } label: {
                                Text("Baca")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .onAppear { windowUpdate.appear(index) }
                    .onDisappear { windowUpdate.disappear(index) }
                }
            }
        }
    }

    // MARK: - Hero

    private func heroSlider(width: CGFloat) -> some View {
        let items = vm.hero
        let spacing: CGFloat = 12
        let perView: CGFloat = width >= 600 ? 5 : 3
        let cardWidth = max((width - spacing * (perView - 1)) / perView, 88)
        let looped: [MangaCard] = items.isEmpty ? [] : (0..<3).flatMap { _ in items }

        return Group {
            if !looped.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: spacing) {
                        ForEach(Array(looped.enumerated()), id: \.offset) { index, card in
                            let base = index % items.count
                            NavigationLink {
                                SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                            } label: {
                                CoverCard(
                                    title: card.title,
                                    coverURL: card.coverURL,
                                    subtitle: card.latestChapterNumber.map { "Ch. \(Formatters.chapter($0))" },
                                    rating: card.userRate,
                                    topLeftText: "\(base + 1)",
                                    topLeftIcon: Ph.trophy,
                                    shouldLoad: windowHero.shouldLoad(base)
                                )
                                .frame(width: cardWidth)
                            }
                            .buttonStyle(.plain)
                            .id(index)
                            .onAppear { windowHero.appear(base) }
                            .onDisappear { windowHero.disappear(base) }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $heroPosition)
                .onAppear {
                    if heroPosition == nil, !items.isEmpty {
                        heroPosition = items.count
                    }
                }
                .onChange(of: vm.hero.count) { _, newCount in
                    if newCount > 0, heroPosition == nil {
                        heroPosition = newCount
                    }
                }
                .onChange(of: heroPosition) { _, newValue in
                    guard let pos = newValue, !items.isEmpty else { return }
                    let count = items.count
                    if pos < count {
                        heroPosition = pos + count
                    } else if pos >= count * 2 {
                        heroPosition = pos - count
                    }
                }
            }
        }
    }

    // MARK: - Tabs

    private var tabPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HomeTab.allCases) { tab in
                    Button {
                        Task { await vm.select(tab: tab) }
                    } label: {
                        HStack(spacing: 5) {
                            PIcon(icon: tabIcon(tab), weight: vm.tab == tab ? .fill : .regular, color: vm.tab == tab ? AppColor.accent : AppColor.textSecondary, size: 14)
                            Text(tab.label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(vm.tab == tab ? AppColor.accent : AppColor.textPrimary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(vm.tab == tab ? AppColor.accent.opacity(0.14) : AppColor.surface))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func feedChipIcon(_ chip: FeedChip) -> Ph {
        switch chip {
        case .project: return Ph.tag
        case .manhwa: return Ph.books
        case .manhua: return Ph.paintBrush
        case .manga: return Ph.bookOpen
        }
    }

    private func tabIcon(_ tab: HomeTab) -> Ph {
        switch tab {
        case .recommendation: return Ph.sparkle
        case .daily: return Ph.sun
        case .weekly: return Ph.calendarDots
        case .allTime: return Ph.trophy
        }
    }

    @ViewBuilder
    private var recommendationRail: some View {
        if !vm.recommendations.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.m) {
                    ForEach(Array(vm.recommendations.enumerated()), id: \.element.id) { index, card in
                        NavigationLink {
                            SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                        } label: {
                            CoverCard(
                                title: card.title,
                                coverURL: card.coverURL,
                                subtitle: card.latestChapterNumber.map { "Ch. \(Formatters.chapter($0))" },
                                rating: card.userRate,
                                topLeftText: "\(index + 1)",
                                topLeftIcon: Ph.trophy,
                                shouldLoad: windowReco.shouldLoad(index)
                            )
                                .frame(width: 112)
                        }
                        .buttonStyle(.plain)
                        .onAppear { windowReco.appear(index) }
                        .onDisappear { windowReco.disappear(index) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var rankList: some View {
        if vm.isLoadingTab {
            ProgressView().frame(maxWidth: .infinity).padding()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.m) {
                    ForEach(Array(vm.rankItems.enumerated()), id: \.element.id) { index, card in
                        NavigationLink {
                            SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                        } label: {
                            CoverCard(
                                title: card.title,
                                coverURL: card.coverURL,
                                subtitle: card.latestChapterNumber.map { "Ch. \(Formatters.chapter($0))" },
                                rating: card.userRate,
                                topLeftText: "\(index + 1)",
                                topLeftIcon: Ph.trophy,
                                shouldLoad: windowRank.shouldLoad(index)
                            )
                            .frame(width: 112)
                        }
                        .buttonStyle(.plain)
                        .onAppear { windowRank.appear(index) }
                        .onDisappear { windowRank.disappear(index) }
                    }
                }
            }
        }
    }

    // MARK: - Latest feed

    private var feedSection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Update terbaru", icon: Ph.clockCounterClockwise)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FeedChip.allCases) { chip in
                        FilterChip(title: chip.label, icon: feedChipIcon(chip), isOn: vm.feedChip == chip) {
                            Task { await vm.select(feedChip: chip) }
                        }
                    }
                }
            }
            LazyVStack(alignment: .leading, spacing: Spacing.l) {
                ForEach(Array(vm.feed.enumerated()), id: \.element.id) { index, card in
                    NavigationLink {
                        SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                    } label: {
                        MangaRow(card: card, shouldLoad: windowFeed.shouldLoad(index))
                    }
                    .buttonStyle(.plain)
                    .onAppear { windowFeed.appear(index) }
                    .onDisappear { windowFeed.disappear(index) }
                }
            }
        }
    }
}
