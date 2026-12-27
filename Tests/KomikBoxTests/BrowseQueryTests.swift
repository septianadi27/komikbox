import XCTest
@testable import KomikBox

final class BrowseQueryTests: XCTestCase {
    func testParamsIncludeAllFilters() {
        var query = BrowseQuery()
        query.q = "emperor"
        query.format = "manhwa"
        query.status = "ongoing"
        query.type = "project"
        query.genres = ["action", "romance"]
        query.themes = ["harem"]
        query.subformats = ["long-strip"]
        query.minChapters = 50
        query.author = "Ye Xiao"
        query.artist = "Wuer"
        query.sort = "popularity"
        query.order = "asc"

        let params = query.params(offset: 24, limit: 24)

        XCTAssertEqual(params["q"], "emperor")
        XCTAssertEqual(params["format"], "manhwa")
        XCTAssertEqual(params["status"], "ongoing")
        XCTAssertEqual(params["type"], "project")
        XCTAssertEqual(params["genre"], "action,romance")
        XCTAssertEqual(params["theme"], "harem")
        XCTAssertEqual(params["subformat"], "long-strip")
        XCTAssertEqual(params["min"], "50")
        XCTAssertEqual(params["author"], "Ye Xiao")
        XCTAssertEqual(params["artist"], "Wuer")
        XCTAssertEqual(params["sort"], "popularity")
        XCTAssertEqual(params["sort_order"], "asc")
        XCTAssertEqual(params["limit"], "24")
        XCTAssertEqual(params["offset"], "24")
    }

    func testDefaultsOmitOptionalParams() {
        let params = BrowseQuery().params(offset: 0, limit: 24)
        XCTAssertNil(params["q"])
        XCTAssertNil(params["status"])
        XCTAssertNil(params["format"])
        XCTAssertNil(params["min"])
        XCTAssertNil(params["genre"])
        XCTAssertNil(params["author"])
        XCTAssertNil(params["type"])
        XCTAssertEqual(params["sort"], "latest")
        XCTAssertEqual(params["sort_order"], "desc")
    }

    func testInvalidTypeIsDropped() {
        var query = BrowseQuery()
        query.type = "manhwa"
        XCTAssertNil(query.params(offset: 0, limit: 24)["type"])
    }
}
