import SwiftUI
import PhosphorSwift

struct OnboardingView: View {
    let onDone: () -> Void

    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: Spacing.xl) {
            Spacer()
            PIcon(icon: Ph.bookOpenText, weight: .duotone, color: AppColor.accent, size: 64)
            Text(Strings.appName)
                .font(.largeTitle.bold())
            Text("Baca komik tanpa akun, simpan di perangkatmu.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: Spacing.m) {
                point(Ph.globeHemisphereWest, "Katalog publik dari sumber komik, tanpa login.")
                point(Ph.downloadSimple, "Unduh chapter untuk dibaca offline.")
                point(Ph.bookmarkSimple, "Bookmark, riwayat, dan posisi baca tersimpan lokal.")
            }
            .padding(.horizontal, Spacing.l)

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Tampilan")
                    .font(.subheadline.weight(.semibold))
                Picker("Tampilan", selection: Binding(
                    get: { settings.themeMode },
                    set: { settings.themeMode = $0 }
                )) {
                    ForEach(ThemeMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.horizontal, Spacing.l)

            Spacer()

            Button(action: onDone) {
                Text("Mulai")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.xl)
        }
    }

    private func point(_ icon: Ph, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            PIcon(icon: icon, weight: .duotone, color: AppColor.accent, size: 22)
                .frame(width: 28)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
