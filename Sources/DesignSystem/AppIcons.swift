import SwiftUI

/// Semua ikon Phosphor yang dipakai aplikasi (disalin ke katalog aset lokal,
/// sehingga IPA tidak membawa 9.108 ikon paket PhosphorSwift).
enum Ph: String {
    case arrowsClockwise = "arrows-clockwise"
    case arrowsDownUp = "arrows-down-up"
    case arrowsOutLineHorizontal = "arrows-out-line-horizontal"
    case bell
    case bellSlash = "bell-slash"
    case books
    case circleNotch = "circle-notch"
    case book
    case bookmarkSimple = "bookmark-simple"
    case bookOpen = "book-open"
    case bookOpenText = "book-open-text"
    case broom
    case calendarDots = "calendar-dots"
    case caretDown = "caret-down"
    case caretLeft = "caret-left"
    case caretRight = "caret-right"
    case caretUp = "caret-up"
    case check
    case checkCircle = "check-circle"
    case checkSquare = "check-square"
    case checks
    case clockCounterClockwise = "clock-counter-clockwise"
    case cloudSlash = "cloud-slash"
    case downloadSimple = "download-simple"
    case eye
    case funnelSimple = "funnel-simple"
    case gauge
    case gearSix = "gear-six"
    case hardDrive = "hard-drive"
    case hourglassMedium = "hourglass-medium"
    case globeHemisphereWest = "globe-hemisphere-west"
    case image
    case images
    case infinity
    case lightning
    case listDashes = "list-dashes"
    case lockSimple = "lock-simple"
    case magnifyingGlass = "magnifying-glass"
    case magnifyingGlassPlus = "magnifying-glass-plus"
    case paintBrush = "paint-brush"
    case pauseCircle = "pause-circle"
    case penNib = "pen-nib"
    case playCircle = "play-circle"
    case prohibit
    case sealCheck = "seal-check"
    case tag
    case scroll
    case slidersHorizontal = "sliders-horizontal"
    case sparkle
    case square
    case star
    case sun
    case trash
    case trendUp = "trend-up"
    case trophy
    case uploadSimple = "upload-simple"
    case warning
    case wifiSlash = "wifi-slash"
    case x
    case xCircle = "x-circle"

    enum IconWeight: String {
        case regular, light, bold, fill, duotone
    }

    func weight(_ weight: IconWeight) -> Image {
        let name = "ph-\(rawValue)-\(weight.rawValue)"
        if UIImage(named: name) != nil {
            return Image(name)
        }
        return Image("ph-\(rawValue)-regular")
    }
}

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
