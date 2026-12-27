# Komik Box — Design Doc

Tanggal: 2026-12-28 · Status: **menunggu persetujuan**
Sumber kebenaran API: `/home/pjm/lab/hobby/shinigami-api/LAPORAN-API-SHINIGAMI.md` (di luar repo; salinan ringkas di §7).

## 1. Intent

Komik Box adalah pembaca komik native iOS untuk dipakai sendiri (di-sideload via SideStore) yang membaca katalog dari API publik `s2.shinigami.mx` tanpa akun. Semua data pribadi (bookmark, status baca, riwayat halaman, unduhan) disimpan di perangkat. Tujuannya: pengalaman baca webtoon/manga yang bersih, cepat, dan bisa dipakai offline, tanpa App Store dan tanpa login.

## 2. Goals

- Baca chapter webtoon (strip kontinu) dan manga (per halaman, termasuk spread 2 halaman landscape).
- Lanjut baca cepat: posisi halaman tersimpan per chapter, chapter selesai otomatis saat halaman terakhir terlihat.
- Bookmark 4 status (Sedang dibaca, Baca nanti, Selesai, Berhenti), riwayat baca, rak Update untuk chapter baru.
- Unduh chapter per chapter (manual), kualitas normal/hemat, dikelola di tab Rak, tampil pemakaian penyimpanan.
- Jelajah katalog dengan filter lengkap dan pencarian judul/author/artist.
- Offline: data tersimpan tetap tampil, unduhan bisa dibaca, banner offline + coba lagi.

## 3. Non-goals

- Login/akun, komentar, review, komunitas, notifikasi push, sinkronisasi iCloud.
- App Store/TestFlight, iPad layout khusus, bahasa Inggris.
- Multi-sumber aktif (base URL bisa diubah, tapi best-effort, bukan fitur yang dijamin).
- Editor/pengaturan lanjutan di luar yang tercantum di §6.

## 4. Anti-goals (dianggap gagal walau jalan)

- UI yang penuh iklan/gaya situs; Komik Box harus terasa bersih (ala Apple Books).
- Cache global yang menyembunyikan error; state harus satu arah UI → store → API.
- Fitur yang hanya jalan dengan login.
- Ketergantungan SDK eksternal berat; target IPA < 5 MB.

## 5. Constraints

- SwiftUI + SwiftData, target iOS 17+, Swift 6 mode language 5/6.
- Proyek di-generate XcodeGen (`project.yml`) di CI; tidak commit `.xcodeproj`.
- Build unsigned di Codemagic (macOS M2, kuota 250 menit/bulan) → artifact `.ipa` → sign di SideStore.
- Server pengembangan Linux tanpa Swift/Xcode: kode tidak bisa dikompilasi lokal; verifikasi lewat build Codemagic.
- API: `https://api.shinigami.io/v1` + CDN `https://cdn.shinigami.gg`; tanpa CORS/Referer issue; tanpa login.
- Cepat & hemat: dependency eksternal dibatasi — **Kingfisher** (image loading/cache) dan **Alamofire** (HTTP client) via SPM, untuk menekan risiko bug karena tidak ada kompilasi lokal; tanpa SwiftGen.

## 6. Keputusan (dari sesi brainstorming/grill)

| # | Topik | Keputusan |
|---|---|---|
| 1 | Pemakaian | Seimbang: lanjut baca dan jelajah sama penting |
| 2 | Cakupan v1 | Inti: katalog, filter, cari, detail, reader, bookmark, riwayat (tanpa komentar/komunitas) |
| 3 | Offline | Unduh per chapter, manual, kualitas default normal; opsi hemat (base_url_low) di Pengaturan |
| 4 | Reader | Strip kontinu + per halaman + spread dua halaman; strip & spread otomatis sesuai orientasi/lebar tetapi bisa dimatikan |
| 5 | Tema | Ikut sistem, ditambah pilihan tema di Pengaturan (sistem/terang/gelap); mode gelap nyaman |
| 6 | Tab bar | 4 tab: Beranda, Jelajah, Cari, Rak (badge update) |
| 7 | Rak | 3 segmen: Bookmark, Unduhan, Riwayat |
| 8 | Bookmark | 4 status: Sedang dibaca, Baca nanti, Selesai, Berhenti |
| 9 | Beranda | Rak: Lanjutkan, Update, Rekomendasi (home), Populer (top) |
| 10 | Unduhan | Manual: unduh → ada di Rak → hapus sendiri; tanpa batas kuota, tampilkan pemakaian; hanya berjalan saat app aktif |
| 11 | Progress | Simpan posisi tiap pindah halaman (debounce); chapter selesai otomatis saat halaman terakhir terlihat (§6.2) |
| 12 | Reader kontrol | Tap tengah sembunyikan/tampilkan UI; swipe kiri/kanan ganti chapter di mode halaman; tombol next/prev di bar bawah |
| 13 | Cari | Judul (q), author, artist terpisah; saran dari Populer; riwayat pencarian lokal |
| 14 | Filter Jelajah | Lengkap: genre, tema, subformat, format, status, minimal chapter, author, artist, urutan |
| 15 | Update | Refresh chapter terbaru untuk seri bookmark saat app dibuka; rak Update di Beranda + badge tab Rak |
| 16 | Offline | Tampilkan data tersimpan + banner offline + tombol coba lagi |
| 17 | Bahasa | Indonesia |
| 18 | Base URL | Bisa diubah di Pengaturan (advanced); perubahan ke sumber lain best-effort: fitur yang field-nya hilang dinonaktifkan |
| 19 | Pengguna baru | Onboarding 1 layar → Beranda |
| 20 | Lisensi | MIT |
| 21 | Reader control | Auto-scroll 4 level (Lambat/Normal/Cepat/Kilat); lanjut otomatis default ON, jeda 3 dtk; chapter terakhir → langsung header judul seri |
| 22 | Pengaturan | 1 halaman: Baca, Unduhan, Tampilan, Sumber, Penyimpanan, Tentang |
| 23 | Format Manhwa/Manhua | Default Gulir, boleh diganti saat membaca |
| 24 | Beranda | Tambah tab Rank Harian/Mingguan/All Time (tanpa hero) |
| 25 | Detail | Tambah rail Komik Serupa + baris statistik (rating, views, rank) |
| 26 | Pengaturan | Tetap memuat konfigurasi lama: base URL (Sumber), kualitas unduhan (Unduhan), tema (Tampilan), hapus cache & ukuran (Penyimpanan), versi & lisensi (Tentang) |
| 27 | Gagal muat gambar | Placeholder + alasan spesifik (offline/timeout/404/5xx/decode) + tombol "Coba lagi"; auto-retry semua gambar gagal saat koneksi kembali (NWPathMonitor) |

### 6.1 Panggilan teknis (diputuskan builder, bisa dikoreksi)

- Bundle ID `id.septianadi27.komikbox`, display name `Komik Box`.
- Dependency eksternal hanya **Kingfisher 8.17+** (gambar) dan **Alamofire 5.12+** (HTTP), keduanya SPM; tanpa SwiftGen atau library lain.
- URLSession bersama (`URLCache` 50 MB memori + 200 MB disk) + `NSCache` untuk gambar chapter yang sedang dibaca.
- Pen ulisan riwayat: debounce 0,5 detik per pindah halaman.
- Refresh update: `GET /manga/detail/{id}` per bookmark, maks 4 paralel, saat app jadi aktif (foreground) bukan saat resume dari background.
- `limit=2000` untuk daftar chapter (cukup untuk seri terpanjang yang diketahui: 956).
- Unduhan berurutan per seri, 2 seri paralel; file di `Application Support/Downloads/<mangaID>/<chapterID>/`.
- Semua teks UI dalam satu file `Strings.swift` (bahasa Indonesia saja).

### 6.2 Hasil builder check — panggilan yang saya ambil (periksa saat membaca)

| Isu | Keputusan |
|---|---|
| Mode reader default | Ditentukan dari gambar halaman: rasio tinggi/lebar halaman pertama ≥ 2,2 → **strip**; selain itu **paged**. Spread otomatis di landscape lebar ≥ 700 pt (dapat dimatikan). Override manual disimpan per seri (`AppStorage`), tombol "Spread" hanya per sesi |
| Definisi chapter selesai | Saat halaman terakhir (indeks `pageCount-1`) terlihat di layar. `isCompleted` **sticky**: baca ulang tidak mengubahnya kembali. Formula lama `≥95%` dibuang |
| Bookmark otomatis | Tidak. Lanjut baca memakai `ChapterProgress`; bookmark hanya dibuat/diubah lewat tombol di Detail. Status bookmark tidak diubah otomatis saat chapter selesai |
| `seenLatestChapterNumber` | Diisi `latestChapterNumber` saat bookmark dibuat (jadi seri baru di-bookmark tidak langsung "baru"), lalu diperbarui ke `latest` saat Detail seri dibuka. Badge tab Rak = jumlah bookmark dengan `latest > seen`. Section Update beranda memakai daftar yang sama |
| Posisi di mode strip | Simpan `pageIndex` + `pageOffset` (0…1, posisi relatif di dalam gambar halaman). Ganti halaman kembali ke posisi tersebut |
| Swipe mode paged | Swipe horizontal = pindah halaman. Swipe kiri di halaman terakhir = chapter berikutnya; swipe kanan di halaman pertama = chapter sebelumnya |
| Offline lanjut chapter | Unduhan menyimpan manifest termasuk urutan chapter seri (`manga_id`, `chapter_number`). Saat offline, akhir chapter menawarkan chapter terunduh berikutnya; unduhan bisa dibuka dari Detail, Bookmark, dan Rak → Unduhan |

### 6.3 Perbandingan dengan UI/UX s2.shinigami.mx (2026-12-28)

Situs: gelap penuh (`#0a0a0a`, `#141414`, `#2a2a2a`), aksen emas `oklch(76.9% .188 70.08)`, Inter, radius 6–8; 5 tab (Home, Komik, Pustaka, Komunitas, Profil); Beranda = hero + Rekomendasi + Rank Harian/Mingguan/All Time + chip sumber + feed update; `/series` = tombol Filter + input "Cari judul manga..." + sort + baris list; Detail = 4 statistik + tombol Mulai baca/Notif/Bookmark/Beri Rating + rail KOMIK SERUPA + tab Detail/Komentar/Review + daftar chapter berbadge `Baru`; Reader = pill + toolbar prev/next + Auto/Mode/Komentar/Panduan + end-card reaksi; Pengaturan/Baca = MODE BACA (Gulir/Halaman; Manhwa/Manhua hanya Gulir), LEBAR HALAMAN (Pas layar/Lebar), LANJUT OTOMATIS (Infinity + jeda Instan/3/5 dtk) + KECEPATAN AUTOSCROLL (Lambat/Normal/Cepat/Kilat).

Ditempadakan sesuai keputusan Anda: nama tab & tema tetap (Beranda/Jelajah/Cari/Rak; terang-gelap netral) karena lebih alami di iOS; beranda + tab Rank (tanpa hero); detail + rail Komik Serupa & statistik; reader auto-scroll 4 level + lanjut otomatis + akhir chapter + pengaturan baca (3 mode + lebar + kecepatan + infinity/jeda); pengaturan satu halaman 6 item yang tetap memuat base URL, kualitas unduhan, tema, cache, dan tentang.

## 7. Ringkasan API yang dipakai

| Kebutuhan | Endpoint | Catatan |
|---|---|---|
| Beranda: Populer | `GET /manga/top?limit=12` (+ `cursor`) | publik |
| Beranda: Rekomendasi | `GET /manga/recommendation/lists/home` | `data.mangas` |
| Jelajah / Cari | `GET /manga/list` | `q`, `author`, `artist`, `genre`, `theme`, `subformat`, `format`, `type`, `status`, `min`, `sort`, `sort_order`, `limit`, `offset` |
| Taxonomy (chip filter) | `GET /taxonomy/list?type=genre|theme|subformat|format&limit=100` | cache in-memory saat sesi |
| Detail seri | `GET /manga/detail/{manga_id}` | `data` |
| Daftar chapter | `GET /chapter/{manga_id}/list?limit=2000&sort_by=chapter_number&sort_order=desc` | |
| Halaman reader | `GET /chapter/detail/{chapter_id}` | URL gambar = `base_url + chapter.path + chapter.data[i]`; `dims[i]=[w,h]` |
| Update deteksi | `GET /manga/detail/{id}` | bandingkan `latest_chapter_number` |

Amplop sukses: `{retcode:0, data, meta{has_next,limit,offset,next_cursor}}`. Error validasi HTTP 400 / `404001`; endpoint privat tidak dipakai. Detail field ada di laporan API; DTO hanya men-decode field yang dipakai + opsional.

## 8. Arsitektur

```
Sources/
  App/         KomikBoxApp, RootView (TabView), Onboarding, AppSettings (baseURL, tema, kualitas)
  Core/        APIClient (async/await), Endpoint, DTO (Codable), ImageCacheSetup (Kingfisher), ImageFailure, NetworkMonitor, Formatters, Strings
  Data/        Bookmark, ChapterHistory, DownloadedChapter, SearchHistory (SwiftData) + LibraryStore
  Features/
    Home/      HomeView + HomeViewModel (Lanjutkan, Update, Rekomendasi, Populer)
    Browse/    BrowseView (filter lengkap, paging offset)
    Search/    SearchView (judul/author/artist, riwayat, saran)
    Library/   LibraryView (segmen Bookmark/Unduhan/Riwayat)
    Detail/    SeriesDetailView (info + daftar chapter + unduh)
    Reader/    ReaderView (strip/paged/spread), ReaderChrome, PageImage
    Settings/  SettingsView
  DesignSystem/ Theme, CoverCard, Chip, SegmentedPicker, SectionHeader
Tests/         DecodeTests (fixture JSON), LibraryLogicTests (status/progress/selesai)
```

- Pola: `View` → `@Observable` ViewModel → `APIClient` atau `LibraryStore`. Tidak ada singleton mutable kecuali `APIClient` actor; cache gambar dikelola Kingfisher (`ImageCache.default`).
- Satu arah data: tidak ada cache global hasil fetch; ViewModel memegang state dan menampilkan error/atau data.
- Offline: setiap VM menyimpan snapshot terakhir di memory + `MangaSnapshot` SwiftData untuk Beranda/Jelajah terakhir; saat error jaringan dan ada snapshot, tampilkan snapshot + `OfflineBanner`.

### 8.1 Skema SwiftData

```swift
@Model final class Bookmark {
  @Attribute(.unique) var mangaID: String
  var title: String; var coverURL: String?
  var readingStatus: ReadingStatus      // reading, readLater, completed, drop
  var latestChapterNumber: Int?         // terakhir diketahui
  var seenLatestChapterNumber: Int?     // terakhir yang sudah dilihat user
  var addedAt: Date; var updatedAt: Date
}
@Model final class ChapterProgress {
  @Attribute(.unique) var chapterID: String
  var mangaID: String; var chapterNumber: Int
  var pageIndex: Int                    // 0-based
  var pageOffset: Double                // 0…1 posisi di dalam gambar halaman (mode strip)
  var pageCount: Int
  var isCompleted: Bool                 // sticky: true saat halaman terakhir terlihat
  var updatedAt: Date
}
@Model final class DownloadedChapter {
  @Attribute(.unique) var chapterID: String
  var mangaID: String; var chapterNumber: Int; var title: String
  var quality: DownloadQuality          // normal, low
  var pageCount: Int; var byteSize: Int64
  var localPath: String                 // relatif ke Application Support
  var state: DownloadState              // queued, downloading, done, failed
  var downloadedAt: Date
}
@Model final class SearchHistory { var query: String; var at: Date }
@Model final class MangaSnapshot { var key: String; var json: Data; var fetchedAt: Date }
```

- `ReadingStatus` dan status lain `String`-backed enum agar aman di SwiftData.
- "Lanjutkan" = untuk tiap manga, ambil `ChapterProgress` dengan `updatedAt` terbaru. Tampil di rak Lanjutkan bila chapter itu belum `isCompleted` atau masih ada chapter sesudahnya. Chapter yang dibuka = chapter tersebut pada `pageIndex`/`pageOffset`.
- "Selesai" chapter = halaman terakhir (`pageIndex == pageCount-1`) terlihat di layar (lihat §6.2). `isCompleted` tidak pernah dikembalikan ke `false`.

### 8.2 Alur utama

- **Mulai dingin**: jika belum pernah onboarding (flag `AppStorage`) → Onboarding (1 layar, 3 poin + tombol "Mulai") → Beranda.
- **Beranda**: Rak Lanjutkan (dari lokal), Update (bookmark yang `latestChapterNumber > seen`), Rekomendasi (`lists/home`), Populer (`/manga/top`), plus tab Rank Harian/Mingguan/All Time. Tarik-untuk-refresh.
- **Jelajah**: grid cover 2 kolom (iPhone) / 4 kolom (iPad), header tombol "Filter" yang membuka sheet berisi chip/chip dropdown filter lengkap; paging `offset` sampai `has_next=false`.
- **Cari**: field dengan debounce 300 ms; mode Judul/Author/Artist; sebelum mengetik: riwayat (chips) + Saran (judul dari Populer). Panggil `/manga/list?q=` (atau `author=`/`artist=`).
- **Detail**: cover, judul, alt title, status, tahun, genre/tema chips, rating/view, sinopsis dengan expand; tombol "Lanjutkan / Mulai baca" (chapter terakhir dibaca atau chapter 1); daftar chapter urut desc dengan baris: nomor, judul, tanggal, ikon unduh/progress/centang; tap = buka reader; swipe/konteks = unduh/hapus.
- **Reader**: buka `chapter/detail`, susun URL gambar dari `base_url` (atau `base_url_low` kalau setelan hemat) + path + file; mode default ditentukan dari rasio `dims` halaman pertama (≥ 2,2 → strip, selain itu paged; §6.2). Mode Gulir (LazyVStack), Per halaman (paging horizontal), Dua halaman (spread landscape, bisa dimatikan). Kecepatan auto-scroll: Lambat/Normal/Cepat/Kilat. Posisi ditutup: `pageIndex` + `pageOffset` (debounce 0,5 dtk); auto-scroll juga memperbarui posisi. `isCompleted` saat halaman terakhir terlihat (sticky); lanjut otomatis (default ON, jeda 3 dtk) ke chapter berikutnya; jika tidak ada, langsung ke header judul seri. Swipe kiri di halaman terakhir / next → chapter berikutnya; swipe kanan di halaman pertama → chapter sebelumnya. Tiap halaman punya state `loading/success/failed(ImageFailure)`; saat gagal tampil placeholder beralasan + "Coba lagi"; `NetworkMonitor` memicu `retryFailedImages()` otomatis saat koneksi kembali.
- **Rak**: segmented Bookmark (filter status + urut), Unduhan (total pemakaian + daftar per seri, hapus), Riwayat (semua chapter tersimpan; hapus).
- **Pengaturan** (gear di Beranda), satu halaman — **tetap lengkap**:
  - **Baca**: mode (Gulir/Per halaman/Dua halaman + default Gulir untuk format Manhwa/Manhua), lebar (Pas layar/Lebar), kecepatan auto-scroll (Lambat/Normal/Cepat/Kilat), lanjut otomatis (on/off + jeda Instan/3/5 dtk).
  - **Unduhan**: kualitas (Normal/Hemat), pemakaian, hapus per seri/semua.
  - **Tampilan**: Sistem/Terang/Gelap.
  - **Sumber**: base URL advanced (default `https://api.shinigami.io/v1`, reset, validasi https).
  - **Penyimpanan**: hapus semua cache gambar + ukuran.
  - **Tentang**: versi, lisensi MIT.


### 8.3 Unduhan

- `DownloadManager` (@Observable): antrean; untuk setiap chapter: `GET /chapter/detail/{id}` → daftar URL → unduh berurutan, tulis file ke `Application Support/Downloads/<mangaID>/<chapterID>/page-0001.jpg` → simpan manifest JSON (page count, kualitas, byte size) → `DownloadedChapter.state = .done`.
- Hanya berjalan saat app aktif; tidak ada background URLSession. Saat app ditutup di tengah unduhan, chapter kembali `queued` (file parsial dihapus saat reload).
- Unduhan dibatalkan/hapus: hapus folder + record.
- Reader memilih sumber gambar: jika `DownloadedChapter.state == .done` dan file ada → baca file lokal, else jaringan.
- Penyimpanan dihitung dari `byteSize` + `URLCache.currentDiskUsage`.

### 8.4 Perubahan base URL

- Disimpan di `AppStorage`; `APIClient` membaca ulang base URL per sesi (build `URLRequest` dari base URL saat itu), bukan singleton yang membeku.
- Best-effort: DTO memakai field opsional; jika `manga_id`/`chapter.data`/`base_url` tidak ada, fitur terkait menampilkan state "tidak didukung sumber ini" (bukan crash). Pengaturan menampilkan catatan singkat: "Sumber lain didukung selama format respons sama".

## 9. Desain visual

Arah: **bersih & netral, fokus cover, ala Apple Books**.

- Warna: `Color(.systemBackground)` / `.secondarySystemBackground`; aksen `Color.accentColor` default sistem (tidak memaksakan warna merek); teks `primary`/`secondary`. Mode gelap mengikuti `colorScheme` (hitam murni tidak dipakai; `systemBackground` memberi gelap lembut).
- Tipografi: SF Pro sistem — judul seri `.title3.weight(.semibold)`, judul section `.headline`, meta `.footnote.secondary`, angka chapter monospaced digit.
- Cover: rasio 2:3, sudut 14 pt (cover portrait dari `cover_portrait_url`, fallback `cover_image_url`), grid 2 kolom iPhone / 4 kolom iPad, jarak 16 pt/24 pt.
- Kartu "Lanjutkan": cover kecil 56×84 + judul + "Ch. 123 · hal 4/12" + progress bar tipis 4 pt.
- Filter: sheet `.medium`/`.large` dengan chip bulat (pilih 1 banyak untuk genre/tema), segmented untuk format/status, slider/segmented minimal chapter (Semua/10/50/100/200), tombol Reset & Terapkan di bawah.
- Reader: latar hitam di mode gelap, abu terang di mode terang; chrome semi-transparan (`ultraThinMaterial`) yang muncul/hilang animasi 0,2 dtk.
- Aksesibilitas: label VoiceOver pada cover (judul seri), tombol ≥ 44×44 pt, Dynamic Type didukung (bukan fixed size).

## 10. Edge case & error

- API gagal/timeout (10 dtk): tampilkan snapshot terakhir + banner offline + "Coba lagi".
- `data: null` pada chapter list → state "Chapter belum tersedia".
- UUID asal / manga 404 → pesan "Seri tidak ditemukan".
- Gambar gagal dimuat (reader & cover) → placeholder seukuran halaman/cover dengan **alasan kegagalan** yang spesifik: "Tidak ada koneksi" (offline), "Waktu habis / server lambat" (timeout), "Gambar tidak tersedia (404)" , "Server gambar bermasalah (5xx)", "Gambar gagal diproses" (decode/invalid URL), plus tombol "Coba lagi". Reader tidak macet (tetap bisa lanjut halaman/chapter).
- Koneksi kembali (NWPathMonitor `unsatisfied → satisfied`) → otomatis memuat ulang **semua gambar gagal** di chapter yang sedang terbuka (cache entry dihapus dulu + view di-recreate), tanpa menekan "Coba lagi"; status tiap gambar kembali loading → sukses/gagal(new reason).
- Chapter sangat panjang (956): list chapter pakai `LazyVStack` + pencarian lokal nomor chapter (searchable di dalam sheet daftar chapter) bila > 300 item.
- Kata "Unduh" saat offline: tombol nonaktif dengan alasan.
- Menghapus seri dari bookmark tidak menghapus riwayat/unduhan (dikelola terpisah di Rak).
- Base URL tidak valid → validasi https + tolak kosong; jika gagal fetch, tetap tersimpan tapi beri tombol reset.

## 11. Testing & verifikasi

- Unit test Swift (XCTest): decode fixture JSON nyata (manga list/detail, chapter list/detail, taxonomy, recommendation) → model; aturan selesai (halaman terakhir terlihat, sticky); pemilihan chapter "Lanjutkan"; pembentukan URL gambar `base_url + path + data[i]`; aturan badge `seen`.
- Fixture disimpan di `Tests/Fixtures/*.json` (diambil dari `samples/` laporan API, tanpa data rahasia).
- Tidak ada UI test otomatis di v1; verifikasi visual lewat build Codemagic ke iPhone + SideStore (tidak ada Xcode lokal).
- Build check: `xcodebuild build -scheme KomikBox -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO` di Codemagic; warning dianggap gagal bila Swift 6 concurrency.
- Definition of done per milestone: build hijau di Codemagic; IPA artifact ada; fitur dicoba di perangkat.

## 12. Milestone

| M | Isi | Bukti selesai |
|---|---|---|
| M0 | Scaffold: `project.yml`, `codemagic.yaml`, struktur folder, DTO + APIClient, fixture test, DesignSystem dasar | Build Codemagic hijau, unit test lulus, IPA artifact |
| M1 | Beranda (Populer/Rekomendasi) + Jelajah (filter lengkap) + Cari + Detail + Reader online (strip/paged/spread) | Bisa baca chapter nyata di perangkat |
| M2 | Bookmark 4 status, riwayat halaman, Lanjutkan, Update refresh + badge, Rak segmen Bookmark/Riwayat | Lanjut baca setelah app ditutup; chapter selesai saat halaman terakhir terlihat |
| M3 | Unduhan chapter manual + kualitas + pengelolaan di Rak + baca dari file lokal | Chapter terunduh terbaca saat airplane mode |
| M4 | Pengaturan lengkap, onboarding, offline banner/snapshot, tema, polish aksesibilitas | UAT beres; IPA final |
| M5 | Rilis: tag GitHub, build Codemagic, SideStore | IPA terpasang & refresh jalan |

## 13. Pendekatan yang dipertimbangkan (dan ditolak)

- **PWA**: nol SDK/signing, tapi tidak bisa masuk SideStore IPA, storage Safari bisa dibersihkan; ditolak karena pengguna memilih IPA.
- **App server (backend proxy + akun sendiri)**: tidak perlu karena CORS `*` dan data pribadi cukup ditangani lokal; ditolak (tambah kompleksitas, perlu hosting).
- **CoreData/JSON untuk iOS 16**: ditolak; pengguna memilih iOS 17+ dan SwiftData.
- **Background URLSession untuk unduhan**: ditolak; unduhan hanya saat app aktif (lebih sederhana, progres jelas).
- **Dependency image loader pihak ketiga**: ditolak; `URLSession` + `URLCache` + `NSCache` cukup untuk v1.

## 14. Yang tersisa untuk builder

Detail kecil yang tidak perlu keputusan pemilik: nama file/tipe internal, ikon aplikasi (dibuat dari SF Symbol/vektor sendiri saat M4), teks persis label UI, animasi transisi, konfigurasi Swift 6 concurrency, struktur `project.yml`, dan penamaan workflow Codemagic (`ios-unsigned`).
