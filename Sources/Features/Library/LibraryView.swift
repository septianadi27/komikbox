import SwiftUI
import SwiftData

struct LibraryView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case bookmarks = "Bookmark"
        case downloads = "Unduhan"
        case history = "Riwayat"

        var id: String { rawValue }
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

    private var activeQueue: [DownloadedChapter] {
        downloadedItems.filter { $0.state != .done }
    }

    private var doneItems: [DownloadedChapter] {
        downloadedItems.filter { $0.state == .done }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Segmen", selection: $segment) {
                    Text("Bookmark \(bookmarks.count)").tag(Segment.bookmarks)
                    Text("Unduhan \(downloadedItems.count)").tag(Segment.downloads)
                    Text("Riwayat \(progressItems.count)").tag(Segment.history)
                }
                .pickerStyle(.segmented)
                .padding(Spacing.l)

                List {
                    switch segment {
                    case .bookmarks:
                        bookmarkRows
                    case .downloads:
                        downloadRows
                    case .history:
                        historyRows
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .background { AppBackground() }
            .navigationTitle("Rak")
        }
    }

    // MARK: - Bookmark

    @ViewBuilder
    private var bookmarkRows: some View {
        let filtered: [Bookmark] = {
            let base = statusFilter.map { status in bookmarks.filter { $0.readingStatus == status } } ?? bookmarks
            switch sort {
            case .latestRelease:
                return base.sorted { ($0.latestChapterNumber ?? 0) > ($1.latestChapterNumber ?? 0) }
            case .updated:
                return base.sorted { $0.updatedAt > $1.updatedAt }
            case .addedTime:
                return base.sorted { $0.addedAt > $1.addedAt }
            }
        }()

        Section {
            Picker("Status", selection: Binding(
                get: { statusFilter?.rawValue ?? "all" },
                set: { statusFilter = $0 == "all" ? nil : ReadingStatus(rawValue: $0) }
            )) {
                Text("Semua status").tag("all")
                ForEach(ReadingStatus.allCases) { status in
                    Text(status.label).tag(status.rawValue)
                }
            }
            Picker("Urutan", selection: $sort) {
                ForEach(BookmarkSort.allCases) { item in
                    Text(item.label).tag(item)
                }
            }
        }

        if filtered.isEmpty {
            ContentUnavailableView {
                Label { Text("Belum ada bookmark") } icon: { PIcon(icon: Ph.bookmarkSimple, weight: .duotone, color: AppColor.textSecondary, size: 44) }
            } description: {
                Text("Tandai seri dari halaman Detail untuk menyimpannya di sini.")
            } actions: {
                EmptyView()
            }
            .listRowSeparator(.hidden)
        }

        ForEach(Array(filtered.enumerated()), id: \.element.mangaID) { index, item in
            bookmarkCard(item, shouldLoad: windowBookmark.shouldLoad(index))
                .onAppear { windowBookmark.appear(index) }
                .onDisappear { windowBookmark.disappear(index) }
                .swipeActions {
                    Button(role: .destructive) {
                        store.removeBookmark(mangaID: item.mangaID)
                    } label: {
                        IconLabel(title: Strings.Common.delete, icon: Ph.trash)
                    }
                }
        }
    }

    private func latestProgress(for mangaID: String) -> ChapterProgress? {
        progressItems.first { $0.mangaID == mangaID }
    }

    private func bookmarkCard(_ item: Bookmark, shouldLoad: Bool = true) -> some View {
        let progress = latestProgress(for: item.mangaID)
        let fraction: Double = {
            guard let progress, progress.pageCount > 0 else { return 0 }
            return min(1, Double(progress.pageIndex + 1) / Double(progress.pageCount))
        }()

        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(alignment: .top, spacing: Spacing.m) {
                NavigationLink {
                    SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
                } label: {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        CoverThumb(url: URL(string: item.coverURL ?? ""), width: 56, height: 84, shouldLoad: shouldLoad)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                            HStack(spacing: 4) {
                                BadgeView(text: item.readingStatus.label, icon: statusIcon(item.readingStatus), tint: statusTint(item.readingStatus))
                            }
                            Text(chapterSubtitle(item, progress: progress))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if progress != nil {
                                ProgressView(value: fraction)
                                    .frame(maxWidth: 160)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                Button {
                    store.toggleMute(mangaID: item.mangaID)
                } label: {
                    PIcon(icon: (item.isMuted ?? false) ? Ph.bellSlash : Ph.bell, color: AppColor.textSecondary, size: 16)
                }
                .buttonStyle(.plain)
                .accessibilityLabel((item.isMuted ?? false) ? "Bunyikan pembaruan" : "Bisukan pembaruan")
            }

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
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }

    private func chapterSubtitle(_ item: Bookmark, progress: ChapterProgress?) -> String {
        if let progress {
            return "Ch. \(progress.chapterNumber) · hal \(progress.pageIndex + 1)/\(max(progress.pageCount, 1))"
        }
        if let latest = item.latestChapterNumber {
            return "Ch. \(latest)"
        }
        return ""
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

    @ViewBuilder
    private var downloadRows: some View {
        Section {
            HStack {
                Text("Pemakaian")
                Spacer()
                Text(Formatters.bytes(downloads.totalBytes()))
                    .foregroundStyle(.secondary)
            }
            if !downloadedItems.isEmpty {
                Button(role: .destructive) {
                    downloads.deleteAll()
                } label: {
                    IconLabel(title: "Hapus semua unduhan", icon: Ph.trash)
                }
            }
        }

        if !activeQueue.isEmpty {
            Section("Antrean (\(activeQueue.count))") {
                ForEach(activeQueue, id: \.chapterID) { item in
                    HStack(spacing: Spacing.m) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.mangaTitle) · Ch. \(item.chapterNumber)")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            switch item.state {
                            case .downloading:
                                ProgressView(value: downloads.progress[item.chapterID] ?? 0)
                            case .queued:
                                Text("Menunggu antrean")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            case .failed:
                                Text("Gagal mengunduh")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            default:
                                EmptyView()
                            }
                        }
                        Spacer()
                        Button {
                            downloads.cancel(chapterID: item.chapterID)
                        } label: {
                            PIcon(icon: Ph.xCircle, color: AppColor.textSecondary, size: 18)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Batalkan unduhan")
                    }
                }
            }
        }

        if doneItems.isEmpty && activeQueue.isEmpty {
            ContentUnavailableView {
                Label { Text("Belum ada chapter terunduh") } icon: { PIcon(icon: Ph.downloadSimple, weight: .duotone, color: AppColor.textSecondary, size: 44) }
            } description: {
                Text("Unduh chapter dari halaman Detail untuk membaca tanpa jaringan.")
            } actions: {
                EmptyView()
            }
            .listRowSeparator(.hidden)
        }

        ForEach(groupedDownloads, id: \.mangaID) { group in
            Section {
                ForEach(group.items, id: \.chapterID) { item in
                    NavigationLink {
                        ReaderView(
                            chapterID: item.chapterID,
                            mangaID: item.mangaID,
                            mangaTitle: item.mangaTitle,
                            coverURL: nil
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Chapter \(item.chapterNumber)")
                                .font(.subheadline.weight(.medium))
                            Text(Formatters.bytes(item.byteSize))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            downloads.delete(chapterID: item.chapterID)
                        } label: {
                            IconLabel(title: Strings.Common.delete, icon: Ph.trash)
                        }
                    }
                }
            } header: {
                HStack {
                    Text(group.title)
                    Spacer()
                    Button("Hapus seri") {
                        downloads.deleteSeries(mangaID: group.mangaID)
                    }
                    .font(.caption2)
                }
            }
        }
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
            return (mangaID: id, title: entry.0, items: entry.1.sorted { $0.chapterNumber > $1.chapterNumber })
        }
    }

    // MARK: - Riwayat

    @ViewBuilder
    private var historyRows: some View {
        if progressItems.isEmpty {
            ContentUnavailableView {
                Label { Text("Belum ada riwayat baca") } icon: { PIcon(icon: Ph.clockCounterClockwise, weight: .duotone, color: AppColor.textSecondary, size: 44) }
            } description: {
                Text("Riwayat chapter yang Anda buka akan muncul di sini.")
            } actions: {
                EmptyView()
            }
            .listRowSeparator(.hidden)
        } else {
            Section {
                Button(role: .destructive) {
                    store.clearHistory()
                } label: {
                    IconLabel(title: "Hapus semua riwayat", icon: Ph.trash)
                }
            }
        }

        ForEach(Array(progressItems.enumerated()), id: \.element.chapterID) { index, item in
            NavigationLink {
                ReaderView(
                    chapterID: item.chapterID,
                    mangaID: item.mangaID,
                    mangaTitle: item.mangaTitle,
                    coverURL: item.coverURL
                )
            } label: {
                HStack(spacing: Spacing.m) {
                    CoverThumb(url: URL(string: item.coverURL ?? ""), width: 40, height: 60, shouldLoad: windowHistory.shouldLoad(index))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.mangaTitle)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text("Chapter \(item.chapterNumber) · hal \(item.pageIndex + 1)/\(max(item.pageCount, 1))\(item.isCompleted ? " · selesai" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onAppear { windowHistory.appear(index) }
            .onDisappear { windowHistory.disappear(index) }
            .swipeActions {
                Button(role: .destructive) {
                    store.removeProgress(chapterID: item.chapterID)
                } label: {
                    IconLabel(title: Strings.Common.delete, icon: Ph.trash)
                }
            }
        }
    }
}
