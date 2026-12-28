import SwiftUI
import PhosphorSwift
import SwiftData

struct LibraryView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case bookmarks = "Bookmark"
        case downloads = "Unduhan"
        case history = "Riwayat"

        var id: String { rawValue }
    }

    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads

    @Query(sort: \Bookmark.updatedAt, order: .reverse) private var bookmarks: [Bookmark]
    @Query(sort: \DownloadedChapter.downloadedAt, order: .reverse) private var downloadedItems: [DownloadedChapter]
    @Query(sort: \ChapterProgress.updatedAt, order: .reverse) private var progressItems: [ChapterProgress]

    @State private var segment: Segment = .bookmarks
    @State private var statusFilter: ReadingStatus? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Segmen", selection: $segment) {
                    ForEach(Segment.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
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
            }
            .navigationTitle("Rak")
        }
    }

    // MARK: - Bookmark

    @ViewBuilder
    private var bookmarkRows: some View {
        let filtered: [Bookmark] = {
            guard let statusFilter else { return bookmarks }
            return bookmarks.filter { $0.readingStatus == statusFilter }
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
        }

        if filtered.isEmpty {
            Text("Belum ada bookmark")
                .foregroundStyle(.secondary)
        }

        ForEach(filtered, id: \.mangaID) { item in
            NavigationLink {
                SeriesDetailView(mangaID: item.mangaID, title: item.title, coverURL: item.coverURL)
            } label: {
                HStack(spacing: Spacing.m) {
                    RemoteImage(url: URL(string: item.coverURL ?? ""))
                        .frame(width: 44, height: 66)
                        .clipShape(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                        Text(bookmarkSubtitle(item))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .swipeActions {
                Button(role: .destructive) {
                    store.removeBookmark(mangaID: item.mangaID)
                } label: {
                    IconLabel(title: Strings.Common.delete, icon: Ph.trash)
                }
            }
        }
    }

    private func bookmarkSubtitle(_ item: Bookmark) -> String {
        var parts = [item.readingStatus.label]
        if let latest = item.latestChapterNumber {
            parts.append("Ch. \(latest)")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Unduhan

    @ViewBuilder
    private var downloadRows: some View {
        let done = downloadedItems.filter { $0.state == .done }

        Section {
            HStack {
                Text("Pemakaian")
                Spacer()
                Text(Formatters.bytes(downloads.totalBytes()))
                    .foregroundStyle(.secondary)
            }
            if !done.isEmpty {
                Button(role: .destructive) {
                    downloads.deleteAll()
                } label: {
                    IconLabel(title: "Hapus semua unduhan", icon: Ph.trash)
                }
            }
        }

        if done.isEmpty {
            Text("Belum ada chapter terunduh")
                .foregroundStyle(.secondary)
        }

        ForEach(done, id: \.chapterID) { item in
            NavigationLink {
                ReaderView(
                    chapterID: item.chapterID,
                    mangaID: item.mangaID,
                    mangaTitle: item.mangaTitle,
                    coverURL: nil
                )
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.mangaTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("Chapter \(item.chapterNumber) · \(Formatters.bytes(item.byteSize))")
                        .font(.caption)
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
    }

    // MARK: - Riwayat

    @ViewBuilder
    private var historyRows: some View {
        if progressItems.isEmpty {
            Text("Belum ada riwayat baca")
                .foregroundStyle(.secondary)
        }

        ForEach(progressItems, id: \.chapterID) { item in
            NavigationLink {
                ReaderView(
                    chapterID: item.chapterID,
                    mangaID: item.mangaID,
                    mangaTitle: item.mangaTitle,
                    coverURL: item.coverURL
                )
            } label: {
                HStack(spacing: Spacing.m) {
                    RemoteImage(url: URL(string: item.coverURL ?? ""))
                        .frame(width: 40, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous))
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
