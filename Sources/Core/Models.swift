import Foundation

// MARK: - Envelope

struct APIEnvelope<T: Decodable>: Decodable {
    let retcode: Int
    let message: String?
    let meta: Meta?
    let data: T?
}

struct Meta: Decodable {
    let hasNext: Bool?
    let limit: Int?
    let offset: Int?
    let nextCursor: String?

    enum CodingKeys: String, CodingKey {
        case hasNext = "has_next"
        case limit
        case offset
        case nextCursor = "next_cursor"
    }
}

// MARK: - Taxonomy

struct TaxonomyRef: Codable, Hashable {
    let taxonomyID: Int?
    let slug: String?
    let name: String?

    enum CodingKeys: String, CodingKey {
        case taxonomyID = "taxonomy_id"
        case slug
        case name
    }
}

struct TaxonomyItem: Codable, Hashable, Identifiable {
    var id: String { slug ?? "\(taxonomyID ?? 0)-\(name ?? "")" }
    let taxonomyID: Int?
    let slug: String?
    let name: String?
    let type: String?

    enum CodingKeys: String, CodingKey {
        case taxonomyID = "taxonomy_id"
        case slug
        case name
        case type
    }
}

// MARK: - Manga

struct MangaCard: Codable, Hashable, Identifiable {
    var id: String { mangaID }

    let mangaID: String
    let title: String
    let alternativeTitle: String?
    let badgeText: String?
    let description: String?
    let status: Int?
    let releaseYear: String?
    let coverImageURL: String?
    let coverPortraitURL: String?
    let latestChapterID: String?
    let latestChapterNumber: Double?
    let latestChapterTime: String?
    let viewCount: Int?
    let bookmarkCount: Int?
    let rank: Int?
    let userRate: Double?
    let taxonomy: [String: [TaxonomyRef]]?

    var coverURL: URL? {
        // cover_portrait_url bisa berupa string kosong "" (bukan null);
        // jangan biarkan itu menutupi cover_image_url yang valid.
        for raw in [coverPortraitURL, coverImageURL] {
            if let raw {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty, let url = URL(string: trimmed) {
                    return url
                }
            }
        }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case mangaID = "manga_id"
        case title
        case alternativeTitle = "alternative_title"
        case badgeText = "badge_text"
        case description
        case status
        case releaseYear = "release_year"
        case coverImageURL = "cover_image_url"
        case coverPortraitURL = "cover_portrait_url"
        case latestChapterID = "latest_chapter_id"
        case latestChapterNumber = "latest_chapter_number"
        case latestChapterTime = "latest_chapter_time"
        case viewCount = "view_count"
        case bookmarkCount = "bookmark_count"
        case rank
        case userRate = "user_rate"
        case taxonomy
    }
}

struct MangaDetail: Codable, Hashable {
    let id: Int?
    let mangaID: String
    let title: String
    let description: String?
    let alternativeTitle: String?
    let releaseYear: String?
    let status: Int?
    let coverImageURL: String?
    let coverPortraitURL: String?
    let viewCount: Int?
    let userRate: Double?
    let weightedScore: Double?
    let latestChapterID: String?
    let latestChapterNumber: Double?
    let latestChapterTime: String?
    let countryID: String?
    let bookmarkCount: Int?
    let totalChapters: Int?
    let ratingCount: Int?
    let rank: Int?
    let taxonomy: [String: [TaxonomyRef]]?

    var coverURL: URL? {
        // cover_portrait_url bisa berupa string kosong "" (bukan null);
        // jangan biarkan itu menutupi cover_image_url yang valid.
        for raw in [coverPortraitURL, coverImageURL] {
            if let raw {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty, let url = URL(string: trimmed) {
                    return url
                }
            }
        }
        return nil
    }

    var genreNames: [String] {
        (taxonomy?["Genre"] ?? []).compactMap { $0.name }
    }

    enum CodingKeys: String, CodingKey {
        case id
        case mangaID = "manga_id"
        case title
        case description
        case alternativeTitle = "alternative_title"
        case releaseYear = "release_year"
        case status
        case coverImageURL = "cover_image_url"
        case coverPortraitURL = "cover_portrait_url"
        case viewCount = "view_count"
        case userRate = "user_rate"
        case weightedScore = "weighted_score"
        case latestChapterID = "latest_chapter_id"
        case latestChapterNumber = "latest_chapter_number"
        case latestChapterTime = "latest_chapter_time"
        case countryID = "country_id"
        case bookmarkCount = "bookmark_count"
        case totalChapters = "total_chapters"
        case ratingCount = "rating_count"
        case rank
        case taxonomy
    }
}

// MARK: - Chapters

struct ChapterSummary: Codable, Hashable, Identifiable {
    var id: String { chapterID }

    let chapterID: String
    let mangaID: String
    let chapterTitle: String?
    let chapterNumber: Double
    let thumbnailImageURL: String?
    let viewCount: Int?
    let releaseDate: String?

    enum CodingKeys: String, CodingKey {
        case chapterID = "chapter_id"
        case mangaID = "manga_id"
        case chapterTitle = "chapter_title"
        case chapterNumber = "chapter_number"
        case thumbnailImageURL = "thumbnail_image_url"
        case viewCount = "view_count"
        case releaseDate = "release_date"
    }
}

struct ChapterContent: Codable, Hashable {
    let path: String?
    let data: [String]?
    let dims: [[Int]]?
}

struct ChapterDetail: Codable, Hashable {
    let chapterID: String
    let mangaID: String
    let chapterNumber: Double
    let chapterTitle: String?
    let baseURL: String?
    let baseURLLow: String?
    let chapter: ChapterContent?
    let thumbnailImageURL: String?
    let viewCount: Int?
    let prevChapterID: String?
    let prevChapterNumber: Double?
    let nextChapterID: String?
    let nextChapterNumber: Double?
    let releaseDate: String?

    var previousID: String? {
        guard let value = prevChapterID, !value.isEmpty else { return nil }
        return value
    }

    var nextID: String? {
        guard let value = nextChapterID, !value.isEmpty else { return nil }
        return value
    }

    enum CodingKeys: String, CodingKey {
        case chapterID = "chapter_id"
        case mangaID = "manga_id"
        case chapterNumber = "chapter_number"
        case chapterTitle = "chapter_title"
        case baseURL = "base_url"
        case baseURLLow = "base_url_low"
        case chapter
        case thumbnailImageURL = "thumbnail_image_url"
        case viewCount = "view_count"
        case prevChapterID = "prev_chapter_id"
        case prevChapterNumber = "prev_chapter_number"
        case nextChapterID = "next_chapter_id"
        case nextChapterNumber = "next_chapter_number"
        case releaseDate = "release_date"
    }
}

// MARK: - Recommendations

struct RecommendationList: Codable, Hashable, Identifiable {
    var id: String { slug }
    let slug: String
    let name: String?
    let description: String?
    let itemCount: Int?

    enum CodingKeys: String, CodingKey {
        case slug
        case name
        case description
        case itemCount = "item_count"
    }
}

struct RecommendationListDetail: Codable, Hashable {
    let list: RecommendationList?
    let mangas: [MangaCard]?
}

struct SimilarMangas: Codable, Hashable {
    let mangas: [MangaCard]?
}

extension MangaCard {
    var formatText: String? {
        if let name = taxonomy?["Format"]?.first?.name, !name.isEmpty { return name }
        if let genres = taxonomy?["Genre"], !genres.isEmpty { return nil }
        return nil
    }

    var statusText: String? {
        switch status {
        case 1: return "Ongoing"
        case 2: return "Tamat"
        case 3: return "Hiatus"
        default: return nil
        }
    }

    var typeLabel: String? {
        formatText ?? statusText
    }
}
