import Foundation
import Alamofire

enum APIError: Error, LocalizedError {
    case network
    case http(Int)
    case api(Int, String?)
    case decode

    var errorDescription: String? {
        switch self {
        case .network:
            return "Tidak bisa terhubung ke server"
        case .http(let code):
            return "Server menjawab \(code)"
        case .api(_, let message):
            return message ?? "Permintaan ditolak server"
        case .decode:
            return "Format respons tidak dikenali"
        }
    }
}

actor APIClient {
    static let defaultBaseURL = "https://api.shinigami.io/v1"

    private let baseURL: URL
    private let session: Session
    private let decoder = JSONDecoder()

    private static let sharedSession: Session = {
        let configuration = URLSessionConfiguration.af.default
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.requestCachePolicy = .useProtocolCachePolicy
        configuration.urlCache = URLCache(
            memoryCapacity: 20 * 1024 * 1024,
            diskCapacity: 80 * 1024 * 1024,
            directory: nil
        )
        return Session(configuration: configuration)
    }()

    init(baseURL: URL = URL(string: APIClient.defaultBaseURL)!) {
        self.baseURL = baseURL
        self.session = APIClient.sharedSession
    }

    ///	Hapus cache HTTP (dipakai pull-to-refresh agar data benar-benar baru).
    static func clearURLCache() {
        sharedSession.sessionConfiguration.urlCache?.removeAllCachedResponses()
    }

    // MARK: - Core

    private func envelope<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> APIEnvelope<T> {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(url: baseURL.appendingPathComponent(trimmed), resolvingAgainstBaseURL: false) else {
            throw APIError.network
        }
        let items = query
            .filter { !$0.value.isEmpty }
            .sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        if !items.isEmpty {
            components.queryItems = items
        }
        guard let url = components.url else { throw APIError.network }

        let response = await session
            .request(url, headers: ["Accept": "application/json"])
            .serializingData()
            .response

        if let afError = response.error {
            if let urlError = afError.underlyingError as? URLError, urlError.code == .cancelled {
                throw CancellationError()
            }
            throw APIError.network
        }
        if let status = response.response?.statusCode, !(200..<300).contains(status) {
            throw APIError.http(status)
        }
        guard let data = response.data else { throw APIError.network }

        let decoded: APIEnvelope<T>
        do {
            decoded = try decoder.decode(APIEnvelope<T>.self, from: data)
        } catch {
            throw APIError.decode
        }
        guard decoded.retcode == 0 else {
            throw APIError.api(decoded.retcode, decoded.message)
        }
        return decoded
    }

    private func required<T: Decodable>(_ value: T?, fallbackMessage: String) throws -> T {
        guard let value else { throw APIError.api(-1, fallbackMessage) }
        return value
    }

    // MARK: - Endpoints

    func list(query: [String: String]) async throws -> APIEnvelope<[MangaCard]> {
        try await envelope("manga/list", query: query)
    }

    func top(limit: Int = 12, filter: String? = nil, cursor: String? = nil) async throws -> APIEnvelope<[MangaCard]> {
        var query: [String: String] = ["limit": "\(limit)"]
        if let filter, !filter.isEmpty { query["filter"] = filter }
        if let cursor, !cursor.isEmpty { query["cursor"] = cursor }
        return try await envelope("manga/top", query: query)
    }

    func detail(id: String) async throws -> MangaDetail {
        let result: APIEnvelope<MangaDetail> = try await envelope("manga/detail/\(id)")
        return try required(result.data, fallbackMessage: "Seri tidak ditemukan")
    }

    func similar(id: String) async throws -> [MangaCard] {
        let result: APIEnvelope<SimilarMangas> = try await envelope("manga/\(id)/similar")
        return result.data?.mangas ?? []
    }

    func chapters(mangaID: String) async throws -> [ChapterSummary] {
        let result: APIEnvelope<[ChapterSummary]> = try await envelope(
            "chapter/\(mangaID)/list",
            query: ["limit": "2000", "sort_by": "chapter_number", "sort_order": "desc"]
        )
        return result.data ?? []
    }

    func chapterDetail(id: String) async throws -> ChapterDetail {
        let result: APIEnvelope<ChapterDetail> = try await envelope("chapter/detail/\(id)")
        return try required(result.data, fallbackMessage: "Chapter tidak ditemukan")
    }

    func taxonomy(type: String, limit: Int = 100) async throws -> [TaxonomyItem] {
        let result: APIEnvelope<[TaxonomyItem]> = try await envelope("taxonomy/list", query: ["type": type, "limit": "\(limit)"])
        return result.data ?? []
    }

    func recommendationList(slug: String) async throws -> RecommendationListDetail {
        let result: APIEnvelope<RecommendationListDetail> = try await envelope("manga/recommendation/lists/\(slug)")
        return try required(result.data, fallbackMessage: "Rekomendasi tidak tersedia")
    }
}
