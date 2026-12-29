import Foundation

enum Formatters {
    /// Format nomor chapter: "954" atau "781.5" untuk chapter pecahan.
    static func chapter(_ value: Double) -> String {
        if value == value.rounded() { return "\(Int(value))" }
        return String(format: "%.1f", value)
    }

    static func chapterInt(_ value: Double?) -> Int? {
        guard let value else { return nil }
        return Int(value.rounded())
    }

    static func compact(_ value: Int) -> String {
        let v = Double(value)
        if v >= 1_000_000_000 { return String(format: "%.1fB", v / 1_000_000_000) }
        if v >= 1_000_000 { return String(format: "%.1fM", v / 1_000_000) }
        if v >= 1_000 { return String(format: "%.1fK", v / 1_000) }
        return "\(value)"
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let isoPlain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func date(from string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        return isoFractional.date(from: string) ?? isoPlain.date(from: string)
    }

    static func relative(_ string: String?) -> String {
        guard let parsed = date(from: string) else { return "" }
        return relative(parsed)
    }

    static func relative(_ parsed: Date) -> String {
        let interval = Date().timeIntervalSince(parsed)
        if interval < 60 { return "baru saja" }
        if interval < 3600 { return "\(Int(interval / 60)) mnt lalu" }
        if interval < 86400 { return "\(Int(interval / 3600)) jam lalu" }
        if interval < 2_592_000 { return "\(Int(interval / 86400)) hari lalu" }
        return shortDate.string(from: parsed)
    }

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    static func bytes(_ value: Int64) -> String {
        byteFormatter.string(fromByteCount: value)
    }
}
