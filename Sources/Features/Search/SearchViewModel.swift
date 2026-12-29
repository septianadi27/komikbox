import Foundation
import Observation

enum SearchField: String, CaseIterable, Identifiable {
    case title, author, artist

    var id: String { rawValue }

    var label: String {
        switch self {
        case .title: return "Judul"
        case .author: return "Author"
        case .artist: return "Artist"
        }
    }

    var placeholder: String {
        switch self {
        case .title: return "Cari judul manga..."
        case .author: return "Cari author..."
        case .artist: return "Cari artist..."
        }
    }
}

@Observable
@MainActor
final class SearchViewModel {
    var field: SearchField = .title
    var text: String = ""
    var results: [MangaCard] = []
    var suggestions: [MangaCard] = []
    var isSearching = false
    var isLoadingMore = false
    var hasNext = false
    var errorMessage: String?

    private var api = APIClient()
    private var baseURL: URL?
    private var requestToken = 0
    private var offset = 0
    private let limit = 24

    func configure(baseURL: URL) {
        if self.baseURL != baseURL {
            self.baseURL = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    func loadSuggestions() async {
        guard suggestions.isEmpty else { return }
        if let env = try? await api.list(query: ["sort": "popularity", "order": "desc", "limit": "12"]) {
            suggestions = env.data ?? []
        }
    }

    private func params(for query: String, offset: Int) -> [String: String] {
        var params: [String: String] = ["limit": "\(limit)", "offset": "\(offset)"]
        switch field {
        case .title: params["q"] = query
        case .author: params["author"] = query
        case .artist: params["artist"] = query
        }
        return params
    }

    func search(_ raw: String, store: LibraryStore?) async {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            results = []
            hasNext = false
            errorMessage = nil
            return
        }
        requestToken += 1
        let token = requestToken
        isSearching = true
        errorMessage = nil
        do {
            let env = try await api.list(query: params(for: query, offset: 0))
            guard token == requestToken else { return }
            results = env.data ?? []
            hasNext = env.meta?.hasNext ?? false
            offset = results.count
            store?.recordSearch(query)
        } catch {
            guard token == requestToken else { return }
            errorMessage = (error as? APIError)?.errorDescription ?? "Pencarian gagal"
            hasNext = false
        }
        if token == requestToken {
            isSearching = false
        }
    }

    func loadMore() async {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, hasNext, !isLoadingMore else { return }
        requestToken += 1
        let token = requestToken
        isLoadingMore = true
        do {
            let env = try await api.list(query: params(for: query, offset: offset))
            guard token == requestToken else { return }
            results.append(contentsOf: env.data ?? [])
            hasNext = env.meta?.hasNext ?? false
            offset = results.count
        } catch {
            guard token == requestToken else { return }
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat halaman berikutnya"
        }
        isLoadingMore = false
    }
}
