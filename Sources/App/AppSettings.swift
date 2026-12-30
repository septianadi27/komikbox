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

enum AwakeTimeout: Int, CaseIterable, Identifiable {
    case m30 = 30
    case m60 = 60
    case m120 = 120
    case m240 = 240

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .m30: return "30 menit"
        case .m60: return "1 jam"
        case .m120: return "2 jam"
        case .m240: return "4 jam"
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

@Observable
final class AppSettings {
    static let defaultBaseURL = APIClient.defaultBaseURL

    private enum Keys {
        static let baseURL = "settings.baseURL"
        static let theme = "settings.theme"
        static let downloadQuality = "settings.downloadQuality"
        static let autoNext = "settings.autoNext"
        static let autoNextDelay = "settings.autoNextDelay"
        static let hasOnboarded = "settings.hasOnboarded"
        static let readingBackground = "settings.readingBackground"
        static let autoScrollSpeed = "settings.autoScrollSpeed"
        static let alwaysAwake = "settings.alwaysAwake"
        static let alwaysAwakeMinutes = "settings.alwaysAwakeMinutes"
        static let tapToScroll = "settings.tapToScroll"
        static let qualityResetV2 = "settings.qualityResetV2"
    }

    private let defaults = UserDefaults.standard

    var baseURLString: String { didSet { defaults.set(baseURLString, forKey: Keys.baseURL) } }
    var themeMode: ThemeMode { didSet { defaults.set(themeMode.rawValue, forKey: Keys.theme) } }
    var downloadQuality: DownloadQuality { didSet { defaults.set(downloadQuality.rawValue, forKey: Keys.downloadQuality) } }
    var autoNext: Bool { didSet { defaults.set(autoNext, forKey: Keys.autoNext) } }
    var autoNextDelay: Int { didSet { defaults.set(autoNextDelay, forKey: Keys.autoNextDelay) } }
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.hasOnboarded) } }
    var readingBackground: ReadingBackground { didSet { defaults.set(readingBackground.rawValue, forKey: Keys.readingBackground) } }
    var autoScrollSpeed: Double { didSet { defaults.set(autoScrollSpeed, forKey: Keys.autoScrollSpeed) } }
    var alwaysAwake: Bool { didSet { defaults.set(alwaysAwake, forKey: Keys.alwaysAwake) } }
    var alwaysAwakeMinutes: Int { didSet { defaults.set(alwaysAwakeMinutes, forKey: Keys.alwaysAwakeMinutes) } }
    var tapToScroll: Bool { didSet { defaults.set(tapToScroll, forKey: Keys.tapToScroll) } }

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
        autoNext = d.object(forKey: Keys.autoNext) as? Bool ?? true
        autoNextDelay = d.object(forKey: Keys.autoNextDelay) as? Int ?? 3
        hasOnboarded = d.bool(forKey: Keys.hasOnboarded)
        readingBackground = ReadingBackground(rawValue: d.string(forKey: Keys.readingBackground) ?? "") ?? .system
        autoScrollSpeed = d.object(forKey: Keys.autoScrollSpeed) as? Double ?? 90
        alwaysAwake = d.object(forKey: Keys.alwaysAwake) as? Bool ?? true
        let storedAwake = d.object(forKey: Keys.alwaysAwakeMinutes) as? Int ?? 60
        alwaysAwakeMinutes = AwakeTimeout(rawValue: storedAwake)?.rawValue ?? 60
        tapToScroll = d.object(forKey: Keys.tapToScroll) as? Bool ?? false
    }

    var apiBaseURL: URL {
        URL(string: baseURLString) ?? URL(string: AppSettings.defaultBaseURL)!
    }

    var lowQualityImages: Bool { downloadQuality == .low }
}
