import Foundation
import Observation

enum HomeTab: String, CaseIterable, Identifiable {
    case recommendation
    case daily
    case weekly
    case allTime = "all_time"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .recommendation: return "Rekomendasi"
        case .daily: return "Harian"
        case .weekly: return "Mingguan"
        case .allTime: return "Sepanjang masa"
        }
    }

    var filter: String? {
        self == .recommendation ? nil : rawValue
    }
}

enum FeedChip: String, CaseIterable, Identifiable {
    case project
    case manhwa
    case manhua
    case manga

    var id: String { rawValue }

    var label: String {
        switch self {
        case .project: return "Project"
        case .manhwa: return "Manhwa"
        case .manhua: return "Manhua"
        case .manga: return "Manga"
        }
    }

    var query: [String: String] {
        switch self {
        case .project: return ["type": "project"]
        case .manhwa: return ["format": "manhwa"]
        case .manhua: return ["format": "manhua"]
        case .manga: return ["format": "manga"]
        }
    }
}

struct HomeSnapshot: Codable {
    var recommendations: [MangaCard]
    var rank: [MangaCard]
    var hero: [MangaCard]
    var feed: [MangaCard]
}

@Observable
@MainActor
final class HomeViewModel {
    var recommendations: [MangaCard] = []
    var rankItems: [MangaCard] = []
    var hero: [MangaCard] = []
    var feed: [MangaCard] = []
    var tab: HomeTab = .recommendation
    var feedChip: FeedChip = .project
    var continueItems: [ContinueItem] = []
    var updateItems: [Bookmark] = []
    var isLoading = false
    var isLoadingTab = false
    var hasLoaded = false
    var isOffline = false
    var errorMessage: String?

    private var api = APIClient()
    private var configuredBase: URL?

    func configure(baseURL: URL) {
        if configuredBase != baseURL {
            configuredBase = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    func load(store: LibraryStore, forceRefresh: Bool = false) async {
        isLoading = true
        errorMessage = nil
        refreshLocal(store: store)
        if forceRefresh {
            await APIMemoryCache.shared.clear()
        }
        let updatesTask = Task { await store.refreshUpdates(api: api, force: forceRefresh) }

        do {
            async let recoTask = api.recommendationList(slug: "home")
            async let heroTask = api.recommendationList(slug: "home-hero")
            async let topTask = api.top(limit: 20, filter: HomeTab.daily.rawValue)
            async let feedTask = api.list(query: feedQuery())
            let (reco, heroList, topEnv, feedEnv) = try await (recoTask, heroTask, topTask, feedTask)
            await updatesTask.value
            refreshLocal(store: store)
            recommendations = reco.mangas ?? []
            hero = heroList.mangas ?? []
            rankItems = topEnv.data ?? []
            feed = feedEnv.data ?? []
            isOffline = false
            saveSnapshot(store: store)
        } catch {
            await updatesTask.value
            refreshLocal(store: store)
            isOffline = !NetworkMonitor.shared.isConnected
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat beranda"
            if recommendations.isEmpty && hero.isEmpty {
                loadSnapshot(store: store)
            }
        }

        hasLoaded = true
        isLoading = false
    }

    func select(tab newTab: HomeTab) async {
        tab = newTab
        guard let filter = newTab.filter else { return }
        isLoadingTab = true
        do {
            let env = try await api.top(limit: 20, filter: filter)
            rankItems = env.data ?? []
            isOffline = false
        } catch {
            isOffline = !NetworkMonitor.shared.isConnected
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat ranking"
        }
        isLoadingTab = false
    }

    func select(feedChip newChip: FeedChip) async {
        feedChip = newChip
        await loadFeed()
    }

    func loadFeed() async {
        do {
            let env = try await api.list(query: feedQuery())
            feed = env.data ?? []
            isOffline = false
        } catch {
            isOffline = !NetworkMonitor.shared.isConnected
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat update terbaru"
        }
    }

    private func feedQuery() -> [String: String] {
        var query = feedChip.query
        query["sort"] = "latest"
        query["sort_order"] = "desc"
        query["limit"] = "20"
        return query
    }

    private func refreshLocal(store: LibraryStore) {
        continueItems = store.continueItems()
        updateItems = store.updateItems()
    }

    private func saveSnapshot(store: LibraryStore) {
        let snapshot = HomeSnapshot(recommendations: recommendations, rank: rankItems, hero: hero, feed: feed)
        if let data = try? JSONEncoder().encode(snapshot) {
            store.saveSnapshot(key: "home", data: data)
        }
    }

    private func loadSnapshot(store: LibraryStore) {
        guard let record = store.snapshot(key: "home"),
              let snapshot = try? JSONDecoder().decode(HomeSnapshot.self, from: record.json) else { return }
        recommendations = snapshot.recommendations
        rankItems = snapshot.rank
        hero = snapshot.hero
        feed = snapshot.feed
    }
}
