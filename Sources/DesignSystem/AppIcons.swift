import SwiftUI

/// Semua ikon Phosphor yang dipakai aplikasi (disalin ke katalog aset lokal,
/// sehingga IPA tidak membawa 9.108 ikon paket PhosphorSwift).
enum Ph: String {
    case house = "house"
    case dotsThreeVertical = "dots-three-vertical"
    case caretDoubleDown = "caret-double-down"
    case arrowUp = "arrow-up"
    case arrowLeft = "arrow-left"
    case arrowsClockwise = "arrows-clockwise"
    case arrowsDownUp = "arrows-down-up"
    case bell
    case bellSlash = "bell-slash"
    case books
    case circleNotch = "circle-notch"
    case bookmarkSimple = "bookmark-simple"
    case bookOpen = "book-open"
    case broom
    case calendarDots = "calendar-dots"
    case caretDown = "caret-down"
    case caretLeft = "caret-left"
    case caretRight = "caret-right"
    case caretUp = "caret-up"
    case check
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
    case magnifyingGlass = "magnifying-glass"
    case paintBrush = "paint-brush"
    case pauseCircle = "pause-circle"
    case penNib = "pen-nib"
    case playCircle = "play-circle"
    case prohibit
    case sealCheck = "seal-check"
    case tag
    case slidersHorizontal = "sliders-horizontal"
    case sparkle
    case square
    case star
    case sun
    case trash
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
        Image("ph-\(rawValue)-\(weight.rawValue)")
    }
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
