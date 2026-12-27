import SwiftUI

struct OnboardingView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: Spacing.xl) {
            Spacer()
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text(Strings.appName)
                .font(.largeTitle.bold())
            Text("Baca komik tanpa akun, simpan di perangkatmu.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: Spacing.m) {
                point("globe", "Katalog publik dari sumber komik, tanpa login.")
                point("arrow.down.circle", "Unduh chapter untuk dibaca offline.")
                point("bookmark", "Bookmark, riwayat, dan posisi baca tersimpan lokal.")
            }
            .padding(.horizontal, Spacing.l)

            Spacer()

            Button(action: onDone) {
                Text("Mulai")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Color.accentColor))
                    .foregroundStyle(Color(.systemBackground))
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.xl)
        }
    }

    private func point(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: icon)
                .frame(width: 28)
                .foregroundStyle(.tint)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
