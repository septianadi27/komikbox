import Foundation
import Observation
import Kingfisher

enum ReaderLogic {
    static func defaultMode(pages: [PageImage], format: String?, preference: ReaderMode?) -> ReaderMode {
        let fmt = (format ?? "").lowercased()
        // Situs mengunci Manhwa/Manhua ke mode Gulir.
        if fmt.contains("manhwa") || fmt.contains("manhua") { return .scroll }
        if let preference { return preference }
        _ = fmt
        if let first = pages.first, first.width > 0, first.height > 0 {
            let ratio = Double(first.height) / Double(first.width)
            return ratio >= 2.2 ? .scroll : .paged
        }
        return .scroll
    }

    static func clampPage(_ index: Int, pageCount: Int) -> Int {
        guard pageCount > 0 else { return 0 }
        return max(0, min(index, pageCount - 1))
    }
}

@Observable
@MainActor
final class ReaderViewModel {
    var chapter: ChapterDetail?
    var pages: [PageImage] = []
    var pageStates: [URL: ImageState] = [:]
    var attempts: [URL: Int] = [:]
    var pageIndex: Int = 0
    var pageOffset: Double = 0
    var chapterNumber: Double = 0
    var isLoading = false
    var errorMessage: String?

    var mangaID: String = ""
    var mangaTitle: String = ""
    var coverURLString: String?
    var currentChapterID: String?
    var orderedChapterIDs: [String] = []
    private var markedCompleted = false

    private var api = APIClient()
    private var baseURL: URL?

    func configure(baseURL: URL) {
        if self.baseURL != baseURL {
            self.baseURL = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    var nextChapterID: String? {
        if let next = chapter?.nextID { return next }
        guard let current = currentChapterID,
              let index = orderedChapterIDs.firstIndex(of: current),
              index + 1 < orderedChapterIDs.count else { return nil }
        return orderedChapterIDs[index + 1]
    }

    var prevChapterID: String? {
        if let prev = chapter?.previousID { return prev }
        guard let current = currentChapterID,
              let index = orderedChapterIDs.firstIndex(of: current),
              index - 1 >= 0 else { return nil }
        return orderedChapterIDs[index - 1]
    }

    func load(
        chapterID: String,
        mangaID: String,
        mangaTitle: String,
        coverURLString: String?,
        settings: AppSettings,
        store: LibraryStore,
        downloads: DownloadManager
    ) async {
        currentChapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.coverURLString = coverURLString
        isLoading = true
        errorMessage = nil
        chapter = nil
        pages = []
        pageStates = [:]
        attempts = [:]
        markedCompleted = false
        orderedChapterIDs = []

        let stored = store.progress(chapterID: chapterID)

        if let record = downloads.doneRecord(chapterID: chapterID) {
            pages = downloads.localPages(chapterID: chapterID)
            chapterNumber = Double(record.chapterNumber)
            orderedChapterIDs = record.orderedChapterIDs
            pageStates = Dictionary(uniqueKeysWithValues: pages.map { ($0.url, ImageState.loading) })
            pageIndex = ReaderLogic.clampPage(stored?.pageIndex ?? 0, pageCount: pages.count)
            pageOffset = stored?.pageOffset ?? 0
        } else {
            do {
                let detail = try await api.chapterDetail(id: chapterID)
                chapter = detail
                chapterNumber = detail.chapterNumber
                pages = ImageURL.pages(chapter: detail, lowQuality: settings.lowQualityImages)
                pageStates = Dictionary(uniqueKeysWithValues: pages.map { ($0.url, ImageState.loading) })
                pageIndex = ReaderLogic.clampPage(stored?.pageIndex ?? 0, pageCount: pages.count)
                pageOffset = stored?.pageOffset ?? 0
                store.recordProgress(
                    chapterID: chapterID,
                    mangaID: mangaID,
                    mangaTitle: mangaTitle,
                    coverURLString: coverURLString,
                    chapterNumber: Int(detail.chapterNumber.rounded()),
                    pageIndex: pageIndex,
                    pageOffset: pageOffset,
                    pageCount: pages.count,
                    nextChapterID: detail.nextID
                )
            } catch {
                errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat chapter"
            }
        }

        isLoading = false
    }

    // MARK: - Images

    func imageSucceeded(_ url: URL) {
        pageStates[url] = .success
    }

    func imageFailed(_ url: URL, error: Error) {
        guard !ImageFailure.isCancellation(error) else { return }
        pageStates[url] = .failed(ImageFailure.classify(error))
    }

    func retry(_ url: URL) {
        ImageCache.default.removeImage(forKey: url.absoluteString)
        pageStates[url] = .loading
        attempts[url, default: 0] += 1
    }

    func retryFailedImages() {
        for (url, state) in pageStates {
            if case .failed = state {
                ImageCache.default.removeImage(forKey: url.absoluteString)
                pageStates[url] = .loading
                attempts[url, default: 0] += 1
            }
        }
    }

    func state(for url: URL) -> ImageState {
        pageStates[url] ?? .loading
    }

    // MARK: - Progress

    func setPage(_ index: Int, offset: Double) {
        pageIndex = ReaderLogic.clampPage(index, pageCount: pages.count)
        pageOffset = min(max(offset, 0), 1)
    }

    func persistProgress(store: LibraryStore) {
        guard let cid = currentChapterID else { return }
        store.recordProgress(
            chapterID: cid,
            mangaID: mangaID,
            mangaTitle: mangaTitle,
            coverURLString: coverURLString,
            chapterNumber: Int(chapterNumber.rounded()),
            pageIndex: pageIndex,
            pageOffset: pageOffset,
            pageCount: pages.count,
            nextChapterID: nextChapterID
        )
    }

    func prefetchNext(settings: AppSettings) async {
        guard let next = nextChapterID else { return }
        guard let detail = try? await api.chapterDetail(id: next) else { return }
        let pages = ImageURL.pages(chapter: detail, lowQuality: settings.lowQualityImages)
        let urls = pages.prefix(2).map { $0.url }
        guard !urls.isEmpty else { return }
        ImagePrefetcher(urls: Array(urls)).start()
    }

    /// Tandai chapter selesai saat kartu akhir chapter benar-benar tampil.
    func completeCurrent(store: LibraryStore) {
        guard !markedCompleted, let cid = currentChapterID else { return }
        markedCompleted = true
        store.markCompleted(chapterID: cid)
    }

    func mode(settings: AppSettings, format: String?, isWideLandscape: Bool) -> ReaderMode {
        var result = ReaderLogic.defaultMode(pages: pages, format: format, preference: settings.readerMode.mode)
        if result == .spread && !isWideLandscape {
            result = .paged
        }
        return result
    }
}
