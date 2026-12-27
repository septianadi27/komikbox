import SwiftUI

enum Spacing {
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
}

enum Layout {
    /// 2 kolom untuk iPhone, 4 kolom untuk layar lebar (iPad/landscape).
    static func gridColumns(for width: CGFloat, spacing: CGFloat = 16) -> [GridItem] {
        let count = width >= 700 ? 4 : 2
        return Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: count)
    }

    static let coverCornerRadius: CGFloat = 14
    static let coverAspect: CGFloat = 2.0 / 3.0
}

extension View {
    func coverStyle() -> some View {
        self.aspectRatio(Layout.coverAspect, contentMode: .fill)
            .clipShape(RoundedRectangle(cornerRadius: Layout.coverCornerRadius, style: .continuous))
    }
}
