import Foundation
import Observation

struct BrowseQuery: Equatable {
    var q: String?
    var format: String?
    var status: String?
    var type: String?
    var genres: [String] = []
    var themes: [String] = []
    var subformats: [String] = []
    var minChapters: Int?
    var author: String?
    var artist: String?
    var sort: String = "latest"
    var order: String = "desc"

    func params(offset: Int, limit: Int) -> [String: String] {
        var result: [String: String] = ["limit": "\(limit)", "offset": "\(offset)"]
        if let q, !q.isEmpty { result["q"] = q }
        if let format, !format.isEmpty { result["format"] = format }
        if let status, !status.isEmpty { result["status"] = status }
        if let type, !type.isEmpty, type == "project" || type == "mirror" { result["type"] = type }
        if !genres.isEmpty { result["genre"] = genres.joined(separator: ",") }
        if !themes.isEmpty { result["theme"] = themes.joined(separator: ",") }
        if !subformats.isEmpty { result["subformat"] = subformats.joined(separator: ",") }
        if let minChapters, minChapters > 0 { result["min"] = "\(minChapters)" }
        if let author, !author.isEmpty { result["author"] = author }
        if let artist, !artist.isEmpty { result["artist"] = artist }
        result["sort"] = sort
        result["sort_order"] = order
        return result
    }
}

extension BrowseQuery {
    var activeFilterCount: Int {
        var count = 0
        if let q, !q.isEmpty { count += 1 }
        if format != nil { count += 1 }
        if status != nil { count += 1 }
        if type != nil { count += 1 }
        if !genres.isEmpty { count += 1 }
        if !themes.isEmpty { count += 1 }
        if !subformats.isEmpty { count += 1 }
        if minChapters != nil { count += 1 }
        if let author, !author.isEmpty { count += 1 }
        if let artist, !artist.isEmpty { count += 1 }
        return count
    }

    var activeChips: [(label: String, clear: (inout BrowseQuery) -> Void)] {
        var result: [(String, (inout BrowseQuery) -> Void)] = []
        if format != nil { result.append(("Format", { $0.format = nil })) }
        if status != nil { result.append(("Status", { $0.status = nil })) }
        if type != nil { result.append(("Sumber", { $0.type = nil })) }
        if !genres.isEmpty { result.append(("Genre (\(genres.count))", { $0.genres = [] })) }
        if !themes.isEmpty { result.append(("Tema (\(themes.count))", { $0.themes = [] })) }
        if !subformats.isEmpty { result.append(("Subformat (\(subformats.count))", { $0.subformats = [] })) }
        if minChapters != nil { result.append(("Min chapter", { $0.minChapters = nil })) }
        if let author, !author.isEmpty { result.append(("Author: \(author)", { $0.author = nil })) }
        if let artist, !artist.isEmpty { result.append(("Artist: \(artist)", { $0.artist = nil })) }
        return result
    }
}

@Observable
@MainActor
final class BrowseViewModel {
    var query = BrowseQuery()
    var items: [MangaCard] = []
    var taxonomies: [String: [TaxonomyItem]] = [:]
    var isLoading = false
    var isLoadingMore = false
    var hasNext = false
    var errorMessage: String?

    private var offset = 0
    private let limit = 24
    private var api = APIClient()
    private var baseURL: URL?
    private var generation = 0

    func configure(baseURL: URL) {
        if self.baseURL != baseURL {
            self.baseURL = baseURL
            api = APIClient(baseURL: baseURL)
        }
    }

    func loadTaxonomies() async {
        guard taxonomies.isEmpty else { return }
        for type in ["genre", "theme", "subformat", "format"] {
            if let list = try? await api.taxonomy(type: type) {
                taxonomies[type] = list
            }
        }
    }

    func reload() async {
        generation += 1
        let myGeneration = generation
        isLoading = true
        errorMessage = nil
        offset = 0
        do {
            let env = try await api.list(query: query.params(offset: 0, limit: limit))
            guard myGeneration == generation else { return }
            items = env.data ?? []
            hasNext = env.meta?.hasNext ?? false
            offset = items.count
        } catch {
            guard myGeneration == generation else { return }
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat katalog"
            hasNext = false
        }
        isLoading = false
    }

    func loadMore() async {
        guard hasNext, !isLoadingMore, !isLoading else { return }
        isLoadingMore = true
        do {
            let env = try await api.list(query: query.params(offset: offset, limit: limit))
            items.append(contentsOf: env.data ?? [])
            hasNext = env.meta?.hasNext ?? false
            offset = items.count
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat halaman berikutnya"
        }
        isLoadingMore = false
    }
}
