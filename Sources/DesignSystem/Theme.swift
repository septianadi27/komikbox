import SwiftUI

enum AppColor {
    static let background = Color(.systemBackground)
    static let surface = Color(.secondarySystemBackground)
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let accent = Color.accentColor
    static let success = Color.green
    static let warning = Color.orange
    static let danger = Color.red
}

enum Spacing {
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
}

enum Layout {
    /// Grid kartu cover adaptif (min 104 pt): 2 kolom di iPhone, 3–4 di iPad.
    static var coverGridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 104), spacing: Spacing.m, alignment: .top)]
    }

    /// 2 kolom untuk iPhone, 4 kolom untuk layar lebar (iPad/landscape).
    static func gridColumns(for width: CGFloat, spacing: CGFloat = 16) -> [GridItem] {
        let count = width >= 700 ? 4 : 2
        return Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: count)
    }

    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 12
    static let radiusL: CGFloat = 16
    static let coverCornerRadius: CGFloat = 16
    static let coverAspect: CGFloat = 2.0 / 3.0
}

extension View {
    func coverStyle() -> some View {
        self.aspectRatio(Layout.coverAspect, contentMode: .fill)
            .clipShape(RoundedRectangle(cornerRadius: Layout.coverCornerRadius, style: .continuous))
    }
}
