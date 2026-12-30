import Foundation
import Observation

@Observable
@MainActor
final class SeriesDetailViewModel {
    var detail: MangaDetail?
    var chapters: [ChapterSummary] = []
    var similar: [MangaCard] = []
    var bookmark: Bookmark?
    var progressByChapter: [String: ChapterProgress] = [:]
    var isLoading = false
    var errorMessage: String?
    var chapterFilter: String = ""
    var chapterOrderAscending = false

    private var api = APIClient()
    private var baseURL: URL?
    private(set) var mangaID: String = ""

    func configure(baseURL: URL) {
        if self.baseURL != baseURL {
            self.baseURL = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    func load(mangaID: String, store: LibraryStore) async {
        self.mangaID = mangaID
        isLoading = true
        errorMessage = nil
        bookmark = store.bookmark(mangaID: mangaID)
        refreshProgress(store: store)

        do {
            async let detailTask = api.detail(id: mangaID)
            async let chaptersTask = api.chapters(mangaID: mangaID)
            async let similarTask = api.similar(id: mangaID)
            let (detail, chapters, similarList) = try await (detailTask, chaptersTask, similarTask)
            self.detail = detail
            self.chapters = chapters
            self.similar = similarList
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat seri"
        }

        isLoading = false
    }

    func refreshProgress(store: LibraryStore) {
        var map: [String: ChapterProgress] = [:]
        for item in store.history() {
            map[item.chapterID] = item
        }
        progressByChapter = map
    }

    var authors: [String] {
        (detail?.taxonomy?["Author"] ?? []).compactMap { $0.name }
    }

    var artists: [String] {
        (detail?.taxonomy?["Artist"] ?? []).compactMap { $0.name }
    }

    var filteredChapters: [ChapterSummary] {
        let key = chapterFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = chapterOrderAscending ? chapters.reversed() : chapters
        guard !key.isEmpty else { return Array(base) }
        return base.filter { Formatters.chapter($0.chapterNumber).contains(key) }
    }

    /// Chapter untuk tombol "Lanjutkan / Mulai baca".
    func continueChapter(store: LibraryStore) -> ChapterSummary? {
        guard !chapters.isEmpty else { return nil }
        let mine = store.history().filter { $0.mangaID == mangaID }
        if let latest = mine.first, let index = chapters.firstIndex(where: { $0.chapterID == latest.chapterID }) {
            if latest.isCompleted {
                let nextIndex = index - 1
                if nextIndex >= 0 { return chapters[nextIndex] }
                return chapters.last
            }
            return chapters[index]
        }
        return chapters.last
    }
}
