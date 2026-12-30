# Komik Box

Pembaca komik native iOS (SwiftUI, iOS 17+) — katalog, reader strip webtoon/per halaman,
bookmark + riwayat baca lokal (SwiftData), unduhan chapter. Tanpa login, tanpa App Store.
Build: Codemagic (unsigned IPA) → SideStore (signed on-device dengan Apple ID gratis).

Status: **build & unit test hijau di Codemagic**, menunggu pemasangan & UAT di perangkat (lihat `docs/RELEASE.md`).
Design doc: [`docs/superpowers/specs/2026-12-28-komikbox-design.md`](docs/superpowers/specs/2026-12-28-komikbox-design.md)
Planning: [`docs/superpowers/plans/2026-12-28-komikbox-implementation.md`](docs/superpowers/plans/2026-12-28-komikbox-implementation.md)

## Fitur

- 4 tab: Beranda (Lanjutkan, Update, Rekomendasi, Populer + Rank Harian/Mingguan/Semua waktu), Jelajah (filter lengkap), Cari (judul/author/artist), Rak (Bookmark 4 status, Unduhan, Riwayat).
- Detail seri: statistik, genre/tema, Komik Serupa, daftar chapter + unduh per chapter.
- Reader mode Gulir dengan auto-scroll berkecepatan slider (15–240 pt/dtk), lanjut otomatis (Infinity Chapter, jeda Instan/3/5 dtk), fallback alasan gambar gagal + auto-retry saat koneksi kembali.
- Pengaturan: Baca, Unduhan, Tampilan, Sumber (base URL), Penyimpanan (cache), Tentang.
- Offline: baca chapter terunduh, snapshot beranda, banner offline.

## Prinsip

- **Lokal-first**: bookmark, status baca, riwayat halaman disimpan di perangkat (SwiftData). Tidak butuh akun.
- **Sumber data publik**: API katalog/reader bersifat publik; tidak ada endpoint privat yang dipanggil.
- **Satu arah data**: UI → store → API; tidak ada cache global yang menyembunyikan error.

## Arsitektur singkat

- SwiftUI + SwiftData, iOS 17+, Swift 5 language mode.
- Dependency: Kingfisher (gambar/cache) dan Alamofire (HTTP), SwiftPM.
- Proyek di-generate dengan XcodeGen (`project.yml`) di CI — tidak ada `.xcodeproj` yang di-commit.
- Build unsigned: Codemagic macOS M2 → artifact `KomikBox-unsigned.ipa` → SideStore.

## Build & pasang

1. Codemagic → Add application → repo ini → project type **iOS** → workflow `ios-unsigned`.
2. Build bisa dimulai manual (Start new build, branch `main`) atau otomatis lewat tag `v*`.
3. Unduh artifact `KomikBox-unsigned.ipa`.
4. SideStore → My Apps → + → pilih IPA → sign dengan Apple ID gratis (berlaku 7 hari, refresh via LocalDevVPN / Refresh All).

Detail: [`docs/RELEASE.md`](docs/RELEASE.md).

## Lisensi

MIT — lihat [`LICENSE`](LICENSE).


## Build & rilis

- **Push ke `main`**: GitHub Actions (`.github/workflows/ios-main.yml`) menjalankan unit test, membuat IPA unsigned, dan mengganti aset pada pre-release `main-latest` (otomatis, gratis untuk repo publik). Bisa juga dipicu manual (`workflow_dispatch`).
- **Tag `v*`**: Codemagic (`codemagic.yaml`) membuat IPA unsigned dan merilis GitHub Release.
