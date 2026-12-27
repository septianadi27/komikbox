import Foundation
import SwiftData
import Observation

enum BookmarkSort: String, CaseIterable, Identifiable {
    case latestRelease
    case updated
    case addedTime

    var id: String { rawValue }

    var label: String {
        switch self {
        case .latestRelease: return "Update terbaru"
        case .updated: return "Terakhir dibaca"
        case .addedTime: return "Ditambahkan"
        }
    }
}

struct ContinueItem: Identifiable, Equatable {
    var id: String { mangaID }

    let mangaID: String
    let title: String
    let coverURL: URL?
    let chapterID: String
    let chapterNumber: Int
    let pageIndex: Int
    let pageOffset: Double
    let pageCount: Int
}

@Observable
@MainActor
final class LibraryStore {
    @ObservationIgnored let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    private func save() {
        try? context.save()
    }

    // MARK: - Bookmark

    func bookmark(mangaID: String) -> Bookmark? {
        let descriptor = FetchDescriptor<Bookmark>(predicate: #Predicate<Bookmark> { $0.mangaID == mangaID })
        return (try? context.fetch(descriptor))?.first
    }

    func bookmarks(status: ReadingStatus? = nil, sort: BookmarkSort = .latestRelease) -> [Bookmark] {
        let all = (try? context.fetch(FetchDescriptor<Bookmark>())) ?? []
        let filtered = status.map { value in all.filter { $0.readingStatus == value } } ?? all
        switch sort {
        case .latestRelease:
            return filtered.sorted { ($0.latestChapterNumber ?? 0) > ($1.latestChapterNumber ?? 0) }
        case .updated:
            return filtered.sorted { $0.updatedAt > $1.updatedAt }
        case .addedTime:
            return filtered.sorted { $0.addedAt > $1.addedAt }
        }
    }

    func upsertBookmark(
        mangaID: String,
        title: String,
        coverURLString: String?,
        latestChapterNumber: Int?,
        status: ReadingStatus
    ) {
        if let existing = bookmark(mangaID: mangaID) {
            existing.title = title
            existing.coverURL = coverURLString
            existing.readingStatus = status
            existing.latestChapterNumber = latestChapterNumber ?? existing.latestChapterNumber
            existing.updatedAt = Date()
        } else {
            let item = Bookmark(
                mangaID: mangaID,
                title: title,
                coverURL: coverURLString,
                readingStatus: status,
                latestChapterNumber: latestChapterNumber,
                seenLatestChapterNumber: latestChapterNumber
            )
            context.insert(item)
        }
        save()
    }

    func setStatus(mangaID: String, status: ReadingStatus) {
        guard let item = bookmark(mangaID: mangaID) else { return }
        item.readingStatus = status
        item.updatedAt = Date()
        save()
    }

    func removeBookmark(mangaID: String) {
        guard let item = bookmark(mangaID: mangaID) else { return }
        context.delete(item)
        save()
    }

    func markSeen(mangaID: String) {
        guard let item = bookmark(mangaID: mangaID) else { return }
        item.seenLatestChapterNumber = item.latestChapterNumber
        save()
    }

    func updateItems() -> [Bookmark] {
        bookmarks().filter { $0.hasUpdate }
    }

    func badgeCount() -> Int {
        updateItems().count
    }

    func refreshUpdates(api: APIClient) async {
        for item in bookmarks() {
            if let detail = try? await api.detail(id: item.mangaID) {
                item.latestChapterNumber = detail.latestChapterNumber
                item.updatedAt = Date()
            }
        }
        save()
    }

    // MARK: - Progress

    func progress(chapterID: String) -> ChapterProgress? {
        let descriptor = FetchDescriptor<ChapterProgress>(predicate: #Predicate<ChapterProgress> { $0.chapterID == chapterID })
        return (try? context.fetch(descriptor))?.first
    }

    func recordProgress(
        chapterID: String,
        mangaID: String,
        mangaTitle: String,
        coverURLString: String?,
        chapterNumber: Int,
        pageIndex: Int,
        pageOffset: Double,
        pageCount: Int,
        nextChapterID: String?
    ) {
        let safeCount = max(pageCount, 0)
        let safeIndex = max(0, min(pageIndex, max(safeCount - 1, 0)))
        let safeOffset = min(max(pageOffset, 0), 1)

        if let existing = progress(chapterID: chapterID) {
            existing.mangaID = mangaID
            existing.mangaTitle = mangaTitle
            existing.coverURL = coverURLString
            existing.chapterNumber = chapterNumber
            existing.pageIndex = safeIndex
            existing.pageOffset = safeOffset
            existing.pageCount = safeCount
            if let nextChapterID { existing.nextChapterID = nextChapterID }
            existing.updatedAt = Date()
        } else {
            context.insert(
                ChapterProgress(
                    chapterID: chapterID,
                    mangaID: mangaID,
                    mangaTitle: mangaTitle,
                    coverURL: coverURLString,
                    chapterNumber: chapterNumber,
                    pageIndex: safeIndex,
                    pageOffset: safeOffset,
                    pageCount: safeCount,
                    isCompleted: false,
                    nextChapterID: nextChapterID
                )
            )
        }
        save()
    }

    func markCompleted(chapterID: String) {
        guard let item = progress(chapterID: chapterID) else { return }
        item.isCompleted = true
        item.updatedAt = Date()
        save()
    }

    func clearHistory() {
        let all = (try? context.fetch(FetchDescriptor<ChapterProgress>())) ?? []
        all.forEach { context.delete($0) }
        save()
    }

    func removeProgress(chapterID: String) {
        guard let item = progress(chapterID: chapterID) else { return }
        context.delete(item)
        save()
    }

    func continueItems() -> [ContinueItem] {
        let descriptor = FetchDescriptor<ChapterProgress>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        let all = (try? context.fetch(descriptor)) ?? []
        var seenManga = Set<String>()
        var items: [ContinueItem] = []

        for entry in all {
            guard !seenManga.contains(entry.mangaID) else { continue }
            seenManga.insert(entry.mangaID)
            let cover = URL(string: entry.coverURL ?? "")
            if entry.isCompleted {
                guard let next = entry.nextChapterID, !next.isEmpty else { continue }
                items.append(
                    ContinueItem(
                        mangaID: entry.mangaID,
                        title: entry.mangaTitle,
                        coverURL: cover,
                        chapterID: next,
                        chapterNumber: entry.chapterNumber + 1,
                        pageIndex: 0,
                        pageOffset: 0,
                        pageCount: 0
                    )
                )
            } else {
                items.append(
                    ContinueItem(
                        mangaID: entry.mangaID,
                        title: entry.mangaTitle,
                        coverURL: cover,
                        chapterID: entry.chapterID,
                        chapterNumber: entry.chapterNumber,
                        pageIndex: entry.pageIndex,
                        pageOffset: entry.pageOffset,
                        pageCount: entry.pageCount
                    )
                )
            }
        }
        return items
    }

    func history() -> [ChapterProgress] {
        let descriptor = FetchDescriptor<ChapterProgress>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    // MARK: - Search history

    func recordSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let existing = (try? context.fetch(FetchDescriptor<SearchHistory>())) ?? []
        if let match = existing.first(where: { $0.query.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            match.at = Date()
        } else {
            context.insert(SearchHistory(query: trimmed))
        }
        if existing.count > 20 {
            let sorted = existing.sorted { $0.at < $1.at }
            sorted.prefix(existing.count - 20).forEach { context.delete($0) }
        }
        save()
    }

    func searchHistory(limit: Int = 8) -> [SearchHistory] {
        let descriptor = FetchDescriptor<SearchHistory>(sortBy: [SortDescriptor(\.at, order: .reverse)])
        let all = (try? context.fetch(descriptor)) ?? []
        return Array(all.prefix(limit))
    }

    func removeSearch(_ query: String) {
        let all = (try? context.fetch(FetchDescriptor<SearchHistory>())) ?? []
        all.filter { $0.query == query }.forEach { context.delete($0) }
        save()
    }

    // MARK: - Snapshots

    func saveSnapshot(key: String, data: Data) {
        let descriptor = FetchDescriptor<MangaSnapshot>(predicate: #Predicate<MangaSnapshot> { $0.key == key })
        if let existing = (try? context.fetch(descriptor))?.first {
            existing.json = data
            existing.fetchedAt = Date()
        } else {
            context.insert(MangaSnapshot(key: key, json: data))
        }
        save()
    }

    func snapshot(key: String) -> MangaSnapshot? {
        let descriptor = FetchDescriptor<MangaSnapshot>(predicate: #Predicate<MangaSnapshot> { $0.key == key })
        return (try? context.fetch(descriptor))?.first
    }
}
