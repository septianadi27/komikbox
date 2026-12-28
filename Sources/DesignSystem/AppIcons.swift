import SwiftUI
import PhosphorSwift

/// Satu pintu ikon: nama ikon hanya ditulis di sini.
enum AppIcon {
    static let download = Ph.downloadSimple
    static let trash = Ph.trash
    static let lock = Ph.lockSimple
    static let check = Ph.check
}

struct PIcon: View {
    let icon: Ph
    var weight: Ph.IconWeight = .regular
    var color: Color = AppColor.textPrimary
    var size: CGFloat = 20

    var body: some View {
        icon.weight(weight)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}

/// Label dengan ikon Phosphor (pengganti `Label(_:systemImage:)`).
struct IconLabel: View {
    let title: String
    let icon: Ph
    var weight: Ph.IconWeight = .regular
    var size: CGFloat = 16

    var body: some View {
        Label {
            Text(title)
        } icon: {
            PIcon(icon: icon, weight: weight, size: size)
        }
    }
}
