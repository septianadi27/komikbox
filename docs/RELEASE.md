# Rilis Komik Box

## Prasyarat

- Repo terhubung ke Codemagic (project type **iOS**, workflow `ios-unsigned`).
- iPhone dengan SideStore terpasang + Apple ID gratis untuk signing.

## Build IPA

1. Push ke `main` lalu di Codemagic klik **Start new build** → workflow `ios-unsigned` → branch `main`.
   (Trigger otomatis hanya untuk tag `v*`: `git tag v1.0.0 && git push origin v1.0.0`.)
2. Tunggu step: XcodeGen generate → unit tests → archive unsigned → zip `KomikBox-unsigned.ipa`.
3. Unduh artifact dari halaman build — atau dari GitHub Releases:
   - build branch `main` (manual) → pre-release tetap **`main-latest`** (`--prerelease`), aset `KomikBox-unsigned.ipa` ditimpa otomatis tiap build (hanya satu pre-release).
   - build tag `v*` → release biasa di tag tersebut.

## Sekali saja: GITHUB_TOKEN untuk GitHub Releases

1. Buat Personal Access Token di GitHub (Settings → Developer settings → Tokens):
   - Classic: scope `repo`.
   - Fine-grained: akses repo `komikbox`, permission **Contents: Read and write**.
2. Codemagic → app Komik Box → **Environment variables** → tambah variabel **secret** bernama `GITHUB_TOKEN` (scope workflow `ios-unsigned`).
3. Build tag: `git tag v1.0.0 && git push origin v1.0.0` → build jalan, lalu step "Publish GitHub Release" membuat release + mengunggah `KomikBox-unsigned.ipa`.

Catatan: repo private → asset release hanya bisa diunduh setelah login GitHub. Kalau ingin SideStore bisa mengambil langsung lewat URL (atau source JSON), jadikan repo **public** (lisensi MIT sudah ada).

## Pasang di iPhone

1. Kirim IPA ke iPhone (AirDrop / Files / URL).
2. SideStore → **My Apps** → **+** → pilih IPA.
3. SideStore menandatangani dengan Apple ID gratis (berlaku 7 hari; refresh on-device lewat LocalDevVPN).
4. Pembaruan: build ulang, buka IPA baru di SideStore — data lokal (bookmark, riwayat, unduhan) tetap.

## Checklist UAT

- [ ] Onboarding tampil sekali, lalu Beranda memuat Rekomendasi + Populer.
- [ ] Tab Rank Harian/Mingguan/Semua waktu menampilkan urutan berbeda.
- [ ] Jelajah: filter genre+status menerapkan hasil; scroll bawah menambah item.
- [ ] Cari judul/author/artist menampilkan hasil; riwayat pencarian tersimpan.
- [ ] Detail: bookmark 4 status, Lanjutkan membuka chapter & halaman terakhir dibaca, Komik Serupa muncul.
- [ ] Reader: Gulir saja dengan auto-scroll slider 15–240 pt/dtk, lanjut otomatis antar chapter.
- [ ] Lanjut otomatis default ON jeda 3 dtk menuju chapter berikutnya; chapter terakhir kembali ke detail.
- [ ] Airplane mode → placeholder "Tidak ada koneksi internet"; online kembali → gambar termuat otomatis.
- [ ] Unduh 1 chapter → terbaca di airplane mode; Rak → Unduhan menampilkan ukuran & bisa dihapus.
- [ ] Pengaturan: base URL tersimpan untuk https valid, tema, kualitas unduhan, hapus cache.
