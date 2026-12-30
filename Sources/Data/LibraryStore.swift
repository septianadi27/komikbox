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
    let chapterNumber: Double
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
            return filtered.sorted { ($0.latestNumber ?? 0) > ($1.latestNumber ?? 0) }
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
        latestChapterNumber: Double?,
        latestChapterID: String? = nil,
        status: ReadingStatus,
        totalChapters: Int? = nil
    ) {
        let rounded = latestChapterNumber.map { Int($0.rounded()) }
        if let existing = bookmark(mangaID: mangaID) {
            existing.title = title
            existing.coverURL = coverURLString
            existing.readingStatus = status
            if let latestChapterNumber {
                existing.latestChapterNumber = rounded
                existing.latestChapterNumberValue = latestChapterNumber
            }
            if let latestChapterID { existing.latestChapterID = latestChapterID }
            if let totalChapters { existing.totalChapters = totalChapters }
            existing.updatedAt = Date()
        } else {
            let item = Bookmark(
                mangaID: mangaID,
                title: title,
                coverURL: coverURLString,
                readingStatus: status,
                latestChapterNumber: rounded,
                latestChapterID: latestChapterID,
                seenLatestChapterNumber: rounded,
                latestChapterNumberValue: latestChapterNumber,
                seenLatestChapterNumberValue: latestChapterNumber,
                totalChapters: totalChapters
            )
            context.insert(item)
        }
        save()
    }

    func toggleMute(mangaID: String) {
        guard let item = bookmark(mangaID: mangaID) else { return }
        item.isMuted = !(item.isMuted ?? false)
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
        item.seenLatestChapterNumberValue = item.latestNumber
        save()
    }

    func updateItems() -> [Bookmark] {
        bookmarks().filter { $0.hasUpdate }
    }

    func badgeCount() -> Int {
        updateItems().count
    }

    private var lastUpdateRefresh: Date?

    func refreshUpdates(api: APIClient, force: Bool = false) async {
        if !force, let last = lastUpdateRefresh, Date().timeIntervalSince(last) < 300 { return }
        lastUpdateRefresh = Date()
        let targets = bookmarks().filter { $0.isMuted != true }.map(\.mangaID)

        await withTaskGroup(of: (String, MangaDetail?).self) { group in
            var iterator = targets.makeIterator()
            for _ in 0..<4 {
                guard let id = iterator.next() else { break }
                group.addTask { (id, try? await api.detail(id: id)) }
            }
            while let (id, detail) = await group.next() {
                if let next = iterator.next() {
                    group.addTask { (next, try? await api.detail(id: next)) }
                }
                guard let detail, let item = bookmark(mangaID: id) else { continue }
                let newNumber = detail.latestChapterNumber ?? 0
                if (item.latestNumber ?? 0) != newNumber {
                    item.latestChapterNumber = Int(newNumber.rounded())
                    item.latestChapterNumberValue = newNumber
                    item.latestChapterID = detail.latestChapterID
                    item.updatedAt = Date()
                }
                if let total = detail.totalChapters {
                    item.totalChapters = total
                }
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
        chapterNumber: Double,
        pageIndex: Int,
        pageOffset: Double,
        pageCount: Int,
        nextChapterID: String?,
        totalChapters: Int? = nil
    ) {
        let safeCount = max(pageCount, 0)
        let safeIndex = max(0, min(pageIndex, max(safeCount - 1, 0)))
        let safeOffset = min(max(pageOffset, 0), 1)

        if let existing = progress(chapterID: chapterID) {
            existing.mangaID = mangaID
            existing.mangaTitle = mangaTitle
            if let coverURLString { existing.coverURL = coverURLString }
            existing.chapterNumber = Int(chapterNumber.rounded())
            existing.chapterNumberValue = chapterNumber
            if let totalChapters { existing.totalChapters = totalChapters }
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
                    chapterNumber: Int(chapterNumber.rounded()),
                    pageIndex: safeIndex,
                    pageOffset: safeOffset,
                    pageCount: safeCount,
                    isCompleted: false,
                    nextChapterID: nextChapterID,
                    chapterNumberValue: chapterNumber,
                    totalChapters: totalChapters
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
                        chapterNumber: entry.chapterNumberDisplay + 1,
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
                        chapterNumber: entry.chapterNumberDisplay,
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

    func clearSearchHistory() {
        let all = (try? context.fetch(FetchDescriptor<SearchHistory>())) ?? []
        all.forEach { context.delete($0) }
        save()
    }

    func removeSearch(_ query: String) {
        let all = (try? context.fetch(FetchDescriptor<SearchHistory>())) ?? []
        all.filter { $0.query == query }.forEach { context.delete($0) }
        save()
    }

    // MARK: - Backup

    struct Backup: Codable {
        struct BookmarkDTO: Codable {
            let mangaID: String
            let title: String
            let coverURL: String?
            let readingStatus: String
            let latestChapterNumber: Int?
            let latestChapterNumberValue: Double?
            let latestChapterID: String?
            let seenLatestChapterNumber: Int?
            let seenLatestChapterNumberValue: Double?
            let totalChapters: Int?
            let isMuted: Bool?
            let addedAt: Date
        }

        struct ProgressDTO: Codable {
            let chapterID: String
            let mangaID: String
            let mangaTitle: String
            let coverURL: String?
            let chapterNumber: Int
            let chapterNumberValue: Double?
            let totalChapters: Int?
            let pageIndex: Int
            let pageOffset: Double
            let pageCount: Int
            let isCompleted: Bool
            let nextChapterID: String?
            let updatedAt: Date
        }

        let version: Int
        let bookmarks: [BookmarkDTO]
        let progress: [ProgressDTO]
    }

    func exportBackupData() -> Data? {
        let backup = Backup(
            version: 1,
            bookmarks: bookmarks().map {
                Backup.BookmarkDTO(
                    mangaID: $0.mangaID, title: $0.title, coverURL: $0.coverURL,
                    readingStatus: $0.readingStatusRaw, latestChapterNumber: $0.latestChapterNumber,
                    latestChapterNumberValue: $0.latestChapterNumberValue,
                    latestChapterID: $0.latestChapterID, seenLatestChapterNumber: $0.seenLatestChapterNumber,
                    seenLatestChapterNumberValue: $0.seenLatestChapterNumberValue,
                    totalChapters: $0.totalChapters,
                    isMuted: $0.isMuted, addedAt: $0.addedAt
                )
            },
            progress: history().map {
                Backup.ProgressDTO(
                    chapterID: $0.chapterID, mangaID: $0.mangaID, mangaTitle: $0.mangaTitle,
                    coverURL: $0.coverURL, chapterNumber: $0.chapterNumber,
                    chapterNumberValue: $0.chapterNumberValue, totalChapters: $0.totalChapters,
                    pageIndex: $0.pageIndex,
                    pageOffset: $0.pageOffset, pageCount: $0.pageCount, isCompleted: $0.isCompleted,
                    nextChapterID: $0.nextChapterID, updatedAt: $0.updatedAt
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(backup)
    }

    @discardableResult
    func importBackupData(_ data: Data) -> Bool {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let backup = try? decoder.decode(Backup.self, from: data) else { return false }
        for dto in backup.bookmarks {
            if let existing = bookmark(mangaID: dto.mangaID) {
                existing.title = dto.title
                existing.coverURL = dto.coverURL
                existing.readingStatusRaw = dto.readingStatus
                existing.latestChapterNumber = dto.latestChapterNumber
                existing.latestChapterNumberValue = dto.latestChapterNumberValue
                existing.latestChapterID = dto.latestChapterID
                existing.seenLatestChapterNumber = dto.seenLatestChapterNumber
                existing.seenLatestChapterNumberValue = dto.seenLatestChapterNumberValue
                if let total = dto.totalChapters { existing.totalChapters = total }
                existing.isMuted = dto.isMuted
            } else {
                let item = Bookmark(
                    mangaID: dto.mangaID, title: dto.title, coverURL: dto.coverURL,
                    readingStatus: ReadingStatus(rawValue: dto.readingStatus) ?? .reading,
                    latestChapterNumber: dto.latestChapterNumber, latestChapterID: dto.latestChapterID,
                    seenLatestChapterNumber: dto.seenLatestChapterNumber, isMuted: dto.isMuted,
                    addedAt: dto.addedAt, updatedAt: dto.addedAt,
                    latestChapterNumberValue: dto.latestChapterNumberValue,
                    seenLatestChapterNumberValue: dto.seenLatestChapterNumberValue,
                    totalChapters: dto.totalChapters
                )
                context.insert(item)
            }
        }
        for dto in backup.progress {
            if let existing = progress(chapterID: dto.chapterID) {
                existing.pageIndex = dto.pageIndex
                existing.pageOffset = dto.pageOffset
                existing.pageCount = dto.pageCount
                existing.isCompleted = existing.isCompleted || dto.isCompleted
                existing.nextChapterID = dto.nextChapterID ?? existing.nextChapterID
                existing.chapterNumberValue = dto.chapterNumberValue ?? existing.chapterNumberValue
                if let total = dto.totalChapters { existing.totalChapters = total }
                existing.updatedAt = dto.updatedAt
            } else {
                context.insert(
                    ChapterProgress(
                        chapterID: dto.chapterID, mangaID: dto.mangaID, mangaTitle: dto.mangaTitle,
                        coverURL: dto.coverURL, chapterNumber: dto.chapterNumber, pageIndex: dto.pageIndex,
                        pageOffset: dto.pageOffset, pageCount: dto.pageCount, isCompleted: dto.isCompleted,
                        nextChapterID: dto.nextChapterID, updatedAt: dto.updatedAt,
                        chapterNumberValue: dto.chapterNumberValue,
                        totalChapters: dto.totalChapters
                    )
                )
            }
        }
        save()
        return true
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
