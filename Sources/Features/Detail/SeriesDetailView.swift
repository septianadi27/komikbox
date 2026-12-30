import SwiftUI

struct SeriesDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var chromeToken: UUID?
    let mangaID: String
    var title: String? = nil
    var coverURL: String? = nil

    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads

    @State private var vm = SeriesDetailViewModel()
    @State private var showBookmarkSheet = false
    @State private var synopsisExpanded = false
    @State private var segment: DetailSegment = .detail
    @State private var selectionMode = false
    @State private var selectedChapters = Set<String>()
    @State private var windowSimilar = LoadWindow()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                if vm.isLoading && vm.detail == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(Spacing.xl)
                } else if let message = vm.errorMessage, vm.detail == nil {
                    MessageView(
                        icon: Ph.cloudSlash,
                        title: "Gagal memuat seri",
                        message: message,
                        retry: {
                            Task {
                                await vm.load(mangaID: mangaID, store: store)
                            }
                        }
                    )
                } else {
                    header
                    actionButtons
                    Picker("Segmen", selection: $segment) {
                        ForEach(DetailSegment.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    if segment == .detail {
                        statsRow
                        taxonomySection
                        synopsisSection
                        similarSection
                    } else {
                        chaptersSection
                    }
                }
            }
            .padding(Spacing.l)
        }
        .background { AppBackground() }
        .navigationTitle(vm.detail?.title ?? title ?? "Detail")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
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
        .refreshable {
            APIClient.clearURLCache()
            await APIMemoryCache.shared.clear()
            await vm.load(mangaID: mangaID, store: store)
        }
        .confirmationDialog("Status bookmark", isPresented: $showBookmarkSheet, titleVisibility: .visible) {
            ForEach(ReadingStatus.allCases) { status in
                Button(status.label) { setBookmark(status) }
            }
            if vm.bookmark != nil {
                Button("Hapus bookmark", role: .destructive) {
                    store.removeBookmark(mangaID: mangaID)
                    vm.bookmark = nil
                }
            }
        }
        .task {
            vm.configure(baseURL: settings.apiBaseURL)
            await vm.load(mangaID: mangaID, store: store)
            store.markSeen(mangaID: mangaID)
            vm.bookmark = store.bookmark(mangaID: mangaID)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: Spacing.l) {
            RemoteImage(url: vm.detail?.coverURL ?? URL(string: coverURL ?? ""))
                .frame(width: 110, height: 165)
                .clipShape(RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if let rate = vm.detail?.userRate, rate > 0 {
                        CoverRatingBadge(rate: rate)
                            .padding(4)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if let rank = vm.detail?.rank {
                        BadgeView(text: "#\(rank)", icon: Ph.trophy, tint: AppColor.accent, filled: true)
                            .padding(4)
                    }
                }

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(vm.detail?.title ?? title ?? "")
                    .font(.title3.weight(.semibold))
                    .lineLimit(3)

                if let alt = vm.detail?.alternativeTitle, !alt.isEmpty {
                    Text(alt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if !vm.authors.isEmpty {
                    HStack(spacing: 4) {
                        PIcon(icon: Ph.penNib, color: AppColor.textSecondary, size: 11)
                        Text(vm.authors.joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                if !vm.artists.isEmpty {
                    HStack(spacing: 4) {
                        PIcon(icon: Ph.paintBrush, color: AppColor.textSecondary, size: 11)
                        Text(vm.artists.joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Text(statusLine)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

            }
        }
    }

    private var statusLine: String {
        var parts: [String] = []
        if let type = vm.detail?.taxonomy?["Format"]?.first?.name, !type.isEmpty {
            parts.append(type)
        }
        switch vm.detail?.status {
        case 1: parts.append("Ongoing")
        case 2: parts.append("Tamat")
        case 3: parts.append("Hiatus")
        default: break
        }
        if let year = vm.detail?.releaseYear, !year.isEmpty { parts.append(year) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Actions

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: Spacing.m) {
            if let chapter = vm.continueChapter(store: store) {
                NavigationLink {
                    ReaderView(
                        chapterID: chapter.chapterID,
                        mangaID: mangaID,
                        mangaTitle: vm.detail?.title ?? title ?? "",
                        coverURL: vm.detail?.coverURL?.absoluteString ?? coverURL,
                        format: vm.detail?.taxonomy?["Format"]?.first?.name
                    )
                } label: {
                    Label { Text(vm.progressByChapter.isEmpty ? "Mulai baca" : "Lanjutkan") } icon: { PIcon(icon: Ph.bookOpen, weight: .bold, size: 16) }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Button {
                showBookmarkSheet = true
            } label: {
                Label { Text(vm.bookmark.map { $0.readingStatus.label } ?? "Bookmark") } icon: { PIcon(icon: Ph.bookmarkSimple, weight: vm.bookmark == nil ? .regular : .fill, size: 16) }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .tint(vm.bookmark == nil ? AppColor.accent : AppColor.textSecondary)
        }
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: Spacing.s) {
            StatPill(value: ratingText, label: "Rating")
            StatPill(value: Formatters.compact(vm.detail?.viewCount ?? 0), label: "Views")
            StatPill(value: vm.detail?.rank.map { "#\($0)" } ?? "-", label: "Rank")
            StatPill(value: "\(vm.detail?.totalChapters ?? vm.chapters.count)", label: "Chapter")
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                .fill(AppColor.surface)
        )
    }

    private var ratingText: String {
        // Samakan dengan badge cover (user_rate); weighted_score hanya fallback.
        if let rate = vm.detail?.userRate { return String(format: "%.1f", rate) }
        if let score = vm.detail?.weightedScore { return String(format: "%.1f", score) }
        return "-"
    }

    // MARK: - Taxonomy

    @ViewBuilder
    private var taxonomySection: some View {
        let genres = vm.detail?.taxonomy?["Genre"] ?? []
        let themes = vm.detail?.taxonomy?["Theme"] ?? []
        let subformats = vm.detail?.taxonomy?["Subformat"] ?? []
        if !(genres.isEmpty && themes.isEmpty && subformats.isEmpty) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(genres.enumerated()), id: \.offset) { _, item in
                        tagLink(item, kind: "Genre") { $0.genres = [item.slug ?? ""] }
                    }
                    ForEach(Array(themes.enumerated()), id: \.offset) { _, item in
                        tagLink(item, kind: "Tema") { $0.themes = [item.slug ?? ""] }
                    }
                    ForEach(Array(subformats.enumerated()), id: \.offset) { _, item in
                        tagLink(item, kind: "Subformat") { $0.subformats = [item.slug ?? ""] }
                    }
                }
            }
        }
    }

    private func tagLink(_ item: TaxonomyRef, kind: String, apply: @escaping (inout BrowseQuery) -> Void) -> some View {
        let name = item.name ?? item.slug ?? ""
        var query = BrowseQuery()
        query.sort = "popularity"
        query.order = "desc"
        apply(&query)
        return NavigationLink {
            TaggedListView(title: "\(kind): \(name)", initialQuery: query)
        } label: {
            HStack(spacing: 4) {
                PIcon(icon: Ph.tag, weight: .fill, size: 10)
                Text(name)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(AppColor.surface))
            .foregroundStyle(AppColor.textPrimary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Synopsis

    @ViewBuilder
    private var synopsisSection: some View {
        if let description = vm.detail?.description, !description.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Sinopsis")
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(synopsisExpanded ? nil : 5)
                Button(synopsisExpanded ? "Lebih sedikit" : "Selengkapnya") {
                    withAnimation { synopsisExpanded.toggle() }
                }
                .font(.subheadline.weight(.medium))
            }
        }
    }

    // MARK: - Similar

    @ViewBuilder
    private var similarSection: some View {
        if !vm.similar.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Komik Serupa", icon: Ph.images)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: Spacing.m) {
                        ForEach(Array(vm.similar.enumerated()), id: \.element.id) { index, card in
                            NavigationLink {
                                SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                            } label: {
                                CoverCard(title: card.title, coverURL: card.coverURL, subtitle: card.latestChapterNumber.map { "Ch. \(Formatters.chapter($0))" }, rating: card.userRate, topLeftText: card.rank.map { "#\($0)" }, topLeftIcon: Ph.trophy, shouldLoad: windowSimilar.shouldLoad(index))
                                    .frame(width: 104)
                            }
                            .buttonStyle(.plain)
                            .onAppear { windowSimilar.appear(index) }
                            .onDisappear { windowSimilar.disappear(index) }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Chapters

    @ViewBuilder
    private var chaptersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                SectionHeader(title: "Daftar Chapter", icon: Ph.listDashes)
                Button {
                    vm.chapterOrderAscending.toggle()
                } label: {
                    Label {
                        Text(vm.chapterOrderAscending ? "Terlama" : "Terbaru")
                    } icon: {
                        PIcon(icon: vm.chapterOrderAscending ? Ph.caretUp : Ph.caretDown, weight: .bold, size: 12)
                    }
                    .font(.caption)
                }
                .buttonStyle(.bordered)
                Button {
                    selectionMode.toggle()
                    if !selectionMode { selectedChapters.removeAll() }
                } label: {
                    Label {
                        Text(selectionMode ? "Batal" : "Pilih")
                    } icon: {
                        PIcon(icon: selectionMode ? Ph.x : Ph.checks, weight: .bold, size: 12)
                    }
                    .font(.caption)
                }
                .buttonStyle(.bordered)
            }
            if selectionMode {
                HStack {
                    Text("\(selectedChapters.count) dipilih")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Unduh \(selectedChapters.count) chapter") {
                        bulkDownload()
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedChapters.isEmpty)
                }
            }
            HStack(spacing: 6) {
                PIcon(icon: Ph.magnifyingGlass, color: AppColor.textSecondary, size: 14)
                TextField("Cari chapter...", text: Binding(
                    get: { vm.chapterFilter },
                    set: { vm.chapterFilter = $0 }
                ))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                if !vm.chapterFilter.isEmpty {
                    Button {
                        vm.chapterFilter = ""
                    } label: {
                        PIcon(icon: Ph.xCircle, color: AppColor.textSecondary, size: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous)
                    .fill(AppColor.surface)
            )
            LazyVStack(spacing: 0) {
                ForEach(vm.filteredChapters) { chapter in
                    chapterRow(chapter)
                    Divider()
                }
            }
        }
    }

    private func chapterRow(_ chapter: ChapterSummary) -> some View {
        HStack(spacing: Spacing.m) {
            if selectionMode {
                Button {
                    if selectedChapters.contains(chapter.chapterID) {
                        selectedChapters.remove(chapter.chapterID)
                    } else {
                        selectedChapters.insert(chapter.chapterID)
                    }
                } label: {
                    HStack(spacing: Spacing.m) {
                        PIcon(icon: selectedChapters.contains(chapter.chapterID) ? Ph.checkSquare : Ph.square,
                              weight: selectedChapters.contains(chapter.chapterID) ? .fill : .regular,
                              color: selectedChapters.contains(chapter.chapterID) ? AppColor.accent : AppColor.textSecondary,
                              size: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Chapter \(Formatters.chapter(chapter.chapterNumber))")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppColor.textPrimary)
                            Text(Formatters.relative(chapter.releaseDate))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink {
                    ReaderView(
                        chapterID: chapter.chapterID,
                        mangaID: mangaID,
                        mangaTitle: vm.detail?.title ?? title ?? "",
                        coverURL: vm.detail?.coverURL?.absoluteString ?? coverURL,
                        format: vm.detail?.taxonomy?["Format"]?.first?.name
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Chapter \(Formatters.chapter(chapter.chapterNumber))")
                                .font(.subheadline.weight(.medium))
                            if chapter.chapterID == vm.chapters.first?.chapterID {
                                BadgeView(text: "Baru", icon: Ph.sparkle, tint: AppColor.accent)
                            }
                            if vm.progressByChapter[chapter.chapterID]?.isCompleted == true {
                                BadgeView(text: "Dibaca", icon: Ph.sealCheck, tint: .green)
                            } else if vm.progressByChapter[chapter.chapterID] != nil {
                                BadgeView(text: "Sebagian", icon: Ph.clockCounterClockwise, tint: AppColor.textSecondary)
                            }
                        }
                        Text(Formatters.relative(chapter.releaseDate))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            downloadControl(chapter)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func downloadControl(_ chapter: ChapterSummary) -> some View {
        let _ = downloads.changeTick
        if let item = downloads.record(chapterID: chapter.chapterID) {
            switch item.state {
            case .done:
                Button {
                    downloads.delete(chapterID: chapter.chapterID)
                } label: {
                    PIcon(icon: Ph.trash, weight: .fill, color: .red, size: 20)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hapus unduhan chapter \(Formatters.chapter(chapter.chapterNumber))")
            case .downloading, .queued:
                Button {
                    downloads.cancel(chapterID: chapter.chapterID)
                } label: {
                    ZStack {
                        ProgressView(value: downloads.progress[chapter.chapterID] ?? 0)
                            .frame(width: 30)
                        PIcon(icon: Ph.xCircle, color: AppColor.textSecondary, size: 12)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Batalkan unduhan chapter \(Formatters.chapter(chapter.chapterNumber))")
            case .failed:
                Button {
                    download(chapter)
                } label: {
                    PIcon(icon: Ph.arrowsClockwise, color: .orange, size: 20)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ulangi unduh chapter \(Formatters.chapter(chapter.chapterNumber))")
            }
        } else {
            Button {
                download(chapter)
            } label: {
                PIcon(icon: Ph.downloadSimple, color: AppColor.textSecondary, size: 20)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Unduh chapter \(Formatters.chapter(chapter.chapterNumber))")
        }
    }

    private func download(_ chapter: ChapterSummary) {
        downloads.configure(baseURL: settings.apiBaseURL)
        let ordered = vm.chapters.reversed().map { $0.chapterID }
        let numbers = vm.chapters.map { Int($0.chapterNumber.rounded()) }
        downloads.enqueue(
            mangaID: mangaID,
            mangaTitle: vm.detail?.title ?? title ?? "",
            chapter: chapter,
            siblingNumbers: numbers,
            orderedChapterIDs: ordered
        )
    }

    private func bulkDownload() {
        for chapter in vm.chapters where selectedChapters.contains(chapter.chapterID) {
            download(chapter)
        }
        selectionMode = false
        selectedChapters.removeAll()
    }

    private func setBookmark(_ status: ReadingStatus) {
        store.upsertBookmark(
            mangaID: mangaID,
            title: vm.detail?.title ?? title ?? "",
            coverURLString: vm.detail?.coverURL?.absoluteString ?? coverURL,
            latestChapterNumber: vm.detail?.latestChapterNumber ?? vm.chapters.first?.chapterNumber,
            latestChapterID: vm.detail?.latestChapterID,
            status: status,
            totalChapters: vm.detail?.totalChapters
        )
        vm.bookmark = store.bookmark(mangaID: mangaID)
    }
}

private enum DetailSegment: String, CaseIterable, Identifiable {
    case detail = "Detail"
    case chapter = "Chapter"

    var id: String { rawValue }
}
