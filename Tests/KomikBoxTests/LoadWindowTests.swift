import XCTest
@testable import KomikBox

@MainActor
final class LoadWindowTests: XCTestCase {
    func testInitialWindowAllowsFirstItemsOnly() {
        let window = LoadWindow()
        XCTAssertTrue(window.shouldLoad(0))
        XCTAssertTrue(window.shouldLoad(2))
        XCTAssertFalse(window.shouldLoad(10))
    }

    func testQuantizedWindowCoversVisibleRangeWithBuffer() {
        let window = LoadWindow()
        for index in 0..<12 { window.appear(index) }
        // Visible 0...11 → blok kuantisasi 0...11, buffer 2 → 0...13
        XCTAssertTrue(window.shouldLoad(0))
        XCTAssertTrue(window.shouldLoad(12))
        XCTAssertTrue(window.shouldLoad(13))
        XCTAssertFalse(window.shouldLoad(14))

        window.disappear(0)
        XCTAssertTrue(window.shouldLoad(5))
    }
}
