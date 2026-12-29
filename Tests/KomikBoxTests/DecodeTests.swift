import XCTest
@testable import KomikBox

final class DecodeTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let bundle = Bundle(for: DecodeTests.self)
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            XCTFail("Fixture \(name).json tidak ditemukan di bundle test")
            throw APIError.network
        }
        return try Data(contentsOf: url)
    }

    func testMangaListDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<[MangaCard]>.self, from: try fixture("manga_list"))
        XCTAssertEqual(envelope.retcode, 0)
        let first = try XCTUnwrap(envelope.data?.first)
        XCTAssertEqual(first.mangaID, "c0f1d049-ff7f-474d-8c6a-3a55e4c44147")
        XCTAssertEqual(first.title, "Demonic Emperor")
        XCTAssertEqual(first.status, 1)
        XCTAssertTrue((first.taxonomy?["Genre"] ?? []).contains { $0.slug == "action" })
        XCTAssertNotNil(first.coverURL)
    }

    func testMangaDetailDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<MangaDetail>.self, from: try fixture("manga_detail"))
        let detail = try XCTUnwrap(envelope.data)
        XCTAssertEqual(detail.totalChapters, 956)
        XCTAssertTrue((detail.taxonomy?["Genre"] ?? []).compactMap(\.name).contains("Action"))
        XCTAssertEqual(detail.status, 1)
    }

    func testChapterListDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<[ChapterSummary]>.self, from: try fixture("chapter_list"))
        let first = try XCTUnwrap(envelope.data?.first)
        XCTAssertEqual(first.chapterNumber, 954)
        XCTAssertEqual(first.chapterID, "5e1e6213-431b-4e56-8db2-e590b5df0e06")
    }

    func testChapterListNullDataDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<[ChapterSummary]>.self, from: try fixture("chapter_list_null"))
        XCTAssertEqual(envelope.retcode, 0)
        XCTAssertNil(envelope.data)
    }

    func testChapterDetailDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<ChapterDetail>.self, from: try fixture("chapter_detail"))
        let chapter = try XCTUnwrap(envelope.data)
        let pages = ImageURL.pages(chapter: chapter, lowQuality: false)
        XCTAssertEqual(pages.count, 10)
        XCTAssertEqual(pages[0].width, 800)
        XCTAssertEqual(pages[0].height, 600)
        XCTAssertTrue(pages[0].url.absoluteString.contains("manga_c0f1d049"))
        XCTAssertTrue(pages[0].url.absoluteString.hasPrefix("https://cdn.shinigami.gg/chapter/"))
        XCTAssertNotNil(chapter.previousID)
    }

    func testRecommendationListDetailDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<RecommendationListDetail>.self, from: try fixture("reco_home"))
        let detail = try XCTUnwrap(envelope.data)
        XCTAssertEqual(detail.list?.slug, "home")
        XCTAssertGreaterThan(detail.mangas?.count ?? 0, 0)
    }

    func testFractionalChapterNumbersDecode() throws {
        let chapterJSON = """
        {"retcode":0,"data":[{"chapter_id":"c1","manga_id":"m1","chapter_number":781.5,"chapter_title":"","view_count":1,"release_date":"2026-01-01T00:00:00Z"}]}
        """
        let env = try JSONDecoder().decode(APIEnvelope<[ChapterSummary]>.self, from: Data(chapterJSON.utf8))
        XCTAssertEqual(env.data?.first?.chapterNumber ?? 0, 781.5, accuracy: 0.001)

        let listJSON = """
        {"retcode":0,"data":[{"manga_id":"m1","title":"T","latest_chapter_number":112.3,"status":1}]}
        """
        let listEnv = try JSONDecoder().decode(APIEnvelope<[MangaCard]>.self, from: Data(listJSON.utf8))
        XCTAssertEqual(listEnv.data?.first?.latestChapterNumber ?? 0, 112.3, accuracy: 0.001)
        XCTAssertEqual(Formatters.chapter(781.5), "781.5")
        XCTAssertEqual(Formatters.chapter(954), "954")
    }

    func testSimilarResponseDecodes() throws {
        let json = """
        {"retcode":0,"data":{"mangas":[{"manga_id":"m2","title":"Mirip","latest_chapter_number":10.5}]}}
        """
        let env = try JSONDecoder().decode(APIEnvelope<SimilarMangas>.self, from: Data(json.utf8))
        XCTAssertEqual(env.data?.mangas?.first?.mangaID, "m2")
        XCTAssertEqual(env.data?.mangas?.first?.latestChapterNumber ?? 0, 10.5, accuracy: 0.001)
    }

    func testTaxonomyDecodes() throws {
        let envelope = try JSONDecoder().decode(APIEnvelope<[TaxonomyItem]>.self, from: try fixture("taxonomy_genre"))
        XCTAssertEqual(envelope.data?.first?.slug, "action")
        XCTAssertFalse((envelope.data ?? []).isEmpty)
    }
}
