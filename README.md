# Komik Box

Pembaca komik native iOS (SwiftUI, iOS 17+) — katalog, reader strip webtoon,
bookmark + riwayat baca lokal (SwiftData). Tanpa login, tanpa App Store.
Build: Codemagic (unsigned IPA) → SideStore (signed on-device dengan Apple ID gratis).

Status: **perencanaan** — design doc di [`docs/superpowers/specs/2026-12-28-komikbox-design.md`](docs/superpowers/specs/2026-12-28-komikbox-design.md).

## Prinsip

- **Lokal-first**: bookmark, status baca (sedang dibaca / baca nanti / selesai / berhenti),
  dan riwayat halaman disimpan di perangkat (SwiftData). Tidak butuh akun.
- **Sumber data publik**: API katalog/reader bersifat publik; tidak ada endpoint privat yang dipanggil.
- **Satu arah data**: UI → store → API; tidak ada cache global yang menyembunyikan error.

## Arsitektur singkat

- SwiftUI + SwiftData, target iOS 17+.
- `KomikBox` app target; modul sumber di `Sources/` (App, Features, Core, Data).
- Proyek di-generate dengan XcodeGen (`project.yml`) di CI — tidak ada `.xcodeproj` yang di-commit.
- Build unsigned: Codemagic macOS M2 → artifact `KomikBox-unsigned.ipa` → SideStore.

## Build

Lihat `codemagic.yaml` (ditambahkan saat masuk tahap build).

## Lisensi

MIT — lihat [`LICENSE`](LICENSE).
