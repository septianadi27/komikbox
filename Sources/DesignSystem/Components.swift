import SwiftUI
import Observation
import Kingfisher

/// Jendela muat: item hanya memuat gambar bila berada dalam buffer tertentu
/// dari item yang terlihat di layar.
@Observable
@MainActor
final class LoadWindow {
    @ObservationIgnored private var visible: Set<Int> = []
    private(set) var window: ClosedRange<Int>?
    @ObservationIgnored private let step = 4

    func appear(_ index: Int) {
        visible.insert(index)
        updateWindow()
    }

    func disappear(_ index: Int) {
        visible.remove(index)
        updateWindow()
    }

    // Kuantisasi ke blok 4 item supaya daftar tidak dihitung ulang tiap satu baris.
    private func updateWindow() {
        guard let low = visible.min(), let high = visible.max() else {
            window = nil
            return
        }
        let qLow = (low / step) * step
        let qHigh = ((high / step) + 1) * step - 1
        let newWindow = qLow...qHigh
        if newWindow != window {
            window = newWindow
        }
    }

    func shouldLoad(_ index: Int, buffer: Int = 2) -> Bool {
        guard let window else { return index < 3 }
        return index >= window.lowerBound - buffer && index <= window.upperBound + buffer
    }
}

// MARK: - RemoteImage

struct RemoteImage: View {
    let url: URL?
    var shouldLoad: Bool = true
    var maxPixel: CGFloat = 2000
    /// Porsi crop diambil dari sisi atas (0.66 = atas 2/3, bawah 1/3).
    var topCropFraction: CGFloat = 0.66

    @State private var monitor = NetworkMonitor.shared
    @State private var failure: ImageFailure?
    @State private var attempt = 0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AppColor.surface
                content(size: geo.size)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .onChange(of: monitor.reconnectCount) { _, _ in
            retry()
        }
    }

    @ViewBuilder
    private func content(size: CGSize) -> some View {
        if let url {
            if !shouldLoad {
                VStack(spacing: 4) {
                    PIcon(icon: Ph.image, weight: .light, color: AppColor.textSecondary, size: 18)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let failure {
                failureContent(failure)
            } else {
                BiasFillImage(
                    url: url,
                    topCropFraction: topCropFraction,
                    maxPixel: maxPixel,
                    onSuccess: { failure = nil },
                    onFailure: { error in
                        if !ImageFailure.isCancellation(error) {
                            failure = ImageFailure.classify(error)
                        }
                    }
                )
                .id("\(url.absoluteString)-\(attempt)")
                .frame(width: size.width, height: size.height)
                .clipped()
            }
        } else {
            VStack(spacing: 4) {
                PIcon(icon: Ph.image, weight: .light, color: AppColor.textSecondary, size: 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func failureContent(_ failure: ImageFailure) -> some View {
        VStack(spacing: 4) {
            PIcon(icon: Ph.image, weight: .light, color: AppColor.textSecondary, size: 18)
            Text(failure.message)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 4)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            retry()
        }
    }

    private func retry() {
        guard failure != nil else { return }
        if let url {
            ImageCache.default.removeImage(forKey: url.absoluteString)
        }
        failure = nil
        attempt += 1
    }
}

// MARK: - CoverCard

struct CoverCard: View {
    let title: String
    let coverURL: URL?
    var subtitle: String? = nil
    var rating: Double? = nil
    var topLeftText: String? = nil
    var topLeftIcon: Ph? = nil
    var topLeftTint: Color = AppColor.accent
    var secondaryText: String? = nil
    var secondaryIcon: Ph? = nil
    var secondaryTint: Color = AppColor.textSecondary
    var shouldLoad: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear
                .aspectRatio(Layout.coverAspect, contentMode: .fit)
                .overlay {
                    RemoteImage(url: coverURL, shouldLoad: shouldLoad, maxPixel: 480)
                }
                .clipShape(RoundedRectangle(cornerRadius: Layout.coverCornerRadius, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if let rating, rating > 0 {
                        CoverRatingBadge(rate: rating)
                            .padding(5)
                    }
                }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let topLeftText, !topLeftText.isEmpty {
                            BadgeView(text: topLeftText, icon: topLeftIcon, tint: topLeftTint, filled: true)
                        }
                        if let secondaryText, !secondaryText.isEmpty {
                            BadgeView(text: secondaryText, icon: secondaryIcon, tint: secondaryTint, filled: true)
                        }
                    }
                    .padding(5)
                }
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - SectionHeader

struct SectionHeader: View {
    let title: String
    var icon: Ph? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            if let icon {
                PIcon(icon: icon, weight: .fill, color: AppColor.accent, size: 15)
            }
            Text(title)
                .font(.headline)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline)
            }
        }
    }
}

// MARK: - FilterChip

struct FilterChip: View {
    let title: String
    var icon: Ph? = nil
    let isOn: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 5) {
                if let icon {
                    PIcon(icon: icon, weight: .fill, color: isOn ? AppColor.background : AppColor.textSecondary, size: 12)
                }
                Text(title)
                    .font(.subheadline)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(isOn ? AppColor.background : .primary)
            .background(
                Capsule().fill(isOn ? Color.accentColor : AppColor.surface)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Error / Offline views

struct MessageView: View {
    let icon: Ph
    var weight: Ph.IconWeight = .duotone
    let title: String
    var message: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            PIcon(icon: icon, weight: weight, color: AppColor.textSecondary, size: 44)
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let retry {
                Button(Strings.Common.retry, action: retry)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

struct OfflineBanner: View {
    var body: some View {
        HStack(spacing: 6) {
            PIcon(icon: Ph.wifiSlash, size: 14)
            Text(Strings.Common.offline)
            Spacer()
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.18))
    }
}

// MARK: - Stat pill

struct StatPill: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Site-style components

struct TypeChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(AppColor.surface))
            .foregroundStyle(.secondary)
    }
}

struct CoverRatingBadge: View {
    let rate: Double
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 2) {
            PIcon(icon: Ph.star, weight: .fill, color: .yellow, size: compact ? 8 : 10)
            Text(String(format: "%.1f", rate))
                .font(.system(size: compact ? 9 : 11, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, compact ? 4 : 6)
        .padding(.vertical, compact ? 2 : 3)
        .background(Capsule().fill(Color.black.opacity(0.62)))
    }
}

struct BadgeView: View {
    let text: String
    var icon: Ph? = nil
    var tint: Color = AppColor.accent
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            if let icon {
                PIcon(icon: icon, weight: .fill, color: filled ? .white : tint, size: 10)
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(filled ? .white : tint)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(filled ? tint : tint.opacity(0.14)))
    }
}

struct CoverThumb: View {
    let url: URL?
    var width: CGFloat = 64
    var height: CGFloat = 96
    var shouldLoad: Bool = true

    var body: some View {
        RemoteImage(url: url, shouldLoad: shouldLoad, maxPixel: 360)
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: Layout.radiusS, style: .continuous))
    }
}

struct HeroCard: View {
    let card: MangaCard
    var rank: Int? = nil
    var shouldLoad: Bool = true

    private var landscapeURL: URL? {
        if let raw = card.coverImageURL, !raw.isEmpty, let url = URL(string: raw) { return url }
        return card.coverURL
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: landscapeURL, shouldLoad: shouldLoad, maxPixel: 1200)
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.78)],
                startPoint: .center,
                endPoint: .bottom
            )
            VStack {
                HStack {
                    if let rank {
                        BadgeView(text: "\(rank)", icon: Ph.trophy, tint: AppColor.accent, filled: true)
                    }
                    Spacer()
                }
                Spacer()
            }
            .padding(10)
            if let rate = card.userRate, rate > 0 {
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 2) {
                            PIcon(icon: Ph.star, weight: .fill, color: .yellow, size: 11)
                            Text(String(format: "%.1f", rate))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                    }
                    Spacer()
                }
                .padding(10)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(card.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if let format = card.formatText {
                        HStack(spacing: 3) {
                            PIcon(icon: formatBadgeIcon(format), weight: .fill, color: .white, size: 10)
                            Text(format)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.white.opacity(0.22)))
                    }
                    if let latest = card.latestChapterNumber {
                        Text("Chapter \(Formatters.chapter(latest))")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .padding(14)
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous))
    }
}

struct MangaRow: View {
    let card: MangaCard
    var showsDescription: Bool = true
    var position: Int? = nil
    var shouldLoad: Bool = true

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack(alignment: .topLeading) {
                CoverThumb(url: card.coverURL, width: 112, height: 168, shouldLoad: shouldLoad)
                    .overlay(alignment: .topTrailing) {
                        if let rate = card.userRate, rate > 0 {
                            CoverRatingBadge(rate: rate)
                                .padding(4)
                        }
                    }
                if let position {
                    BadgeView(text: "\(position)", icon: Ph.trophy, tint: AppColor.accent, filled: true)
                        .padding(4)
                } else if let rank = card.rank {
                    BadgeView(text: "#\(rank)", icon: Ph.trophy, tint: AppColor.accent, filled: true)
                        .padding(4)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(card.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                HStack(spacing: 5) {
                    if let format = card.formatText {
                        BadgeView(text: format, icon: formatBadgeIcon(format), tint: AppColor.accent)
                    }
                    if let status = card.statusText {
                        BadgeView(text: status, icon: statusBadgeIcon(status), tint: statusBadgeTint(status))
                    }
                    if let badge = card.badgeText, !badge.isEmpty {
                        BadgeView(text: badge, icon: Ph.sparkle, tint: .orange)
                    }
                }
                HStack(spacing: 10) {
                    if let views = card.viewCount {
                        HStack(spacing: 2) {
                            PIcon(icon: Ph.eye, color: AppColor.textSecondary, size: 11)
                            Text(Formatters.compact(views))
                        }
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                if showsDescription, let description = card.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                if let latest = card.latestChapterNumber {
                    Text("Chapter \(Formatters.chapter(latest))" + (card.latestChapterTime.map { " · \(Formatters.relative($0))" } ?? ""))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}


private func formatBadgeIcon(_ format: String) -> Ph {
    switch format.lowercased() {
    case "manhwa": return Ph.books
    case "manhua": return Ph.paintBrush
    default: return Ph.bookOpen
    }
}

private func statusBadgeIcon(_ status: String) -> Ph {
    switch status.lowercased() {
    case "ongoing": return Ph.circleNotch
    case "tamat": return Ph.sealCheck
    case "hiatus": return Ph.pauseCircle
    default: return Ph.tag
    }
}

private func statusBadgeTint(_ status: String) -> Color {
    switch status.lowercased() {
    case "ongoing": return AppColor.accent
    case "tamat": return .green
    case "hiatus": return .orange
    default: return AppColor.textSecondary
    }
}


extension MangaCard {
    var coverBadgePrimary: (text: String, icon: Ph, tint: Color)? {
        if let badge = badgeText, !badge.isEmpty {
            return (badge, Ph.sparkle, .orange)
        }
        if let format = formatText {
            return (format, formatBadgeIcon(format), AppColor.accent)
        }
        return nil
    }

    var coverBadgeSecondary: (text: String, icon: Ph, tint: Color)? {
        guard let status = statusText else { return nil }
        return (status, statusBadgeIcon(status), statusBadgeTint(status))
    }
}
