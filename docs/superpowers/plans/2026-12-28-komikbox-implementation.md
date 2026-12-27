# Komik Box Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Aplikasi iOS native pembaca komik (katalog, reader 3 mode, unduhan, bookmark + riwayat lokal) yang di-build unsigned di Codemagic dan di-sideload lewat SideStore.

**Architecture:** Satu app target SwiftUI + SwiftData, dependency hanya Kingfisher (gambar) dan Alamofire (HTTP). `Sources/Core` memuat DTO + `APIClient` (Alamofire `Session` async), `Sources/Data` memuat model SwiftData + `LibraryStore` + `DownloadManager`, `Sources/Features` berisi layar per fitur dengan `@Observable` ViewModel, `Sources/DesignSystem` berisi token & komponen. Proyek di-generate XcodeGen (`project.yml`), tidak ada `.xcodeproj` di repo.

**Tech Stack:** Swift 6 / SwiftUI / SwiftData, iOS 17+, XCTest, XcodeGen, Codemagic (macOS M2, unsigned IPA), SideStore.

**Spec:** `docs/superpowers/specs/2026-12-28-komikbox-design.md`

## Global Constraints

- Target iOS 17.0; Swift language mode 5 (hindari error strict concurrency di CI); bundle ID `id.septianadi27.komikbox`; display name `Komik Box`.
- Dependency pihak ketiga hanya **Kingfisher** dan **Alamofire** (package di `project.yml`).
- Semua teks UI bahasa Indonesia; kumpulkan di `Sources/Core/Strings.swift`.
- Tema: `Color(.systemBackground)`/`.secondarySystemBackground`, aksen `Color.accentColor`, ikut `colorScheme` atau override Sistem/Terang/Gelap.
- API default `https://api.shinigami.io/v1`; CDN `https://cdn.shinigami.gg`; tanpa login (tidak ada header Authorization).
- Amplop respons: `{retcode, message, meta{has_next,limit,offset,next_cursor}, data}`; `retcode 0` sukses; `data` boleh `null`.
- URL gambar = `base_url + chapter.path + chapter.data[i]`; kualitas hemat memakai `base_url_low` bila ada.
- Tidak ada `.xcodeproj` di repo (`.gitignore` sudah mengabaikan); `xcodegen generate` di CI.
- Build unsigned: `CODE_SIGNING_ALLOWED=NO`, artifact `KomikBox-unsigned.ipa`; trigger hanya tag `v*` (hemat kuota 250 menit/bulan).
- Commit author/committer: `Septian Adi Pratama <septianadi27@users.noreply.github.com>`.
- Lingkungan penulis: Linux tanpa Swift/Xcode — verifikasi kompilasi hanya lewat build Codemagic.

## Review Focus

1. `data: null` (chapter UUID asal) atau field opsional hilang (`base_url_low`, `chapter_title`, `prev/next_chapter_id`) → decode tidak boleh crash; tampilkan state kosong.
2. Riwayat/bookmark untuk `manga_id`/`chapter_id` yang sama dimasukkan dua kali → `@Attribute(.unique)` + upsert, bukan duplikat.
3. `pageCount == 0` atau `pageIndex` di luar rentang → reader menampilkan state kosong, tidak crash; progress tidak tersimpan dengan index negatif.
4. `next_chapter_id` kosong/`null` saat luncur otomatis di akhir chapter → langsung ke header judul seri, bukan loop ke chapter yang sama.
5. `dims` kosong atau jumlahnya beda dengan `data` → tinggi halaman fallback rasio 2:3 dan lebar layar, tidak ada index out of range.
6. Gambar gagal karena jaringan/timeout/HTTP 4xx/5xx/decode → placeholder menampilkan alasan yang sesuai (bukan pesan generik) dan tombol "Coba lagi" berfungsi; halaman lain tetap bisa dibaca.
7. Koneksi putus lalu kembali saat chapter terbuka → semua gambar berstatus gagal otomatis dimuat ulang tanpa aksi user; halaman yang sudah sukses tidak ikut reload.

---

### Task 1: Scaffold proyek + Ciben build CI

**Files:**
- Create: `project.yml`
- Create: `codemagic.yaml`
- Create: `Sources/App/KomikBoxApp.swift`
- Create: `Sources/App/RootView.swift`
- Create: `Sources/Core/Strings.swift`
- Delete: tidak ada

**Interfaces:**
- Consumes: —
- Produces: target `KomikBox` (app) + target `KomikBoxTests` (unit test bundle), scheme `KomikBox`; workflow `ios-unsigned`; `Strings` enum dengan `static let appName = "Komik Box"`.

- [ ] **Step 1: Tulis `project.yml`** — XcodeGen: name `KomikBox`, options `bundleIdPrefix: id.septianadi27`, deploymentTarget iOS `17.0`, `SWIFT_VERSION: "5.0"`, `GENERATE_INFOPLIST_FILE: YES`, `INFOPLIST_KEY_CFBundleDisplayName: Komik Box`, `INFOPLIST_KEY_UILaunchScreen_Generation: YES`, `TARGETED_DEVICE_FAMILY: "1,2"`, target app `KomikBox` sources `Sources`, target test `KomikBoxTests` sources `Tests/KomikBoxTests` dengan `TEST_HOST` app dan `BUNDLE_LOADER`.
- [ ] **Step 2: Tulis `codemagic.yaml`** — workflow `ios-unsigned`, `instance_type: mac_mini_m2`, `triggering: events: [tag]`, langkah: (a) `command -v xcodegen || brew install xcodegen`, (b) `xcodegen generate`, (c) `xcodebuild archive` ke `App.xcarchive` dengan `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" CODE_SIGN_ENTITLEMENTS="" DEVELOPMENT_TEAM=""`, (d) susun `Payload/` dari `.xcarchive/Products/Applications/*.app`, hapus `_CodeSignature` + `embedded.mobileprovision`, zip jadi `KomikBox-unsigned.ipa`, (e) artifacts `KomikBox-unsigned.ipa`. Langkah test opsional (simulator) di task 2.
- [ ] **Step 3: Tulis app shell** — `KomikBoxApp` (@main, `WindowGroup { RootView() }`), `RootView` TabView 4 tab: Beranda, Jelajah, Cari, Rak dengan ikon SF Symbol (`house`, `square.grid.2x2`, `magnifyingglass`, `books.vertical`), `Strings.appName`.
- [ ] **Step 4: Verifikasi JSON/YAML** — `python3 -c "import yaml; yaml.safe_load(open('project.yml'))"` dan `yaml.safe_load(open('codemagic.yaml'))` harus keluar tanpa error.
- [ ] **Step 5: Commit & push**

```bash
git add project.yml codemagic.yaml Sources/App Sources/Core/Strings.swift
git commit -m "chore: scaffold XcodeGen project and Codemagic unsigned IPA workflow"
git push origin main
```

### Task 2: DTO + decode dari fixture JSON

**Files:**
- Create: `Sources/Core/Models.swift`
- Create: `Sources/Core/APIClient.swift`
- Create: `Sources/Core/ImageURL.swift`
- Create: `Tests/KomikBoxTests/Fixtures/*.json` (manga_list, manga_detail, chapter_list, chapter_detail, taxonomy_genre, reco_home, top)
- Create: `Tests/KomikBoxTests/DecodeTests.swift`
- Create: `Tests/KomikBoxTests/ImageURLTests.swift`

**Interfaces:**
- Consumes: —
- Produces: `struct APIEnvelope<T: Decodable>: Decodable { let retcode: Int; let message: String?; let meta: Meta?; let data: T? }`; `MangaCard`, `MangaDetail`, `ChapterSummary`, `ChapterDetail` (dengan `pages: [PageImage]`), `TaxonomyItem`, `RecommendationList`; `struct Meta { hasNext: Bool?; limit: Int?; offset: Int?; nextCursor: String? }`; `ImageURL.pageURL(base: String, path: String, file: String) -> URL?`; `ImageURL.pages(chapter: ChapterDetail, lowQuality: Bool) -> [PageImage]`.

- [ ] **Step 1: Salin fixture** dari `/home/pjm/lab/hobby/shinigami-api/samples/` ke `Tests/KomikBoxTests/Fixtures/` (manga_list.json, manga_detail.json, chapter_list.json, chapter_detail.json, taxonomy_genre.json, reco_home.json, top.json) — tanpa data rahasia.
- [ ] **Step 2: Tulis test decode** yang memeriksa: `manga_list.json` → `manga_id` `c0f1d049-…`, `title` "Demonic Emperor", `status` 1, `taxonomy` Genre berisi `Action`; `manga_detail.json` → `total_chapters` 956; `chapter_list.json` → `chapter_number` 954, `chapter_id` `5e1e6213-…`; `chapter_detail.json` → `pages.count == 10`, `pages[0].size == [800, 600]`, `path` berisi `manga_c0f1d049-…`; `data` `null` (pakai fixture `chapter_list.json` yang `data` diganti `null`) tidak throw; `reco_home.json` → `mangas.count == 13` (jika berbeda, assert `> 0`).
- [ ] **Step 3: Tulis `Models.swift`** — properti Codable dengan `CodingKeys` snake_case; semua field opsional kecuali yang wajib (`manga_id` di card, `chapter_id` di chapter). `ChapterDetail` men-decode `chapter` → `ChapterContent { path: String?; data: [String]?; dims: [[Int]]? }`; ekspos `pages` terhitung via `ImageURL.pages`.
- [ ] **Step 4: Tulis `ImageURL.swift`** + test: `pageURL(base: "https://cdn.shinigami.gg", path: "/chapter/manga_x/chapter_y/", file: "page-0001.jpg")` → `https://cdn.shinigami.gg/chapter/manga_x/chapter_y/page-0001.jpg`; `pages` memakai `base_url_low` bila `lowQuality && base_url_low != ""`; `dims` kurang → fallback `[0, 0]` → tinggi fallback di reader.
- [ ] **Step 5: Tulis `APIClient.swift`** — actor dengan `baseURL: URL` (default dari `AppSettings`, parameter), `get<T: Decodable>(_ path: String, query: [String: String]) async throws -> APIEnvelope<T>`, `Alamofire.Session` 15 dtk timeout, cek `retcode == 0`, error enum `APIError { network, http(Int), api(retcode, message), decode }`. Endpoint helper: `list(query:)→APIEnvelope<[MangaCard]>`, `detail(id:)→MangaDetail`, `chapters(mangaID:)→[ChapterSummary]` (`limit=2000&sort_by=chapter_number&sort_order=desc`), `chapterDetail(id:)→ChapterDetail`, `taxonomy(type:)→[TaxonomyItem]`, `recommendations()→[RecommendationList]`, `recommendationList(slug:)→RecommendationListDetail`, `top()→APIEnvelope<[MangaCard]>`, `similar(id:)→[MangaCard]`.
- [ ] **Step 6: Verifikasi** — build/test lewat Codemagic (task ini menambah langkah `xcodebuild test -scheme KomikBox -destination 'platform=iOS Simulator,name=iPhone 16'` atau device simulator terbaru yang tersedia; bila simulator tidak ada, skip test dan jalankan `xcodebuild build` saja). Laporkan log build pertama di GitHub/PR.
- [ ] **Step 7: Commit** `feat: add API models, image URL builder, and decode tests`

### Task 3: DesignSystem + RemoteImage (Kingfisher) + kegagalan gambar

**Files:**
- Create: `Sources/DesignSystem/Theme.swift`
- Create: `Sources/DesignSystem/Components.swift`
- Create: `Sources/Core/ImageCacheSetup.swift`
- Create: `Sources/Core/ImageFailure.swift`
- Create: `Sources/Core/NetworkMonitor.swift`
- Test: `Tests/KomikBoxTests/ImageFailureTests.swift`

**Interfaces:**
- Consumes: `Kingfisher` (package di `project.yml`, `import Kingfisher`), `Network` (NWPathMonitor)
- Produces:
  - `enum Spacing { static let s = 8; m = 12; l = 16; xl = 24 }`
  - `struct CoverCard: View { let title: String; let coverURL: URL?; let subtitle: String? }`
  - `struct SectionHeader: View { let title: String; let actionTitle: String?; let action: (() -> Void)? }`
  - `struct FilterChip: View { let title: String; let isOn: Bool; let onTap: () -> Void }`
  - `struct RemoteImage: View { let url: URL? }`
  - `enum ImageCacheSetup { static func configure() }`
  - `enum ImageFailure: Equatable { case offline, timeout, notFound, server(Int), invalid, unknown; var message: String; static func classify(_ error: Error) -> ImageFailure }`
  - `enum ImageState: Equatable { case loading, success, failed(ImageFailure) }`
  - `@Observable final class NetworkMonitor { static let shared: NetworkMonitor; var isConnected: Bool; func start() }` (transisi `false → true` menaikkan `reconnectCount`)

- [ ] **Step 1: Tulis test `ImageFailure.classify`** — `URLError(.notConnectedToInternet)` → `.offline`; `URLError(.timedOut)` → `.timeout`; error dengan status HTTP 404 → `.notFound`; 503 → `.server(503)`; `URLError(.badURL)` → `.invalid`; error lain → `.unknown`. Pesan: `.offline` "Tidak ada koneksi internet", `.timeout` "Waktu habis — server lambat", `.notFound` "Gambar tidak tersedia di server", `.server(let c)` "Server gambar bermasalah (\(c))", `.invalid` "Alamat gambar tidak valid", `.unknown` "Gambar gagal dimuat".
- [ ] **Step 2: Implement `ImageFailure` + klasiifikasi** — mapping error Kingfisher (`KingfisherError.responseError(.invalidStatusCode(let code))` → 404 `.notFound`, 500... → `.server(code)`), `URLError` → offline/timeout, `KingfisherError.responseError(.dataRejectedOrResponseFailed)` → `.unknown`, decode gagal → `.invalid`. Test lulus.
- [ ] **Step 3: Implement `NetworkMonitor`** — `NWPathMonitor(queue: .global(qos: .utility))`; update `isConnected` di `@MainActor`; simpan `private var lastConnected: Bool?`; saat `false → true` naikkan `reconnectCount` (dipakai view untuk auto-retry); `start()` idempoten; dipanggil di `KomikBoxApp.init()`.
- [ ] **Step 4: Implement `ImageCacheSetup`** — `ImageCache.default.memoryStorage.config.totalCostLimit = 200 * 1024 * 1024` (200 MB), `diskStorage.config.sizeLimit = 1024 * 1024 * 1024` (1 GB), `diskStorage.config.expiration = .days(14)`; dipanggil sekali di `KomikBoxApp.init()`.
- [ ] **Step 5: Implement `RemoteImage`** — `KFImage(url)` + `.fade(duration: 0.15)` + `.cacheOriginalImage()`; state lokal: sukses → gambar, gagal → placeholder abu-abu + ikon + `failure.message` (kecil) + tap untuk "Coba lagi" (naikkan `attempt`, `.id(attempt)` memaksa reload setelah `ImageCache.default.removeImage(forKey:)`); `url == nil` → `.invalid`; observasi `NetworkMonitor.shared.reconnectCount` → naikkan `attempt` otomatis saat koneksi kembali. `CoverCard` memakai `RemoteImage` dengan `aspectRatio(2/3)` dan sudut 14 pt.
- [ ] **Step 6: Implement `Theme.swift`** + `Components.swift` — cover 2:3, grid adapter `columns(for width: CGFloat) -> [GridItem]` (2 kolom bila width < 700, 4 kolom selainnya), warna `Color(.systemBackground)`/`.secondarySystemBackground`, tipografi sesuai spec §9.
- [ ] **Step 7: Verifikasi** — `xcodebuild build` + test di Codemagic hijau (SPM Kingfisher ter-resolve, tidak ada warning concurrency baru).
- [ ] **Step 8: Commit** `feat: add design system, Kingfisher image setup, network monitor, and image failure reasons`

### Task 4: Beranda

**Files:**
- Create: `Sources/Features/Home/HomeView.swift`
- Create: `Sources/Features/Home/HomeViewModel.swift`
- Modify: `Sources/App/RootView.swift` (pakai `HomeView` di tab Beranda)

**Interfaces:**
- Consumes: `APIClient` (Task 2), `CoverCard`, `SectionHeader`, `RemoteImage` (Task 3), `AppSettings` (Task 7)
- Produces: `@Observable final class HomeViewModel` dengan `var recommendations: [MangaCard]`, `var top: [MangaCard]`, `var rankPeriod: RankPeriod` (enum `daily|weekly|allTime` → query `period`), `func load() async`, `func loadTop(period:) async`; `struct HomeView: View`.

- [ ] **Step 1: Tulis `HomeViewModel`** — `load()` memanggil `recommendationList(slug:"home")` (ambil `mangas`) + `top()`; state `isLoading`, `errorMessage`, `offline`; `MangaSnapshot` cache (Task 6) dipakai bila error.
- [ ] **Step 2: Tulis `HomeView`** — ScrollView dengan section: "Lanjutkan" (placeholder dulu, diisi Task 6), "Update" (placeholder), "Rekomendasi" (horizontal `CoverCard`), "Populer" (grid 2 kolom), picker segmen "Rank" Harian/Mingguan/All Time di atas daftar populer, tarik-untuk-refresh, state kosong/error.
- [ ] **Step 3: Verifikasi** — build Codemagic; di perangkat/simulator, Beranda memuat data nyata dari API (bukan placeholder).
- [ ] **Step 4: Commit** `feat: add home screen with recommendations, popularity, and rank tabs`

### Task 5: Jelajah (filter lengkap)

**Files:**
- Create: `Sources/Features/Browse/BrowseView.swift`
- Create: `Sources/Features/Browse/BrowseViewModel.swift`
- Create: `Sources/Features/Browse/FilterSheet.swift`
- Test: `Tests/KomikBoxTests/BrowseQueryTests.swift`

**Interfaces:**
- Consumes: `APIClient.list(query:)`, `taxonomy(type:)`
- Produces: `struct BrowseQuery: Equatable { var q: String?; var format: String?; var status: String?; var type: String?; var genres: [String]; var themes: [String]; var subformats: [String]; var minChapters: Int?; var author: String?; var artist: String?; var sort: String; var order: String; func params(offset: Int, limit: Int) -> [String: String] }`; `@Observable BrowseViewModel` dengan `func loadFirst() async`, `func loadMore() async`, `var query: BrowseQuery`.

- [ ] **Step 1: Test `BrowseQuery.params`** — `q:"emperor"`, `genre:"action,romance"`, `theme:"harem"`, `subformat:"long-strip"`, `format:"manhwa"`, `status:"ongoing"`, `type:"project"`, `min:"50"`, `author`, `artist`, `sort:"popularity"`, `sort_order:"desc"`, `limit:"24"`, `offset:"0"`; `status:nil` tidak disertakan; `type` hanya project/mirror.
- [ ] **Step 2: Implement `BrowseQuery` + test lulus (logika murni, bisa ditulis tanpa UI).**
- [ ] **Step 3: Implement `BrowseViewModel`** — load pertama limit 24 offset 0, `loadMore` memakai `meta.has_next` + offset += 24, simpan total; error → snapshot terakhir + offline.
- [ ] **Step 4: Implement `BrowseView`** — grid cover 2/4 kolom, toolbar tombol "Filter", sheet `FilterSheet` (segmen format/status/urutan; chip genre/tema/subformat dari `taxonomy`; field minimal chapter 10/50/100/200; field author/artist; tombol Reset & Terapkan), paging saat scroll mendekati bawah.
- [ ] **Step 5: Verifikasi** — build CI; filter genre+status di perangkat menyaring hasil; "Muat lebih" menambah 24 item.
- [ ] **Step 6: Commit** `feat: add browse screen with full filters and paging`

### Task 6: Cari

**Files:**
- Create: `Sources/Features/Search/SearchView.swift`
- Create: `Sources/Features/Search/SearchViewModel.swift`

**Interfaces:**
- Consumes: `APIClient.list(query:)`, `SearchHistory` (Task 5 data), `APIClient.top()` untuk saran
- Produces: `enum SearchField: String { case title, author, artist }`; `@Observable SearchViewModel` dengan `var field: SearchField`, `func search(_ text: String) async`, `func loadSuggestions() async`.

- [ ] **Step 1: `SearchViewModel`** — debounce 300 ms di View; mode Judul → `q`, Author → `author`, Artist → `artist`; simpan query ke `SearchHistory` saat Enter / pilih hasil; saran = 10 judul dari `top()`.
- [ ] **Step 2: `SearchView`** — searchable field + picker mode, sebelum mengetik tampil riwayat (chips, bisa hapus) dan "Saran" grid; hasil = grid CoverCard, empty state "Tidak ada hasil".
- [ ] **Step 3: Verifikasi** — build CI; cari "emperor" menampilkan Demonic Emperor; cari author "Ye Xiao" menampilkan hasil.
- [ ] **Step 4: Commit** `feat: add search screen with title, author, artist modes`

### Task 7: SwiftData store + Bookmark + Riwayat + Lanjutkan/Update

**Files:**
- Create: `Sources/App/AppSettings.swift` (enum `ThemeMode`, `DownloadQuality`, `ReadingStatus`, `ReaderMode`, `ScrollSpeed`; `@Observable AppSettings` dengan @AppStorage-backed properties; baseURL; `defaultBaseURL = "https://api.shinigami.io/v1"`)
- Create: `Sources/Data/LibraryModels.swift`
- Create: `Sources/Data/LibraryStore.swift`
- Create: `Sources/Features/Detail/SeriesDetailView.swift`
- Create: `Sources/Features/Detail/SeriesDetailViewModel.swift`
- Create: `Sources/Features/Library/LibraryView.swift`
- Create: `Sources/Features/Library/LibraryViewModel.swift`
- Test: `Tests/KomikBoxTests/LibraryLogicTests.swift`

**Interfaces:**
- Consumes: `MangaCard`, `MangaDetail`, `ChapterSummary`
- Produces: `@Model final class Bookmark`, `@Model final class ChapterProgress`, `@Model final class SearchHistory`, `@Model final class MangaSnapshot` (sesuai spec §8.1); `enum ReadingStatus: String, Codable, CaseIterable { reading, readLater, completed, drop }`; `final class LibraryStore` dengan `func upsertBookmark(manga: MangaCard, status: ReadingStatus)`, `func setStatus(mangaID: String, status: ReadingStatus)`, `func removeBookmark(mangaID: String)`, `func recordProgress(chapterID: String, mangaID: String, chapterNumber: Int, pageIndex: Int, pageOffset: Double, pageCount: Int)`, `func markCompleted(chapterID: String)`, `func continueItems() -> [ContinueItem]`, `func updateItems(bookmarks: [Bookmark]) -> [Bookmark]`, `func markSeen(mangaID: String)`, `func badgeCount() -> Int`; `struct ContinueItem { let mangaID: String; let title: String; let coverURL: URL?; let chapterID: String; let chapterNumber: Int; let pageIndex: Int; let pageOffset: Double; let pageCount: Int }`.

- [ ] **Step 1: Test logika murni** — `LibraryStore.isCompleted(pageIndex: Int, pageCount: Int) -> Bool` true hanya `pageCount > 0 && pageIndex == pageCount - 1`; `badgeCount` menghitung bookmark `latest > seen` dengan `seen == nil` dianggap 0; `continueItems` mengabaikan manga dengan chapter terakhir sudah `isCompleted` dan tidak ada chapter sesudahnya; `markCompleted` tidak mengembalikan `isCompleted` ke false setelah dipanggil sekali.
- [ ] **Step 2: Implement `LibraryModels.swift` + `LibraryStore`** — `ModelContainer` dibuat di `KomikBoxApp` (`enum Schema` daftar model), `LibraryStore` menerima `ModelContext`; upsert memakai `FetchDescriptor` predikat `mangaID ==`, update field bukan insert baru.
- [ ] **Step 3: Implement `AppSettings`** — `@AppStorage` untuk `themeMode` (`system`), `readerMode` (`auto` — deteksi dims), `pageWidth` (`fit`), `scrollSpeed` (`normal`), `autoNext` (`true`), `autoNextDelay` (`3`), `downloadQuality` (`normal`), `baseURL` (default), bool `hasOnboarded`.
- [ ] **Step 4: Implement `SeriesDetailView`** — cover, judul, alt title, status, tahun, chips genre/tema, baris statistik (rating, views, rank), sinopsis + "Selengkapnya", tombol "Lanjutkan / Mulai baca", tombol "Bookmark" (sheet pilih 4 status via `LibraryStore`), rail "Komik Serupa" (`APIClient.similar`), daftar chapter (LazyVStack; `searchable` bila > 300) dengan tombol unduh per baris (Task 9), status selesai/progress dari `ChapterProgress`; buka Detail menandai `markSeen`.
- [ ] **Step 5: Implement `LibraryView`** — segmented "Bookmark | Unduhan | Riwayat"; Bookmark: filter 4 status + urut, baris dengan cover, judul, "Ch. 123 · hal 4/12", swipe hapus; Riwayat: daftar chapter terakhir + hapus; Unduhan: placeholder dulu (diisi Task 9).
- [ ] **Step 6: Sambungkan Beranda** — section "Lanjutkan" dan "Update" kini memakai `LibraryStore.continueItems()` / `updateItems(bookmarks:)` + refresh `detail` per bookmark (maks 4 paralel) saat app aktif; badge tab Rak = `badgeCount()`.
- [ ] **Step 7: Verifikasi** — build CI; setelah menutup app, bookmark + posisi halaman masih ada; badge muncul untuk seri yang punya chapter baru.
- [ ] **Step 8: Commit** `feat: add local library store, bookmarks, history, detail screen, and continue shelf`

### Task 8: Reader 3 mode + auto-scroll + infinity chapter + pengaturan baca

**Files:**
- Create: `Sources/Features/Reader/ReaderView.swift`
- Create: `Sources/Features/Reader/ReaderViewModel.swift`
- Create: `Sources/Features/Reader/ReaderSettingsSheet.swift`
- Test: `Tests/KomikBoxTests/ReaderLogicTests.swift`

**Interfaces:**
- Consumes: `APIClient.chapterDetail(id:)`, `ImageURL.pages(chapter:lowQuality:)`, `LibraryStore.recordProgress/markCompleted`, `AppSettings`
- Produces: `enum ReaderMode { case scroll, paged, spread }`; `func defaultMode(pages: [PageImage], format: String?, preference: ReaderMode?) -> ReaderMode`; `@Observable ReaderViewModel` dengan `var chapter: ChapterDetail?`, `var pages: [PageImage]`, `var pageStates: [URL: ImageState]`, `func load(chapterID: String) async`, `func onPageVisible(_ index: Int, offset: Double)`, `func imageSucceeded(_ url: URL)`, `func imageFailed(_ url: URL, error: Error)`, `func retryFailedImages()`, `func nextChapter() async`, `func prevChapter() async`.

- [ ] **Step 1: Test logika murni** — `defaultMode`: `dims[0]=[800,10000]` → `.scroll`; `[1024,1536]` → `.paged`; format `manhwa`/`manhua` + preference `.auto` → `.scroll`; preference eksplisit selalu menang; `pageIndex` clamp ke `0...(pageCount-1)`; `onPageVisible` terakhir menandai selesai; `nextChapterID()` null saat chapter terakhir; `imageFailed(url, URLError(.notConnectedToInternet))` → `pageStates[url] == .failed(.offline)`; `retryFailedImages()` hanya mengembalikan halaman berstatus `.failed` ke `.loading` dan menaikkan `attempt` halaman itu (halaman `.success` tidak berubah).
- [ ] **Step 2: Implement `ReaderViewModel`** — `load` memanggil `chapterDetail`, `ImageURL.pages` (pakai `downloadQuality` + file lokal bila ada, Task 9), simpan `pageIndex`/`pageOffset` debounce 0,5 dtk ke `LibraryStore`, siapkan chapter sebelum/sesudah (id dari `prev_chapter_id`/`next_chapter_id`); `pageStates` diinisialisasi `.loading`; `imageSucceeded/imageFailed` memakai `ImageFailure.classify`; `retryFailedImages()` menghapus cache Kingfisher untuk URL gagal (`ImageCache.default.removeImage(forKey: url.absoluteString)`) lalu set `.loading`.
- [ ] **Step 3: Implement `ReaderView`** — mode Gulir: `ScrollView` + `LazyVStack` gambar tinggi sesuai rasio (fallback 2:3); mode Per halaman: `ScrollView(.horizontal).scrollTargetBehavior(.paging)` satu halaman per layar (lebar "Pas layar" = `.fit`, "Lebar" = `.fill` lebar layar); mode Dua halaman: HStack dua halaman saat landscape lebar ≥ 700 pt. Tap tengah toggle chrome (judul chapter, stepper "Hal x/y", prev/next, tutup); swipe kiri di halaman terakhir / next = chapter berikutnya; swipe kanan di halaman pertama = sebelumnya. Auto-scroll: timer 60 Hz sesuai `scrollSpeed` (Lambat 20 pt/dtk, Normal 40, Cepat 80, Kilat 160) memakai `TimelineView`; berhenti di akhir; lanjut otomatis bila `autoNext` → tunggu `autoNextDelay` (Instan 0, 3, 5) → chapter berikutnya; tidak ada chapter berikutnya → buka `SeriesDetailView` (header judul seri).
- [ ] **Step 3b: Tampilkan fallback gambar per halaman** — tiap halaman memakai `PageImageView(page:state:attempt:onRetry:)`; `.loading` → placeholder berukuran rasio halaman (`dims`, fallback 2:3, min tinggi 240 pt) dengan `ProgressView`; `.success` → gambar; `.failed(failure)` → placeholder yang sama dengan ikon `exclamationmark.triangle`, teks `failure.message` (mis. "Tidak ada koneksi internet"), dan tombol "Coba lagi" (memanggil `retryFailedImages()` atau retry halaman itu). Placeholder tidak mengubah posisi scroll (tinggi sama dengan rasio) dan reader tetap bisa lanjut. Hook `NetworkMonitor.shared.reconnectCount` (`.onChange`) → `vm.retryFailedImages()` otomatis saat koneksi kembali.
- [ ] **Step 4: Implement `ReaderSettingsSheet`** — MODE BACA (Gulir/Per halaman/Dua halaman), LEBAR HALAMAN (Pas layar/Lebar), KECEPATAN AUTOSCROLL (Lambat/Normal/Cepat/Kilat), LANJUT OTOMATIS (toggle Infinity + jeda Instan/3 dtk/5 dtk), tombol "Daftar Chapter" → sheet daftar chapter (bisa lompat).
- [ ] **Step 5: Verifikasi** — build CI; di perangkat: baca webtoon (Gulir) dan manga (Per halaman), auto-scroll jalan, chapter terakhir tidak crash, posisi kembali saat dibuka ulang; airplane mode → placeholder menampilkan "Tidak ada koneksi internet"; matikan airplane mode → gambar termuat otomatis tanpa tap.
- [ ] **Step 6: Commit** `feat: add reader with three modes, autoscroll, and auto-next chapter`

### Task 9: Unduhan chapter + baca offline

**Files:**
- Create: `Sources/Data/DownloadManager.swift`
- Modify: `Sources/Features/Library/LibraryView.swift` (segmen Unduhan)
- Modify: `Sources/Features/Detail/SeriesDetailView.swift` (tombol unduh per chapter)
- Modify: `Sources/Features/Reader/ReaderViewModel.swift` (baca file lokal)
- Test: `Tests/KomikBoxTests/DownloadLogicTests.swift`

**Interfaces:**
- Consumes: `APIClient.chapterDetail`, `ImageURL.pages`, `DownloadedChapter` (SwiftData), `AppSettings.downloadQuality`
- Produces: `@Model final class DownloadedChapter` (spec §8.1 + `chapterListOrder`), `@Observable DownloadManager` dengan `func enqueue(mangaID: String, chapter: ChapterSummary, chapterOrder: [Int])`, `func cancel(chapterID: String)`, `func delete(chapterID: String)`, `func deleteAll()`, `var progress: [String: Double]`, `func localURL(for chapterID: String, pageIndex: Int) -> URL?`, `func totalBytes() -> Int64`.

- [ ] **Step 1: Test logika murni** — path file `Application Support/Downloads/<mangaID>/<chapterID>/page-0001.jpg`; `chapterOrder` tersimpan; `totalBytes` menjumlah `byteSize`; chapter state `failed` bisa di-enqueue ulang; `localURL` nil bila file tidak ada.
- [ ] **Step 2: Implement `DownloadManager`** — antrean `[chapterID]`, maks 2 seri paralel, unduh berurutan per chapter, tulis file + manifest JSON (`pageCount`, `quality`, `byteSize`, `chapterNumber`, `mangaID`, `order`), update `DownloadedChapter.state`, gagal → `.failed`, cancel → hapus file parsial. Saat app start, chapter `.downloading` direset ke `.queued`.
- [ ] **Step 3: UI** — Detail: tombol unduh per baris chapter (ikon `arrow.down.circle` → progress → `checkmark.circle`); Rak → Unduhan: total pemakaian, daftar per seri, swipe hapus, "Hapus semua unduhan"; Reader memilih file lokal lebih dulu (`localURL`), lalu jaringan.
- [ ] **Step 4: Verifikasi** — build CI; unduh 1 chapter → airplane mode → chapter tetap terbaca; hapus unduhan → file hilang, ukuran berkurang.
- [ ] **Step 5: Commit** `feat: add chapter downloads and offline reading`

### Task 10: Pengaturan, onboarding, tema, offline banner, polish

**Files:**
- Create: `Sources/Features/Settings/SettingsView.swift`
- Create: `Sources/App/OnboardingView.swift`
- Create: `Sources/DesignSystem/OfflineBanner.swift`
- Modify: `Sources/App/RootView.swift` (onboarding gate, badge, gear Beranda)
- Modify: `Sources/Core/APIClient.swift` (snapshot cache `MangaSnapshot` saat sukses/error)

**Interfaces:**
- Consumes: `AppSettings`, `DownloadManager`, `LibraryStore`, Kingfisher `ImageCache`
- Produces: `SettingsView` satu halaman 6 section (Baca, Unduhan, Tampilan, Sumber, Penyimpanan, Tentang) sesuai spec §8.2; `OnboardingView` dengan flag `hasOnboarded`.

- [ ] **Step 1: `SettingsView`** — section Baca (mode default, lebar, kecepatan, auto-next + jeda), Unduhan (kualitas, pemakaian, hapus semua), Tampilan (Sistem/Terang/Gelap), Sumber (base URL Form field + validasi https + reset), Penyimpanan (hapus semua cache gambar + ukuran), Tentang (versi dari `CFBundleShortVersionString`, "Lisensi MIT").
- [ ] **Step 2: `OnboardingView`** — 1 layar: judul, 3 poin singkat (katalog publik, baca offline, bookmark lokal), tombol "Mulai" → `hasOnboarded = true`.
- [ ] **Step 3: Tema** — `.preferredColorScheme(settings.themeMode.colorScheme)` di `RootView`.
- [ ] **Step 4: Offline** — `APIClient` menyimpan `MangaSnapshot` (key `home`, `browse:<query hash>`) sukses terakhir; saat `APIError.network` dan snapshot ada → tampilkan data snapshot + `OfflineBanner` + tombol "Coba lagi".
- [ ] **Step 5: Polish** — VoiceOver label cover, tombol ≥ 44 pt, Dynamic Type, hapus string hardcode (semua lewat `Strings`).
- [ ] **Step 6: Verifikasi** — build CI; UAT manual di perangkat untuk 4 tab, pengaturan, onboarding, airplane mode.
- [ ] **Step 7: Commit** `feat: add settings, onboarding, theme, and offline fallbacks`

### Task 11: Rilis & SideStore

**Files:**
- Modify: `README.md` (status, cara build, cara pasang)
- Create: `docs/RELEASE.md` (langkah rilis)

**Interfaces:**
- Consumes: semua task sebelumnya
- Produces: tag `v1.0.0`; artifact `KomikBox-unsigned.ipa`

- [ ] **Step 1: Update README** — bagian "Build & pasang" (hubungkan Codemagic → pilih repo → workflow `ios-unsigned`; tag `v1.0.0` memicu build; unduh artifact → SideStore → My Apps → +).
- [ ] **Step 2: Tag & push**

```bash
git tag -a v1.0.0 -m "Komik Box 1.0.0"
git push origin v1.0.0
```

- [ ] **Step 3: Verifikasi** — build Codemagic sukses, artifact `KomikBox-unsigned.ipa` ada; SideStore memasang di iPhone; buka Beranda dan baca 1 chapter.
- [ ] **Step 4: Commit** `docs: document build and release steps`

---

## Catatan eksekusi

- Urutan wajib: Task 1 → Task 2 → Task 3 → (Task 7 sebelum Task 4? tidak — Home memakai placeholder Lanjutkan; Task 7 menyambungkan). Task 4–6 bisa dikerjakan setelah Task 3; Task 7–10 setelah Task 6.
- Setiap task berakhir dengan build CI hijau atau catatan eksplisit bila verifikasi hanya bisa dilakukan di perangkat.
- Bila build CI pertama gagal karena nama simulator tidak tersedia, pakai `xcrun simctl list devices available` untuk memilih device iPhone dan perbarui yaml (satu baris).
