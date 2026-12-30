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
        // Visible 0...11, dikuantisasi ke 0...15, buffer 2 → 0...17
        XCTAssertTrue(window.shouldLoad(0))
        XCTAssertTrue(window.shouldLoad(12))
        XCTAssertTrue(window.shouldLoad(17))
        XCTAssertFalse(window.shouldLoad(18))

        window.disappear(0)
        XCTAssertTrue(window.shouldLoad(5))
    }
}
