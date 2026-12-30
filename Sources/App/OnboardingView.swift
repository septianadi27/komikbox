import SwiftUI

struct OnboardingView: View {
    let onDone: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var page = 0
    private let pageCount = 4

    var body: some View {
        @Bindable var s = settings

        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < pageCount - 1 {
                    Button("Lewati") { onDone() }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)

            TabView(selection: $page) {
                welcomePage.tag(0)
                readerPage.tag(1)
                offlinePage.tag(2)
                libraryPage(settings: s).tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.2), value: page)

            HStack(spacing: 8) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? AppColor.accent : AppColor.textSecondary.opacity(0.25))
                        .frame(width: index == page ? 22 : 7, height: 7)
                        .animation(.easeInOut(duration: 0.2), value: page)
                }
                Spacer()
                Button {
                    if page < pageCount - 1 {
                        withAnimation { page += 1 }
                    } else {
                        settings.hasOnboarded = true
                        onDone()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(page == pageCount - 1 ? "Mulai baca" : "Lanjut")
                        PIcon(icon: page == pageCount - 1 ? Ph.bookOpen : Ph.caretRight, weight: .bold, size: 13)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.l)
        }
    }

    // MARK: - Pages

    private var welcomePage: some View {
        pageShell(
            icon: Ph.globeHemisphereWest,
            kicker: "Selamat datang",
            title: "Semua bacaanmu,\ndi satu rak",
            subtitle: "Komik Box membaca katalog publik tanpa akun — pilih, tandai, dan lanjutkan kapan saja."
        ) {
            HStack(spacing: Spacing.m) {
                markTile(size: 92)
                VStack(alignment: .leading, spacing: 6) {
                    specRow(Ph.books, "Project · Manga · Manhwa · Manhua")
                    specRow(Ph.funnelSimple, "Jelajah dengan filter lengkap")
                    specRow(Ph.magnifyingGlass, "Cari judul, penulis, dan artis")
                }
            }
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous).fill(AppColor.surface.opacity(0.85)))
        } highlights: {
            highlight(Ph.bookmarkSimple, "Tanpa login", "Tidak ada akun, tidak ada iklan; semua pilihanmu tersimpan di perangkat.")
            highlight(Ph.sparkle, "Tema mengikuti selera", "Terang, gelap, atau ikut sistem — bisa diganti kapan saja.")
        }
    }

    private var readerPage: some View {
        pageShell(
            icon: Ph.bookOpen,
            kicker: "Pengalaman baca",
            title: "Gulir mulus,\nlanjut tanpa putus",
            subtitle: "Mode gulir dengan kecepatan auto-scroll yang bisa diatur dan efek pudar halus di tepi layar."
        ) {
            VStack(spacing: Spacing.s) {
                RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [AppColor.accent.opacity(0.28), AppColor.accent.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 120)
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "text.alignleft")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(AppColor.accent)
                            HStack(spacing: 6) {
                                PIcon(icon: Ph.gauge, color: AppColor.accent, size: 13)
                                Capsule().fill(AppColor.accent).frame(width: 46, height: 5)
                                Capsule().fill(AppColor.accent.opacity(0.25)).frame(width: 60, height: 5)
                                Text("55").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            Text("Gulir · kecepatan bisa diatur")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
            }
            .padding(.horizontal, Spacing.l)
        } highlights: {
            highlight(Ph.gauge, "Auto-scroll konsisten", "Kecepatan 15–240 pt/dtk lewat slider, bisa dijeda kapan saja.")
            highlight(Ph.infinity, "Lanjut chapter otomatis", "Jeda instan, 3, atau 5 detik setelah halaman terakhir.")
            highlight(Ph.sparkle, "Fade in / fade out", "Halaman muncul dan menghilang lembut mengikuti latar baca.")
        }
    }

    private var offlinePage: some View {
        pageShell(
            icon: Ph.downloadSimple,
            kicker: "Hemat kuota",
            title: "Siap dibaca\ntanpa internet",
            subtitle: "Gambar hanya dimuat saat terlihat di layar, lalu diunduh bila ingin dibaca offline."
        ) {
            HStack(spacing: Spacing.m) {
                statTile(Ph.lightning, "Lazy load", "Muat ±2 item di luar layar")
                statTile(Ph.downloadSimple, "Unduhan", "Chapter tersimpan lokal")
            }
            .padding(.horizontal, Spacing.l)
        } highlights: {
            highlight(Ph.hardDrive, "Pilih kualitas", "Normal (default) atau Hemat kuota untuk gambar lebih ringan.")
            highlight(Ph.wifiSlash, "Baca offline", "Chapter terunduh tetap bisa dibuka tanpa jaringan.")
            highlight(Ph.images, "Cache hemat", "Hanya versi kecil gambar yang disimpan, bukan file aslinya.")
        }
    }

    private func libraryPage(settings s: AppSettings) -> some View {
        pageShell(
            icon: Ph.bookmarkSimple,
            kicker: "Rak pribadi",
            title: "Tersimpan rapi\ndi perangkatmu",
            subtitle: "Bookmark empat status, riwayat per judul, dan posisi baca tersimpan lokal — tanpa sinkronisasi akun."
        ) {
            VStack(spacing: Spacing.m) {
                HStack(spacing: 6) {
                    statusPill(Ph.bookOpen, "Sedang dibaca", AppColor.accent)
                    statusPill(Ph.hourglassMedium, "Baca nanti", .orange)
                }
                HStack(spacing: 6) {
                    statusPill(Ph.sealCheck, "Selesai", .green)
                    statusPill(Ph.prohibit, "Berhenti", AppColor.textSecondary)
                }
            }
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous).fill(AppColor.surface.opacity(0.85)))

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Tampilan")
                    .font(.subheadline.weight(.semibold))
                Picker("Tampilan", selection: Binding(
                    get: { s.themeMode },
                    set: { s.themeMode = $0 }
                )) {
                    ForEach(ThemeMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
        } highlights: {}
    }

    // MARK: - Pieces

    private func pageShell<Preview: View>(
        icon: Ph,
        kicker: String,
        title: String,
        subtitle: String,
        @ViewBuilder preview: () -> Preview,
        @ViewBuilder highlights: () -> some View
    ) -> some View {
        let previewContent = preview()
        let highlightsContent = highlights()
        return GeometryReader { geo in
            ScrollView {
                VStack(spacing: Spacing.l) {
                    previewContent

                    VStack(spacing: Spacing.s) {
                        HStack(spacing: 5) {
                            PIcon(icon: icon, weight: .fill, color: AppColor.accent, size: 12)
                            Text(kicker.uppercased())
                                .font(.caption2.weight(.bold))
                                .tracking(0.6)
                                .foregroundStyle(AppColor.accent)
                        }
                        Text(title)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, Spacing.l)

                    VStack(alignment: .leading, spacing: Spacing.m) {
                        highlightsContent
                    }
                    .padding(.horizontal, Spacing.l)
                }
                .padding(.vertical, Spacing.m)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .center)
            }
        }
    }

    private func highlight(_ icon: Ph, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            PIcon(icon: icon, weight: .duotone, color: AppColor.accent, size: 22)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func markTile(size: CGFloat) -> some View {
        Image("app-mark")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
    }

    private func specRow(_ icon: Ph, _ text: String) -> some View {
        HStack(spacing: 6) {
            PIcon(icon: icon, weight: .fill, color: AppColor.accent, size: 12)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    private func statTile(_ icon: Ph, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PIcon(icon: icon, weight: .duotone, color: AppColor.accent, size: 24)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(text)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous).fill(AppColor.surface))
    }

    private func statusPill(_ icon: Ph, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 4) {
            PIcon(icon: icon, weight: .fill, color: tint, size: 11)
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(Capsule().fill(tint.opacity(0.14)))
    }
}
