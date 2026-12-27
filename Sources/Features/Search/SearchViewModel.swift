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
    var errorMessage: String?

    private var api = APIClient()
    private var baseURL: URL?

    func configure(baseURL: URL) {
        if self.baseURL != baseURL {
            self.baseURL = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    func loadSuggestions() async {
        guard suggestions.isEmpty else { return }
        if let env = try? await api.top(limit: 12, filter: nil) {
            suggestions = env.data ?? []
        }
    }

    func search(_ raw: String, store: LibraryStore?) async {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            results = []
            errorMessage = nil
            return
        }
        isSearching = true
        errorMessage = nil
        var params: [String: String] = ["limit": "24"]
        switch field {
        case .title: params["q"] = query
        case .author: params["author"] = query
        case .artist: params["artist"] = query
        }
        do {
            let env = try await api.list(query: params)
            results = env.data ?? []
            store?.recordSearch(query)
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? "Pencarian gagal"
        }
        isSearching = false
    }
}
