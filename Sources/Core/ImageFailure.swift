import Foundation
import Kingfisher

enum ImageFailure: Equatable {
    case offline
    case timeout
    case notFound
    case server(Int)
    case invalid
    case unknown

    var message: String {
        switch self {
        case .offline:
            return "Tidak ada koneksi internet"
        case .timeout:
            return "Waktu habis — server lambat"
        case .notFound:
            return "Gambar tidak tersedia di server"
        case .server(let code):
            return "Server gambar bermasalah (\(code))"
        case .invalid:
            return "Alamat gambar tidak valid"
        case .unknown:
            return "Gambar gagal dimuat"
        }
    }

    static func classify(_ error: Error) -> ImageFailure {
        if let urlError = error as? URLError {
            return classifyURLError(urlError)
        }
        if let kfError = error as? KingfisherError {
            switch kfError {
            case .responseError(let reason):
                switch reason {
                case .invalidHTTPStatusCode(let response):
                    let code = response.statusCode
                    if code == 404 || code == 410 { return .notFound }
                    if code >= 500 { return .server(code) }
                    return .unknown
                case .URLSessionError(let underlying):
                    return classify(underlying)
                case .invalidURLResponse:
                    return .invalid
                default:
                    return .unknown
                }
            case .requestError(let reason):
                if case .invalidURL = reason { return .invalid }
                return .unknown
            case .processorError(let reason):
                _ = reason
                return .invalid
            default:
                return .unknown
            }
        }
        if let urlError = (error as NSError).userInfo[NSUnderlyingErrorKey] as? URLError {
            return classifyURLError(urlError)
        }
        return .unknown
    }

    /// True bila kegagalan hanya karena task dibatalkan (mis. sel daftar discroll keluar).
    static func isCancellation(_ error: Error) -> Bool {
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        if let kfError = error as? KingfisherError {
            if case .requestError(let reason) = kfError {
                if case .taskCancelled = reason { return true }
            }
            if case .responseError(let reason) = kfError {
                if case .URLSessionError(let underlying) = reason,
                   let urlError = underlying as? URLError, urlError.code == .cancelled {
                    return true
                }
            }
        }
        return false
    }

    private static func classifyURLError(_ error: URLError) -> ImageFailure {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return .offline
        case .timedOut:
            return .timeout
        case .badURL, .unsupportedURL:
            return .invalid
        default:
            return .unknown
        }
    }
}

enum ImageState: Equatable {
    case loading
    case success
    case failed(ImageFailure)
}
