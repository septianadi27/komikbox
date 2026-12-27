import XCTest
@testable import KomikBox

final class ImageURLTests: XCTestCase {
    func testPageURLJoin() {
        let url = ImageURL.pageURL(
            base: "https://cdn.shinigami.gg",
            path: "/chapter/manga_x/chapter_y/",
            file: "page-0001.jpg"
        )
        XCTAssertEqual(url?.absoluteString, "https://cdn.shinigami.gg/chapter/manga_x/chapter_y/page-0001.jpg")
    }

    func testPageURLEmptyInputs() {
        XCTAssertNil(ImageURL.pageURL(base: "", path: "/a/", file: "p.jpg"))
        XCTAssertNil(ImageURL.pageURL(base: "https://cdn.shinigami.gg", path: "/a/", file: ""))
    }

    private func decodeChapter(_ json: String) throws -> ChapterDetail {
        let envelope = try JSONDecoder().decode(APIEnvelope<ChapterDetail>.self, from: Data(json.utf8))
        return try XCTUnwrap(envelope.data)
    }

    func testPagesLowQualityUsesLowBase() throws {
        let chapter = try decodeChapter("""
        {"retcode":0,"data":{"chapter_id":"c1","manga_id":"m1","chapter_number":1,
         "base_url":"https://cdn.high","base_url_low":"https://cdn.low",
         "chapter":{"path":"/chapter/m/ch/","data":["a.jpg","b.jpg"],"dims":[[800,1000]]}}}
        """)
        let normal = ImageURL.pages(chapter: chapter, lowQuality: false)
        let low = ImageURL.pages(chapter: chapter, lowQuality: true)
        XCTAssertEqual(normal.count, 2)
        XCTAssertTrue(normal[0].url.absoluteString.hasPrefix("https://cdn.high/"))
        XCTAssertTrue(low[0].url.absoluteString.hasPrefix("https://cdn.low/"))
        // dims kurang satu: halaman kedua fallback 0
        XCTAssertEqual(low[0].width, 800)
        XCTAssertEqual(low[1].width, 0)
        XCTAssertEqual(low[1].height, 0)
    }

    func testPagesEmptyData() throws {
        let chapter = try decodeChapter("""
        {"retcode":0,"data":{"chapter_id":"c1","manga_id":"m1","chapter_number":1,
         "base_url":"https://cdn.high","chapter":{"path":"/chapter/m/ch/","data":null}}}
        """)
        XCTAssertTrue(ImageURL.pages(chapter: chapter, lowQuality: false).isEmpty)
    }
}
