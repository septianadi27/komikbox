import SwiftUI
import SwiftData

@main
struct KomikBoxApp: App {
    private let container: ModelContainer
    @State private var settings: AppSettings
    @State private var store: LibraryStore
    @State private var downloads: DownloadManager

    init() {
        ImageCacheSetup.configure()
        NetworkMonitor.shared.start()

        let createdContainer: ModelContainer
        do {
            createdContainer = try ModelContainer(
                for: Bookmark.self, ChapterProgress.self, DownloadedChapter.self, SearchHistory.self, MangaSnapshot.self
            )
        } catch {
            fatalError("Gagal membuat penyimpanan lokal: \(error)")
        }
        self.container = createdContainer

        let settings = AppSettings()
        let store = LibraryStore(context: createdContainer.mainContext)
        let downloads = DownloadManager(context: createdContainer.mainContext, settings: settings)
        _settings = State(initialValue: settings)
        _store = State(initialValue: store)
        _downloads = State(initialValue: downloads)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(store)
                .environment(downloads)
                .modelContainer(container)
        }
    }
}
