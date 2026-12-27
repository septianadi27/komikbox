import Foundation
import Observation

enum RankPeriod: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case allTime = "all_time"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: return "Harian"
        case .weekly: return "Mingguan"
        case .allTime: return "Semua waktu"
        }
    }
}

struct HomeSnapshot: Codable {
    var recommendations: [MangaCard]
    var top: [MangaCard]
}

@Observable
@MainActor
final class HomeViewModel {
    var recommendations: [MangaCard] = []
    var top: [MangaCard] = []
    var rankPeriod: RankPeriod = .daily
    var continueItems: [ContinueItem] = []
    var updateItems: [Bookmark] = []
    var isLoading = false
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

    func load(store: LibraryStore) async {
        isLoading = true
        errorMessage = nil
        refreshLocal(store: store)

        await store.refreshUpdates(api: api)
        refreshLocal(store: store)

        do {
            async let recoTask = api.recommendationList(slug: "home")
            async let topTask = api.top(limit: 12, filter: rankPeriod.rawValue)
            let (reco, topEnv) = try await (recoTask, topTask)
            recommendations = reco.mangas ?? []
            top = topEnv.data ?? []
            isOffline = false
            saveSnapshot(store: store)
        } catch {
            isOffline = true
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat beranda"
            if recommendations.isEmpty && top.isEmpty {
                loadSnapshot(store: store)
            }
        }

        hasLoaded = true
        isLoading = false
    }

    func loadRank(store: LibraryStore) async {
        errorMessage = nil
        do {
            let env = try await api.top(limit: 24, filter: rankPeriod.rawValue)
            top = env.data ?? []
            isOffline = false
        } catch {
            isOffline = true
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat ranking"
        }
    }

    private func refreshLocal(store: LibraryStore) {
        continueItems = store.continueItems()
        updateItems = store.updateItems()
    }

    private func saveSnapshot(store: LibraryStore) {
        let snap = HomeSnapshot(recommendations: recommendations, top: top)
        if let data = try? JSONEncoder().encode(snap) {
            store.saveSnapshot(key: "home", data: data)
        }
    }

    private func loadSnapshot(store: LibraryStore) {
        guard let record = store.snapshot(key: "home"),
              let snap = try? JSONDecoder().decode(HomeSnapshot.self, from: record.json) else { return }
        recommendations = snap.recommendations
        top = snap.top
    }
}
