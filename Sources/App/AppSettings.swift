import Foundation
import SwiftUI

enum ThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Sistem"
        case .light: return "Terang"
        case .dark: return "Gelap"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum DownloadQuality: String, CaseIterable, Identifiable {
    case normal, low

    var id: String { rawValue }

    var label: String {
        switch self {
        case .normal: return "Normal"
        case .low: return "Hemat kuota"
        }
    }
}

enum ReadingStatus: String, CaseIterable, Identifiable, Codable {
    case reading
    case readLater = "read_later"
    case completed
    case drop

    var id: String { rawValue }

    var label: String {
        switch self {
        case .reading: return "Sedang dibaca"
        case .readLater: return "Baca nanti"
        case .completed: return "Selesai"
        case .drop: return "Berhenti"
        }
    }
}

enum ReaderMode: String, CaseIterable, Identifiable {
    case scroll, paged, spread

    var id: String { rawValue }

    var label: String {
        switch self {
        case .scroll: return "Gulir"
        case .paged: return "Per halaman"
        case .spread: return "Dua halaman"
        }
    }
}

enum ReaderModePreference: String, CaseIterable, Identifiable {
    case auto, scroll, paged, spread

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "Otomatis"
        case .scroll: return "Gulir"
        case .paged: return "Per halaman"
        case .spread: return "Dua halaman"
        }
    }

    var mode: ReaderMode? {
        switch self {
        case .auto: return nil
        case .scroll: return .scroll
        case .paged: return .paged
        case .spread: return .spread
        }
    }
}

enum PageWidth: String, CaseIterable, Identifiable {
    case fit, fill

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fit: return "Pas layar"
        case .fill: return "Lebar"
        }
    }
}

enum ReadingBackground: String, CaseIterable, Identifiable {
    case system, black, white, sepia

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Ikut tema"
        case .black: return "Hitam"
        case .white: return "Putih"
        case .sepia: return "Sepia"
        }
    }
}

enum ReadingDirection: String, CaseIterable, Identifiable {
    case ltr, rtl

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ltr: return "Kiri ke kanan"
        case .rtl: return "Kanan ke kiri"
        }
    }
}

enum ScrollSpeed: String, CaseIterable, Identifiable {
    case slow, normal, fast, ultra

    var id: String { rawValue }

    var label: String {
        switch self {
        case .slow: return "Lambat"
        case .normal: return "Normal"
        case .fast: return "Cepat"
        case .ultra: return "Kilat"
        }
    }

    /// Poin per detik untuk auto-scroll mode gulir.
    var pointsPerSecond: CGFloat {
        switch self {
        case .slow: return 20
        case .normal: return 40
        case .fast: return 80
        case .ultra: return 160
        }
    }
}

@Observable
final class AppSettings {
    static let defaultBaseURL = APIClient.defaultBaseURL

    private enum Keys {
        static let baseURL = "settings.baseURL"
        static let theme = "settings.theme"
        static let downloadQuality = "settings.downloadQuality"
        static let readerMode = "settings.readerMode"
        static let pageWidth = "settings.pageWidth"
        static let scrollSpeed = "settings.scrollSpeed"
        static let autoNext = "settings.autoNext"
        static let autoNextDelay = "settings.autoNextDelay"
        static let hasOnboarded = "settings.hasOnboarded"
        static let readingBackground = "settings.readingBackground"
        static let readingDirection = "settings.readingDirection"
        static let pinchZoom = "settings.pinchZoom"
        static let autoScrollSpeed = "settings.autoScrollSpeed"
        static let qualityResetV2 = "settings.qualityResetV2"
    }

    private let defaults = UserDefaults.standard

    var baseURLString: String { didSet { defaults.set(baseURLString, forKey: Keys.baseURL) } }
    var themeMode: ThemeMode { didSet { defaults.set(themeMode.rawValue, forKey: Keys.theme) } }
    var downloadQuality: DownloadQuality { didSet { defaults.set(downloadQuality.rawValue, forKey: Keys.downloadQuality) } }
    var readerMode: ReaderModePreference { didSet { defaults.set(readerMode.rawValue, forKey: Keys.readerMode) } }
    var pageWidth: PageWidth { didSet { defaults.set(pageWidth.rawValue, forKey: Keys.pageWidth) } }
    var scrollSpeed: ScrollSpeed { didSet { defaults.set(scrollSpeed.rawValue, forKey: Keys.scrollSpeed) } }
    var autoNext: Bool { didSet { defaults.set(autoNext, forKey: Keys.autoNext) } }
    var autoNextDelay: Int { didSet { defaults.set(autoNextDelay, forKey: Keys.autoNextDelay) } }
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.hasOnboarded) } }
    var readingBackground: ReadingBackground { didSet { defaults.set(readingBackground.rawValue, forKey: Keys.readingBackground) } }
    var readingDirection: ReadingDirection { didSet { defaults.set(readingDirection.rawValue, forKey: Keys.readingDirection) } }
    var pinchZoom: Bool { didSet { defaults.set(pinchZoom, forKey: Keys.pinchZoom) } }
    var autoScrollSpeed: Double { didSet { defaults.set(autoScrollSpeed, forKey: Keys.autoScrollSpeed) } }

    init() {
        let d = UserDefaults.standard
        let storedBase = d.string(forKey: Keys.baseURL) ?? AppSettings.defaultBaseURL
        baseURLString = storedBase.isEmpty ? AppSettings.defaultBaseURL : storedBase
        themeMode = ThemeMode(rawValue: d.string(forKey: Keys.theme) ?? "") ?? .system
        let storedQuality = DownloadQuality(rawValue: d.string(forKey: Keys.downloadQuality) ?? "") ?? .normal
        let qualityResetDone = d.bool(forKey: Keys.qualityResetV2)
        downloadQuality = qualityResetDone ? storedQuality : .normal
        if !qualityResetDone {
            d.set(DownloadQuality.normal.rawValue, forKey: Keys.downloadQuality)
            d.set(true, forKey: Keys.qualityResetV2)
        }
        readerMode = ReaderModePreference(rawValue: d.string(forKey: Keys.readerMode) ?? "") ?? .auto
        pageWidth = PageWidth(rawValue: d.string(forKey: Keys.pageWidth) ?? "") ?? .fit
        scrollSpeed = ScrollSpeed(rawValue: d.string(forKey: Keys.scrollSpeed) ?? "") ?? .normal
        autoNext = d.object(forKey: Keys.autoNext) as? Bool ?? true
        autoNextDelay = d.object(forKey: Keys.autoNextDelay) as? Int ?? 3
        hasOnboarded = d.bool(forKey: Keys.hasOnboarded)
        readingBackground = ReadingBackground(rawValue: d.string(forKey: Keys.readingBackground) ?? "") ?? .system
        readingDirection = ReadingDirection(rawValue: d.string(forKey: Keys.readingDirection) ?? "") ?? .ltr
        pinchZoom = d.object(forKey: Keys.pinchZoom) as? Bool ?? true
        autoScrollSpeed = d.object(forKey: Keys.autoScrollSpeed) as? Double ?? 55
    }

    var apiBaseURL: URL {
        URL(string: baseURLString) ?? URL(string: AppSettings.defaultBaseURL)!
    }

    var lowQualityImages: Bool { downloadQuality == .low }
}
