import XCTest
@testable import KomikBox

final class ImageFailureTests: XCTestCase {
    func testURLErrorMapping() {
        XCTAssertEqual(ImageFailure.classify(URLError(.notConnectedToInternet)), .offline)
        XCTAssertEqual(ImageFailure.classify(URLError(.networkConnectionLost)), .offline)
        XCTAssertEqual(ImageFailure.classify(URLError(.timedOut)), .timeout)
        XCTAssertEqual(ImageFailure.classify(URLError(.badURL)), .invalid)
        XCTAssertEqual(ImageFailure.classify(URLError(.cannotFindHost)), .unknown)
    }

    func testMessages() {
        XCTAssertEqual(ImageFailure.offline.message, "Tidak ada koneksi internet")
        XCTAssertEqual(ImageFailure.timeout.message, "Waktu habis — server lambat")
        XCTAssertEqual(ImageFailure.notFound.message, "Gambar tidak tersedia di server")
        XCTAssertEqual(ImageFailure.server(503).message, "Server gambar bermasalah (503)")
        XCTAssertEqual(ImageFailure.invalid.message, "Alamat gambar tidak valid")
        XCTAssertEqual(ImageFailure.unknown.message, "Gambar gagal dimuat")
    }

    func testUnknownErrorFallsBack() {
        let error = NSError(domain: "test", code: 1)
        XCTAssertEqual(ImageFailure.classify(error), .unknown)
    }
}
