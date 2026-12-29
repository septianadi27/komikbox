import XCTest
@testable import KomikBox

@MainActor
final class ReaderLogicTests: XCTestCase {
    private func page(width: Int, height: Int, name: String = "p.jpg") -> PageImage {
        PageImage(url: URL(string: "https://cdn.test/\(name)")!, width: width, height: height)
    }

    func testClampPage() {
        XCTAssertEqual(ReaderLogic.clampPage(-5, pageCount: 10), 0)
        XCTAssertEqual(ReaderLogic.clampPage(50, pageCount: 10), 9)
        XCTAssertEqual(ReaderLogic.clampPage(3, pageCount: 10), 3)
        XCTAssertEqual(ReaderLogic.clampPage(3, pageCount: 0), 0)
    }

    func testImageFailureAndRetry() {
        let vm = ReaderViewModel()
        let first = URL(string: "https://cdn.test/a.jpg")!
        let second = URL(string: "https://cdn.test/b.jpg")!

        vm.pages = [page(width: 800, height: 1200, name: "a.jpg"), page(width: 800, height: 1200, name: "b.jpg")]
        vm.pageStates = [first: .loading, second: .loading]

        vm.imageSucceeded(first)
        vm.imageFailed(second, error: URLError(.notConnectedToInternet))

        XCTAssertEqual(vm.state(for: first), .success)
        XCTAssertEqual(vm.state(for: second), .failed(.offline))

        vm.retryFailedImages()

        XCTAssertEqual(vm.state(for: first), .success)
        XCTAssertEqual(vm.state(for: second), .loading)
        XCTAssertEqual(vm.attempts[second], 1)
        XCTAssertNil(vm.attempts[first])
    }
}
