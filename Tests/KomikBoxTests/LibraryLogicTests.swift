import XCTest
import SwiftData
@testable import KomikBox

@MainActor
final class LibraryLogicTests: XCTestCase {
    /// Simpan container agar tidak dilepas selama test berjalan (ModelContext tidak cukup menjaga container tetap hidup).
    private var container: ModelContainer?

    private func makeStore() throws -> LibraryStore {
        let schema = Schema([
            Bookmark.self,
            ChapterProgress.self,
            DownloadedChapter.self,
            SearchHistory.self,
            MangaSnapshot.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: config)
        self.container = container
        return LibraryStore(context: container.mainContext)
    }

    func testBookmarkUpsertIsUnique() throws {
        let store = try makeStore()
        store.upsertBookmark(mangaID: "m1", title: "Satu", coverURLString: nil, latestChapterNumber: 10, status: .reading)
        store.upsertBookmark(mangaID: "m1", title: "Satu", coverURLString: nil, latestChapterNumber: 11, status: .completed)
        let all = store.bookmarks()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.readingStatus, .completed)
        XCTAssertEqual(all.first?.latestChapterNumber, 11)
    }

    func testBadgeUsesSeenAndMarkSeenClearsIt() throws {
        let store = try makeStore()
        store.upsertBookmark(mangaID: "m1", title: "Satu", coverURLString: nil, latestChapterNumber: 10, status: .reading)
        XCTAssertEqual(store.badgeCount(), 0)

        let item = try XCTUnwrap(store.bookmark(mangaID: "m1"))
        item.latestChapterNumber = 12
        item.latestChapterNumberValue = 12
        XCTAssertEqual(store.badgeCount(), 1)
        XCTAssertEqual(store.updateItems().count, 1)

        store.markSeen(mangaID: "m1")
        XCTAssertEqual(store.badgeCount(), 0)
    }

    func testProgressClampsAndDeduplicates() throws {
        let store = try makeStore()
        store.recordProgress(
            chapterID: "c1", mangaID: "m1", mangaTitle: "Satu", coverURLString: nil,
            chapterNumber: 1, pageIndex: 99, pageOffset: 5, pageCount: 10, nextChapterID: "c2"
        )
        store.recordProgress(
            chapterID: "c1", mangaID: "m1", mangaTitle: "Satu", coverURLString: nil,
            chapterNumber: 1, pageIndex: 3, pageOffset: 0.5, pageCount: 10, nextChapterID: "c2"
        )
        let progress = try XCTUnwrap(store.progress(chapterID: "c1"))
        XCTAssertEqual(progress.pageIndex, 3)
        XCTAssertEqual(progress.pageOffset, 0.5, accuracy: 0.0001)
        XCTAssertEqual(store.history().count, 1)

        let items = store.continueItems()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.chapterID, "c1")
        XCTAssertEqual(items.first?.pageIndex, 3)
    }

    func testCompletedWithNextChapterContinuesToNext() throws {
        let store = try makeStore()
        store.recordProgress(
            chapterID: "c1", mangaID: "m1", mangaTitle: "Satu", coverURLString: nil,
            chapterNumber: 5, pageIndex: 9, pageOffset: 1, pageCount: 10, nextChapterID: "c2"
        )
        store.markCompleted(chapterID: "c1")
        XCTAssertEqual(store.progress(chapterID: "c1")?.isCompleted, true)

        let items = store.continueItems()
        XCTAssertEqual(items.first?.chapterID, "c2")
        XCTAssertEqual(items.first?.chapterNumber, 6)
        XCTAssertEqual(items.first?.pageIndex, 0)
    }

    func testCompletedWithoutNextChapterIsHidden() throws {
        let store = try makeStore()
        store.recordProgress(
            chapterID: "c9", mangaID: "m2", mangaTitle: "Dua", coverURLString: nil,
            chapterNumber: 9, pageIndex: 4, pageOffset: 1, pageCount: 5, nextChapterID: nil
        )
        store.markCompleted(chapterID: "c9")
        XCTAssertTrue(store.continueItems().isEmpty)
    }

    func testFractionalChapterNumbersPersist() throws {
        let store = try makeStore()
        store.upsertBookmark(mangaID: "m1", title: "Satu", coverURLString: nil, latestChapterNumber: 112.3, status: .reading)
        let bookmark = try XCTUnwrap(store.bookmark(mangaID: "m1"))
        XCTAssertEqual(bookmark.latestNumber ?? 0, 112.3, accuracy: 0.001)

        store.recordProgress(
            chapterID: "c1", mangaID: "m1", mangaTitle: "Satu", coverURLString: nil,
            chapterNumber: 12.5, pageIndex: 0, pageOffset: 0, pageCount: 20, nextChapterID: nil
        )
        let progress = try XCTUnwrap(store.progress(chapterID: "c1"))
        XCTAssertEqual(progress.chapterNumberDisplay, 12.5, accuracy: 0.001)
        XCTAssertEqual(store.continueItems().first?.chapterNumber ?? 0, 12.5, accuracy: 0.001)
    }

    func testSearchHistoryDeduplicates() throws {
        let store = try makeStore()
        store.recordSearch("emperor")
        store.recordSearch("  emperor  ")
        store.recordSearch("solo")
        let context = try XCTUnwrap(container).mainContext
        let history = try context.fetch(
            FetchDescriptor<SearchHistory>(sortBy: [SortDescriptor(\.at, order: .reverse)])
        )
        XCTAssertEqual(history.count, 2)
        XCTAssertEqual(history.first?.query, "solo")
    }
}
