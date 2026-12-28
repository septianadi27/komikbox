import SwiftUI
import Kingfisher

// MARK: - RemoteImage

struct RemoteImage: View {
    let url: URL?

    @State private var monitor = NetworkMonitor.shared
    @State private var failure: ImageFailure?
    @State private var attempt = 0

    var body: some View {
        ZStack {
            if let url {
                KFImage(url)
                    .placeholder { placeholder(showProgress: true) }
                    .fade(duration: 0.15)
                    .cacheOriginalImage()
                    .onSuccess { _ in failure = nil }
                    .onFailure { error in
                        failure = ImageFailure.classify(error)
                    }
                    .resizable()
                    .scaledToFill()
                    .id("\(url.absoluteString)-\(attempt)")
            } else {
                placeholder(showProgress: false, message: ImageFailure.invalid.message)
            }
        }
        .onChange(of: monitor.reconnectCount) { _, _ in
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

    @ViewBuilder
    private func placeholder(showProgress: Bool, message: String? = nil) -> some View {
        ZStack {
            Color(.secondarySystemBackground)
            VStack(spacing: 6) {
                if showProgress {
                    ProgressView()
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.tertiary)
                    if let text = message ?? failure?.message {
                        Text(text)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 4)
                    }
                    if failure != nil {
                        Button(Strings.Common.retry) { retry() }
                            .font(.caption2.bold())
                            .buttonStyle(.borderless)
                    }
                }
            }
            .padding(4)
        }
    }
}

// MARK: - CoverCard

struct CoverCard: View {
    let title: String
    let coverURL: URL?
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RemoteImage(url: coverURL)
                .coverStyle()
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
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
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
    let isOn: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(isOn ? Color(.systemBackground) : .primary)
                .background(
                    Capsule().fill(isOn ? Color.accentColor : Color(.secondarySystemBackground))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Error / Offline views

struct MessageView: View {
    let icon: String
    let title: String
    var message: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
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
            Image(systemName: "wifi.slash")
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
