import SwiftUI
import SwiftData

struct LibraryView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case bookmarks, downloads, history

        var id: String { rawValue }

        var title: String {
            switch self {
            case .bookmarks: return "Bookmark"
            case .downloads: return "Unduhan"
            case .history: return "Riwayat"
            }
        }

        var icon: Ph {
            switch self {
            case .bookmarks: return Ph.bookmarkSimple
            case .downloads: return Ph.downloadSimple
            case .history: return Ph.clockCounterClockwise
            }
        }
    }

    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads

    @Query(sort: \Bookmark.updatedAt, order: .reverse) private var bookmarks: [Bookmark]
    @Query(sort: \DownloadedChapter.downloadedAt, order: .reverse) private var downloadedItems: [DownloadedChapter]
    @Query(sort: \ChapterProgress.updatedAt, order: .reverse) private var progressItems: [ChapterProgress]

    @State private var segment: Segment = .bookmarks
    @State private var statusFilter: ReadingStatus? = nil
    @State private var sort: BookmarkSort = .updated
    @State private var windowBookmark = LoadWindow()
    @State private var windowHistory = LoadWindow()
    @State private var searchText = ""
    @State private var scrollController = ScrollOffsetController()
    @State private var pendingDelete: Bookmark?

    var body: some View {
        ScrollView {
            let entries = historyEntries()
            ScrollProbe(controller: scrollController)
            VStack(alignment: .leading, spacing: Spacing.m) {
                segmentChips

                switch segment {
                case .bookmarks:
                    bookmarkContent
                case .downloads:
                    downloadContent
                case .history:
                    historyContent(entries: entries)
                }
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, 4)
            .padding(.bottom, 84)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .confirmationDialog(
            "Hapus bookmark?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { item in
            Button("Hapus \"\(item.title)\"", role: .destructive) {
                store.removeBookmark(mangaID: item.mangaID)
                pendingDelete = nil
            }
            Button("Batal", role: .cancel) {
                pendingDelete = nil
            }
        } message: { item in
            Text("\"\(item.title)\" akan dihapus dari rak bookmark. Unduhan dan riwayat baca tetap tersimpan.")
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cari di Rak")
        .background { AppBackground() }
        .navigationTitle("Rak")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            scrollController.onOffsetChange = { y in
                TabChrome.shared.updateOffset(y)
            }
            TabChrome.shared.setController(scrollController, tab: 3)
        }
    }

    // MARK: - Top chips

    private var segmentChips: some View {
        Picker("Tampilkan", selection: $segment) {
            ForEach(Segment.allCases) { seg in
                Text(seg.title).tag(seg)
            }
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: .infinity)
    }

    private func menuChip(icon: Ph, text: String) -> some View {
        HStack(spacing: 5) {
            PIcon(icon: icon, color: AppColor.textSecondary, size: 12)
            Text(text)
                .font(.caption.weight(.medium))
            PIcon(icon: Ph.caretDown, weight: .bold, color: AppColor.textSecondary, size: 9)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(AppColor.textPrimary)
        .background(Capsule().fill(AppColor.surface))
    }

    private func emptyBox(icon: Ph, title: String, message: String) -> some View {
        VStack(spacing: Spacing.s) {
            PIcon(icon: icon, weight: .duotone, color: AppColor.textSecondary, size: 44)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xl)
    }

    // MARK: - Bookmark

    private var filteredBookmarks: [Bookmark] {
        let base = statusFilter.map { status in bookmarks.filter { $0.readingStatus == status } } ?? bookmarks
        switch sort {
        case .latestRelease:
            return base.sorted { ($0.latestNumber ?? 0) > ($1.latestNumber ?? 0) }
        case .updated:
            return base.sorted { $0.updatedAt > $1.updatedAt }
        case .addedTime:
            return base.sorted { $0.addedAt > $1.addedAt }
        }
    }

    @ViewBuilder
    private var bookmarkContent: some View {
        let filtered = filteredBookmarks.filter { item in
            guard !searchText.isEmpty else { return true }
            return item.title.localizedCaseInsensitiveContains(searchText)
        }
        let progressMap = latestProgressMap()
        HStack(spacing: Spacing.s) {
            Menu {
                Button {
                    statusFilter = nil
                } label: {
                    if statusFilter == nil {
                        Label("Semua status", systemImage: "checkmark")
                    } else {
                        Text("Semua status")
                    }
                }
                ForEach(ReadingStatus.allCases) { status in
                    Button {
                        statusFilter = status
                    } label: {
                        if statusFilter == status {
                            Label(status.label, systemImage: "checkmark")
                        } else {
                            Text(status.label)
                        }
                    }
                }
            } label: {
                menuChip(icon: Ph.funnelSimple, text: statusFilter?.label ?? "Semua status")
            }

            Menu {
                ForEach(BookmarkSort.allCases) { item in
                    Button(item.label) { sort = item }
                }
            } label: {
                menuChip(icon: Ph.arrowsDownUp, text: sort.label)
            }
            Spacer(minLength: 0)
        }

        if filtered.isEmpty {
            emptyBox(
                icon: Ph.bookmarkSimple,
                title: "Belum ada bookmark",
                message: "Tandai seri dari halaman Detail untuk menyimpannya di sini."
            )
        } else {
            LazyVStack(spacing: Spacing.m) {
                ForEach(Array(filtered.enumerated()), id: \.element.mangaID) { index, item in
                    bookmarkCard(item, progress: progressMap[item.mangaID], shouldLoad: windowBookmark.shouldLoad(index))
                        .onAppear { windowBookmark.appear(index) }
                        .onDisappear { windowBookmark.disappear(index) }
                }
            }
        }
    }

    private func totalChaptersMap() -> [String: Int] {
        var map: [String: Int] = [:]
        for item in progressItems where map[item.mangaID] == nil {
            if let total = item.totalChapters { map[item.mangaID] = total }
        }
        for item in bookmarks {
            if map[item.mangaID] == nil, let total = item.totalChapters { map[item.mangaID] = total }
        }
        return map
    }

    private func latestProgressMap() -> [String: ChapterProgress] {
        var map: [String: ChapterProgress] = [:]
        for item in progressItems where map[item.mangaID] == nil {
            map[item.mangaID] = item
        }
        return map
    }

    private func bookmarkCard(_ item: Bookmark, progress: ChapterProgress?, shouldLoad: Bool) -> some View {
        let totalChapters = item.totalChapters ?? progress?.totalChapters
        let fraction: Double = {
            guard let progress, progress.pageCount > 0 else { return 0 }
            return min(1, Double(progress.pageIndex + 1) / Double(progress.pageCount))
        }()

        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top, spacing: Spacing.m) {
                NavigationLink {
                    SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                } label: {
                    CoverThumb(url: URL(string: item.coverURL ?? ""), width: 56, height: 84, shouldLoad: shouldLoad)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 6) {
                    NavigationLink {
                        SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                    } label: {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)

                    BadgeView(text: item.readingStatus.label, icon: statusIcon(item.readingStatus), tint: statusTint(item.readingStatus))

                    if let progress {
                        Text("Ch. \(Formatters.chapter(progress.chapterNumberDisplay))\(totalChapters.map { " / \($0)" } ?? "") · hal \(progress.pageIndex + 1)/\(max(progress.pageCount, 1))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ProgressView(value: fraction)
                            .tint(AppColor.accent)
                        Text("\(Int(fraction * 100))% · dibaca \(Formatters.relative(progress.updatedAt))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    } else if let latest = item.latestNumber {
                        Text("Ch. \(Formatters.chapter(latest))\(totalChapters.map { " / \($0)" } ?? "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: Spacing.s) {
                if let progress {
                    NavigationLink {
                        ReaderView(
                            chapterID: progress.chapterID,
                            mangaID: item.mangaID,
                            mangaTitle: item.title,
                            coverURL: item.coverURL
                        )
                    } label: {
                        Label { Text("Lanjut baca") } icon: { PIcon(icon: Ph.bookOpen, weight: .bold, size: 14) }
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                } else if let chapterID = item.latestChapterID, !chapterID.isEmpty {
                    NavigationLink {
                        ReaderView(
                            chapterID: chapterID,
                            mangaID: item.mangaID,
                            mangaTitle: item.title,
                            coverURL: item.coverURL
                        )
                    } label: {
                        Label { Text("Baca chapter terbaru") } icon: { PIcon(icon: Ph.bookOpen, weight: .bold, size: 14) }
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }

                NavigationLink {
                    SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                } label: {
                    PIcon(icon: Ph.images, color: AppColor.textSecondary, size: 18)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous).fill(AppColor.surface))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Lihat detail")

                Button {
                    store.toggleMute(mangaID: item.mangaID)
                } label: {
                    PIcon(icon: (item.isMuted ?? false) ? Ph.bellSlash : Ph.bell, color: AppColor.textSecondary, size: 18)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous).fill(AppColor.surface))
                }
                .buttonStyle(.plain)
                .accessibilityLabel((item.isMuted ?? false) ? "Bunyikan pembaruan" : "Bisukan pembaruan")

                Button {
                    pendingDelete = item
                } label: {
                    PIcon(icon: Ph.trash, color: .red, size: 18)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous).fill(AppColor.surface))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hapus bookmark")
            }
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                .fill(AppColor.surface)
        )
    }

    private func statusIcon(_ status: ReadingStatus) -> Ph {
        switch status {
        case .reading: return Ph.bookOpen
        case .readLater: return Ph.hourglassMedium
        case .completed: return Ph.sealCheck
        case .drop: return Ph.prohibit
        }
    }

    private func statusTint(_ status: ReadingStatus) -> Color {
        switch status {
        case .reading: return AppColor.accent
        case .readLater: return .orange
        case .completed: return .green
        case .drop: return AppColor.textSecondary
        }
    }

    // MARK: - Unduhan

    private var activeQueue: [DownloadedChapter] {
        downloadedItems.filter { $0.state != .done }
    }

    private var doneItems: [DownloadedChapter] {
        downloadedItems.filter { $0.state == .done }
    }

    private func coverURLMap() -> [String: URL] {
        var map: [String: URL] = [:]
        for item in progressItems where map[item.mangaID] == nil {
            if let raw = item.coverURL, let url = URL(string: raw) { map[item.mangaID] = url }
        }
        for item in bookmarks where map[item.mangaID] == nil {
            if let raw = item.coverURL, let url = URL(string: raw) { map[item.mangaID] = url }
        }
        return map
    }

    @ViewBuilder
    private var downloadContent: some View {
        let covers = coverURLMap()
        let totals = totalChaptersMap()
        let queue = activeQueue.filter { item in
            guard !searchText.isEmpty else { return true }
            return item.mangaTitle.localizedCaseInsensitiveContains(searchText)
                || Formatters.chapter(item.chapterNumberDisplay).contains(searchText)
        }
        let groups = groupedDownloads.filter { group in
            guard !searchText.isEmpty else { return true }
            if group.title.localizedCaseInsensitiveContains(searchText) { return true }
            return group.items.contains {
                Formatters.chapter($0.chapterNumberDisplay).contains(searchText)
            }
        }

        HStack(spacing: Spacing.s) {
            PIcon(icon: Ph.hardDrive, color: AppColor.textSecondary, size: 14)
            Text("Pemakaian \(Formatters.bytes(downloads.totalBytes()))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Spacer()
            if !downloadedItems.isEmpty {
                Button(role: .destructive) {
                    downloads.deleteAll()
                } label: {
                    Label { Text("Hapus semua") } icon: { PIcon(icon: Ph.trash, size: 12) }
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                .fill(AppColor.surface)
        )

        if queue.isEmpty && groups.isEmpty {
            if searchText.isEmpty {
                emptyBox(
                    icon: Ph.downloadSimple,
                    title: "Belum ada chapter terunduh",
                    message: "Unduh chapter dari halaman Detail untuk membaca tanpa jaringan."
                )
            } else {
                emptyBox(icon: Ph.magnifyingGlass, title: "Tidak ada hasil", message: "Coba kata kunci lain pada unduhan.")
            }
        }

        if !queue.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                SectionHeader(title: "Sedang diunduh", icon: Ph.downloadSimple)
                ForEach(queue, id: \.chapterID) { item in
                    queueCard(item)
                }
            }
        }

        ForEach(groups, id: \.mangaID) { group in
            downloadGroup(group, covers: covers, totals: totals)
        }
    }

    private func queueCard(_ item: DownloadedChapter) -> some View {
        HStack(spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(item.mangaTitle) · Ch. \(Formatters.chapter(item.chapterNumberDisplay))")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                switch item.state {
                case .downloading:
                    ProgressView(value: downloads.progress[item.chapterID] ?? 0)
                        .tint(AppColor.accent)
                    Text("Mengunduh \(Int((downloads.progress[item.chapterID] ?? 0) * 100))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                case .queued:
                    Text("Menunggu antrean")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                case .failed:
                    Text("Gagal mengunduh — ketuk silang untuk membatalkan")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                default:
                    EmptyView()
                }
            }
            Spacer(minLength: 0)
            Button {
                downloads.cancel(chapterID: item.chapterID)
            } label: {
                PIcon(icon: Ph.xCircle, color: AppColor.textSecondary, size: 20)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Batalkan unduhan")
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                .fill(AppColor.surface)
        )
    }

    private func downloadGroup(_ group: (mangaID: String, title: String, items: [DownloadedChapter]), covers: [String: URL], totals: [String: Int]) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: Spacing.m) {
                NavigationLink {
                    SeriesDetailView(
                        mangaID: group.mangaID,
                        title: group.title,
                        coverURL: covers[group.mangaID]?.absoluteString
                    )
                } label: {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        CoverThumb(url: covers[group.mangaID], width: 56, height: 84)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppColor.textPrimary)
                                .lineLimit(2)
                            Text("\(group.items.count) chapter terunduh")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(Formatters.bytes(group.items.reduce(0) { $0 + $1.byteSize }))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                Button(role: .destructive) {
                    downloads.deleteSeries(mangaID: group.mangaID)
                } label: {
                    Label { Text("Hapus seri") } icon: { PIcon(icon: Ph.trash, size: 12) }
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
            .padding(Spacing.m)

            Divider()

            ForEach(group.items, id: \.chapterID) { item in
                HStack(spacing: Spacing.s) {
                    NavigationLink {
                        ReaderView(
                            chapterID: item.chapterID,
                            mangaID: item.mangaID,
                            mangaTitle: item.mangaTitle,
                            coverURL: covers[item.mangaID]?.absoluteString
                        )
                    } label: {
                        HStack {
                            Text("Chapter \(Formatters.chapter(item.chapterNumberDisplay))\(totals[item.mangaID].map { " / \($0)" } ?? "")")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(Formatters.bytes(item.byteSize))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        downloads.delete(chapterID: item.chapterID)
                    } label: {
                        PIcon(icon: Ph.trash, color: .red, size: 16)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hapus chapter \(Formatters.chapter(item.chapterNumberDisplay))")
                }
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, 10)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                .fill(AppColor.surface)
        )
    }

    private var groupedDownloads: [(mangaID: String, title: String, items: [DownloadedChapter])] {
        var order: [String] = []
        var map: [String: (String, [DownloadedChapter])] = [:]
        for item in doneItems {
            if map[item.mangaID] == nil {
                order.append(item.mangaID)
                map[item.mangaID] = (item.mangaTitle, [])
            }
            map[item.mangaID]?.1.append(item)
        }
        return order.compactMap { id in
            guard let entry = map[id] else { return nil }
            return (mangaID: id, title: entry.0, items: entry.1.sorted { $0.chapterNumberDisplay > $1.chapterNumberDisplay })
        }
    }

    // MARK: - Riwayat

    private func historyEntries() -> [(bucket: String, item: ChapterProgress)] {
        var seen = Set<String>()
        var result: [(bucket: String, item: ChapterProgress)] = []
        for item in progressItems where !seen.contains(item.mangaID) {
            seen.insert(item.mangaID)
            result.append((bucket: bucketName(for: item.updatedAt), item: item))
        }
        let preferred = ["Hari ini", "Kemarin", "Minggu ini", "Lebih lama"]
        var ordered: [(bucket: String, item: ChapterProgress)] = []
        for key in preferred {
            ordered.append(contentsOf: result.filter { $0.bucket == key })
        }
        return ordered
    }

    private func bucketName(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Hari ini" }
        if calendar.isDateInYesterday(date) { return "Kemarin" }
        if let days = calendar.dateComponents([.day], from: date, to: Date()).day, days <= 7 {
            return "Minggu ini"
        }
        return "Lebih lama"
    }

    @ViewBuilder
    private func historyContent(entries: [(bucket: String, item: ChapterProgress)]) -> some View {
        let totals = totalChaptersMap()
        let visible = entries.filter { entry in
            guard !searchText.isEmpty else { return true }
            return entry.item.mangaTitle.localizedCaseInsensitiveContains(searchText)
                || Formatters.chapter(entry.item.chapterNumberDisplay).contains(searchText)
        }
        if visible.isEmpty && !searchText.isEmpty {
            emptyBox(icon: Ph.magnifyingGlass, title: "Tidak ada hasil", message: "Coba kata kunci lain pada riwayat.")
        } else if visible.isEmpty {
            emptyBox(
                icon: Ph.clockCounterClockwise,
                title: "Belum ada riwayat baca",
                message: "Riwayat chapter yang Anda buka akan muncul di sini."
            )
        } else {
            LazyVStack(alignment: .leading, spacing: Spacing.m) {
                ForEach(Array(visible.enumerated()), id: \.element.item.chapterID) { index, entry in
                    if index == 0 || visible[index - 1].bucket != entry.bucket {
                        Text(entry.bucket.uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.top, index == 0 ? 0 : Spacing.s)
                    }
                    historyCard(entry.item, totalChapters: entry.item.totalChapters ?? totals[entry.item.mangaID], shouldLoad: windowHistory.shouldLoad(index))
                        .onAppear { windowHistory.appear(index) }
                        .onDisappear { windowHistory.disappear(index) }
                }
            }
        }
    }

    private func historyCard(_ item: ChapterProgress, totalChapters: Int?, shouldLoad: Bool) -> some View {
        HStack(spacing: Spacing.m) {
            NavigationLink {
                ReaderView(
                    chapterID: item.chapterID,
                    mangaID: item.mangaID,
                    mangaTitle: item.mangaTitle,
                    coverURL: item.coverURL
                )
            } label: {
                HStack(spacing: Spacing.m) {
                    CoverThumb(url: URL(string: item.coverURL ?? ""), width: 56, height: 84, shouldLoad: shouldLoad)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.mangaTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                            .lineLimit(2)
                        Text("Ch. \(Formatters.chapter(item.chapterNumberDisplay))\(totalChapters.map { " / \($0)" } ?? "") · hal \(item.pageIndex + 1)/\(max(item.pageCount, 1))\(item.isCompleted ? " · selesai" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Formatters.relative(item.updatedAt))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            NavigationLink {
                SeriesDetailView(
                    mangaID: item.mangaID,
                    title: item.mangaTitle,
                    coverURL: item.coverURL
                )
            } label: {
                PIcon(icon: Ph.images, color: AppColor.textSecondary, size: 16)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Lihat detail")

            Button {
                store.removeProgress(chapterID: item.chapterID)
            } label: {
                PIcon(icon: Ph.trash, color: AppColor.textSecondary, size: 16)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hapus riwayat")
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                .fill(AppColor.surface)
        )
    }
}
