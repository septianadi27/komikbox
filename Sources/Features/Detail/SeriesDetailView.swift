import SwiftUI

struct SeriesDetailView: View {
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                if vm.isLoading && vm.detail == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(Spacing.xl)
                } else if let message = vm.errorMessage, vm.detail == nil {
                    MessageView(
                        icon: "wifi.exclamationmark",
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
        .navigationTitle(vm.detail?.title ?? title ?? "Detail")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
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
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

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

                Text(statusLine)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                if let chapter = vm.continueChapter(store: store) {
                    NavigationLink {
                        ReaderView(
                            chapterID: chapter.chapterID,
                            mangaID: mangaID,
                            mangaTitle: vm.detail?.title ?? title ?? "",
                            coverURL: vm.detail?.coverURL?.absoluteString ?? coverURL
                        )
                    } label: {
                        Label(vm.progressByChapter.isEmpty ? "Mulai baca" : "Lanjutkan", systemImage: "book")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.accentColor))
                            .foregroundStyle(Color(.systemBackground))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showBookmarkSheet = true
                } label: {
                    Label(vm.bookmark.map { $0.readingStatus.label } ?? "Bookmark", systemImage: vm.bookmark == nil ? "bookmark" : "bookmark.fill")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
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
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var ratingText: String {
        if let score = vm.detail?.weightedScore { return String(format: "%.1f", score) }
        if let rate = vm.detail?.userRate { return String(format: "%.1f", rate) }
        return "-"
    }

    // MARK: - Taxonomy

    @ViewBuilder
    private var taxonomySection: some View {
        let genres = vm.detail?.taxonomy?["Genre"] ?? []
        let themes = vm.detail?.taxonomy?["Theme"] ?? []
        let subformats = vm.detail?.taxonomy?["Subformat"] ?? []
        let all = genres + themes + subformats
        if !all.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(all.enumerated()), id: \.offset) { _, item in
                        if let name = item.name {
                            Text(name)
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color(.secondarySystemBackground)))
                        }
                    }
                }
            }
        }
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
                SectionHeader(title: "Komik Serupa")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        ForEach(vm.similar) { card in
                            NavigationLink {
                                SeriesDetailView(mangaID: card.mangaID, title: card.title, coverURL: card.coverURL?.absoluteString)
                            } label: {
                                CoverCard(title: card.title, coverURL: card.coverURL, subtitle: card.latestChapterNumber.map { "Ch. \($0)" })
                                    .frame(width: 104)
                            }
                            .buttonStyle(.plain)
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
            SectionHeader(title: "Daftar Chapter")
            if vm.chapters.count > 300 {
                TextField("Cari nomor chapter", text: Binding(
                    get: { vm.chapterFilter },
                    set: { vm.chapterFilter = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)
            }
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
            NavigationLink {
                ReaderView(
                    chapterID: chapter.chapterID,
                    mangaID: mangaID,
                    mangaTitle: vm.detail?.title ?? title ?? "",
                    coverURL: vm.detail?.coverURL?.absoluteString ?? coverURL
                )
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chapter \(chapter.chapterNumber)")
                        .font(.subheadline.weight(.medium))
                    Text(Formatters.relative(chapter.releaseDate))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            downloadControl(chapter)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func downloadControl(_ chapter: ChapterSummary) -> some View {
        if let item = downloads.record(chapterID: chapter.chapterID) {
            switch item.state {
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .downloading, .queued:
                ProgressView(value: downloads.progress[chapter.chapterID] ?? 0)
                    .frame(width: 32)
            case .failed:
                Button {
                    download(chapter)
                } label: {
                    Image(systemName: "exclamationmark.arrow.circlepath")
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }
        } else {
            Button {
                download(chapter)
            } label: {
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Unduh chapter \(chapter.chapterNumber)")
        }
    }

    private func download(_ chapter: ChapterSummary) {
        downloads.configure(baseURL: settings.apiBaseURL)
        let ordered = vm.chapters.reversed().map { $0.chapterID }
        let numbers = vm.chapters.map { $0.chapterNumber }
        downloads.enqueue(
            mangaID: mangaID,
            mangaTitle: vm.detail?.title ?? title ?? "",
            chapter: chapter,
            siblingNumbers: numbers,
            orderedChapterIDs: ordered
        )
    }

    private func setBookmark(_ status: ReadingStatus) {
        store.upsertBookmark(
            mangaID: mangaID,
            title: vm.detail?.title ?? title ?? "",
            coverURLString: vm.detail?.coverURL?.absoluteString ?? coverURL,
            latestChapterNumber: vm.detail?.latestChapterNumber ?? vm.chapters.first?.chapterNumber,
            status: status
        )
        vm.bookmark = store.bookmark(mangaID: mangaID)
    }
}

private enum DetailSegment: String, CaseIterable, Identifiable {
    case detail = "Detail"
    case chapter = "Chapter"

    var id: String { rawValue }
}
