import Foundation
import SwiftData

@Model
final class Bookmark {
    @Attribute(.unique) var mangaID: String
    var title: String
    var coverURL: String?
    var readingStatusRaw: String
    var latestChapterNumber: Int?
    var latestChapterNumberValue: Double?
    var latestChapterID: String?
    var seenLatestChapterNumber: Int?
    var seenLatestChapterNumberValue: Double?
    var totalChapters: Int?
    var isMuted: Bool?
    var addedAt: Date
    var updatedAt: Date

    init(
        mangaID: String,
        title: String,
        coverURL: String?,
        readingStatus: ReadingStatus,
        latestChapterNumber: Int?,
        latestChapterID: String? = nil,
        seenLatestChapterNumber: Int?,
        isMuted: Bool? = nil,
        addedAt: Date = Date(),
        updatedAt: Date = Date(),
        latestChapterNumberValue: Double? = nil,
        seenLatestChapterNumberValue: Double? = nil,
        totalChapters: Int? = nil
    ) {
        self.mangaID = mangaID
        self.title = title
        self.coverURL = coverURL
        self.readingStatusRaw = readingStatus.rawValue
        self.latestChapterNumber = latestChapterNumber
        self.latestChapterID = latestChapterID
        self.seenLatestChapterNumber = seenLatestChapterNumber
        self.isMuted = isMuted
        self.addedAt = addedAt
        self.updatedAt = updatedAt
        self.latestChapterNumberValue = latestChapterNumberValue
        self.seenLatestChapterNumberValue = seenLatestChapterNumberValue
        self.totalChapters = totalChapters
    }

    var readingStatus: ReadingStatus {
        get { ReadingStatus(rawValue: readingStatusRaw) ?? .reading }
        set { readingStatusRaw = newValue.rawValue }
    }

    /// Nomor chapter pecahan (mis. 12.5) — fallback ke nilai Int lama.
    var latestNumber: Double? {
        latestChapterNumberValue ?? latestChapterNumber.map(Double.init)
    }

    var seenNumber: Double? {
        seenLatestChapterNumberValue ?? seenLatestChapterNumber.map(Double.init)
    }

    var hasUpdate: Bool {
        guard isMuted != true else { return false }
        guard let latest = latestNumber, let seen = seenNumber else {
            return false
        }
        return latest > seen
    }
}

@Model
final class ChapterProgress {
    @Attribute(.unique) var chapterID: String
    var mangaID: String
    var mangaTitle: String
    var coverURL: String?
    var chapterNumber: Int
    var chapterNumberValue: Double?
    var totalChapters: Int?
    var pageIndex: Int
    var pageOffset: Double
    var pageCount: Int
    var isCompleted: Bool
    var nextChapterID: String?
    var updatedAt: Date

    init(
        chapterID: String,
        mangaID: String,
        mangaTitle: String,
        coverURL: String?,
        chapterNumber: Int,
        pageIndex: Int,
        pageOffset: Double,
        pageCount: Int,
        isCompleted: Bool,
        nextChapterID: String?,
        updatedAt: Date = Date(),
        chapterNumberValue: Double? = nil,
        totalChapters: Int? = nil
    ) {
        self.chapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.coverURL = coverURL
        self.chapterNumber = chapterNumber
        self.chapterNumberValue = chapterNumberValue
        self.totalChapters = totalChapters
        self.pageIndex = pageIndex
        self.pageOffset = pageOffset
        self.pageCount = pageCount
        self.isCompleted = isCompleted
        self.nextChapterID = nextChapterID
        self.updatedAt = updatedAt
    }

    var chapterNumberDisplay: Double {
        chapterNumberValue ?? Double(chapterNumber)
    }
}

@Model
final class DownloadedChapter {
    @Attribute(.unique) var chapterID: String
    var mangaID: String
    var mangaTitle: String
    var chapterNumber: Int
    var chapterNumberValue: Double?
    var qualityRaw: String
    var pageCount: Int
    var byteSize: Int64
    var localPath: String
    var stateRaw: String
    var siblingChapterNumbers: [Int]
    var orderedChapterIDs: [String]
    var pageWidths: [Int]?
    var pageHeights: [Int]?
    var downloadedAt: Date

    init(
        chapterID: String,
        mangaID: String,
        mangaTitle: String,
        chapterNumber: Int,
        quality: DownloadQuality,
        pageCount: Int = 0,
        byteSize: Int64 = 0,
        localPath: String = "",
        state: DownloadState = .queued,
        siblingChapterNumbers: [Int] = [],
        orderedChapterIDs: [String] = [],
        pageWidths: [Int]? = nil,
        pageHeights: [Int]? = nil,
        downloadedAt: Date = Date(),
        chapterNumberValue: Double? = nil
    ) {
        self.chapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.chapterNumber = chapterNumber
        self.chapterNumberValue = chapterNumberValue
        self.qualityRaw = quality.rawValue
        self.pageCount = pageCount
        self.byteSize = byteSize
        self.localPath = localPath
        self.stateRaw = state.rawValue
        self.siblingChapterNumbers = siblingChapterNumbers
        self.orderedChapterIDs = orderedChapterIDs
        self.pageWidths = pageWidths
        self.pageHeights = pageHeights
        self.downloadedAt = downloadedAt
    }

    var state: DownloadState {
        get { DownloadState(rawValue: stateRaw) ?? .queued }
        set { stateRaw = newValue.rawValue }
    }

    var chapterNumberDisplay: Double {
        chapterNumberValue ?? Double(chapterNumber)
    }
}

enum DownloadState: String {
    case queued
    case downloading
    case done
    case failed
}

@Model
final class SearchHistory {
    var query: String
    var at: Date

    init(query: String, at: Date = Date()) {
        self.query = query
        self.at = at
    }
}

@Model
final class MangaSnapshot {
    @Attribute(.unique) var key: String
    var json: Data
    var fetchedAt: Date

    init(key: String, json: Data, fetchedAt: Date = Date()) {
        self.key = key
        self.json = json
        self.fetchedAt = fetchedAt
    }
}
