import SwiftUI
import PhosphorSwift
import Kingfisher
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.dismiss) private var dismiss

    @State private var baseURLText: String = ""
    @State private var baseURLMessage: String?
    @State private var cacheCleared = false
    @State private var cacheSize: UInt = 0
    @State private var backupDocument: BackupFileDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var backupMessage: String?

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    var body: some View {
        @Bindable var s = settings

        NavigationStack {
            Form {
                Section("Baca") {
                    Picker("Kualitas gambar (baca & unduh)", selection: $s.downloadQuality) {
                        ForEach(DownloadQuality.allCases) { quality in
                            Text(quality.label).tag(quality)
                        }
                    }
                    Picker("Mode baca", selection: $s.readerMode) {
                        ForEach(ReaderModePreference.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    Picker("Lebar halaman", selection: $s.pageWidth) {
                        ForEach(PageWidth.allCases) { width in
                            Text(width.label).tag(width)
                        }
                    }
                    Picker("Latar baca", selection: $s.readingBackground) {
                        ForEach(ReadingBackground.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    Picker("Arah baca", selection: $s.readingDirection) {
                        ForEach(ReadingDirection.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    Toggle("Cubit untuk zoom", isOn: $s.pinchZoom)
                    Picker("Kecepatan autoscroll", selection: $s.scrollSpeed) {
                        ForEach(ScrollSpeed.allCases) { speed in
                            Text(speed.label).tag(speed)
                        }
                    }
                    Toggle("Lanjut otomatis (Infinity Chapter)", isOn: $s.autoNext)
                    Picker("Jeda sebelum lanjut", selection: $s.autoNextDelay) {
                        Text("Instan").tag(0)
                        Text("3 detik").tag(3)
                        Text("5 detik").tag(5)
                    }
                    Text("Format Manhwa/Manhua default Gulir.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Unduhan") {
                    HStack {
                        Text("Pemakaian")
                        Spacer()
                        Text(Formatters.bytes(downloads.totalBytes()))
                            .foregroundStyle(.secondary)
                    }
                    Button(role: .destructive) {
                        downloads.deleteAll()
                    } label: {
                        IconLabel(title: "Hapus semua unduhan", icon: Ph.trash)
                    }
                }

                Section("Tampilan") {
                    Picker("Tema", selection: $s.themeMode) {
                        ForEach(ThemeMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Sumber") {
                    TextField(AppSettings.defaultBaseURL, text: $baseURLText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button("Simpan base URL") { saveBaseURL() }
                    Button("Reset ke default") { resetBaseURL() }
                    if let baseURLMessage {
                        Text(baseURLMessage)
                            .font(.caption)
                            .foregroundStyle(baseURLMessage.hasPrefix("Tersimpan") ? Color.secondary : Color.red)
                    }
                    Text("Sumber lain didukung selama format respons sama; fitur yang field-nya tidak ada akan dinonaktifkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Penyimpanan") {
                    HStack {
                        Text("Cache gambar")
                        Spacer()
                        Text(Formatters.bytes(Int64(cacheSize)))
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        ImageCache.default.clearMemoryCache()
                        ImageCache.default.clearDiskCache(completion: nil)
                        cacheSize = 0
                        cacheCleared = true
                    } label: {
                        Label { Text(cacheCleared ? "Cache dihapus" : "Hapus semua cache gambar") } icon: { PIcon(icon: Ph.broom, size: 16) }
                    }
                }

                Section("Cadangan") {
                    Button {
                        exportBackup()
                    } label: {
                        IconLabel(title: "Cadangkan rak ke berkas", icon: Ph.downloadSimple)
                    }
                    Button {
                        showImporter = true
                    } label: {
                        IconLabel(title: "Pulihkan dari berkas", icon: Ph.uploadSimple)
                    }
                    if let backupMessage {
                        Text(backupMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("Bookmark dan riwayat baca disimpan sebagai JSON. Unduhan tidak ikut dicadangkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Tentang") {
                    HStack {
                        Text("Versi")
                        Spacer()
                        Text(appVersion)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Lisensi")
                        Spacer()
                        Text("MIT")
                            .foregroundStyle(.secondary)
                    }
                    Text(Strings.appName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Pengaturan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Common.done) { dismiss() }
                }
            }
            .onAppear {
                baseURLText = settings.baseURLString
            }
            .task {
                cacheSize = (try? await ImageCache.default.diskStorageSize) ?? 0
            }
            .fileExporter(
                isPresented: $showExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: "komikbox-backup"
            ) { result in
                if case .success = result {
                    backupMessage = "Cadangan disimpan."
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        backupMessage = store.importBackupData(data) ? "Cadangan dipulihkan." : "Berkas cadangan tidak valid."
                    } else {
                        backupMessage = "Gagal membaca berkas."
                    }
                }
            }
        }
    }

    private func exportBackup() {
        guard let data = store.exportBackupData() else {
            backupMessage = "Tidak ada data untuk dicadangkan."
            return
        }
        backupDocument = BackupFileDocument(data: data)
        showExporter = true
    }

    private func saveBaseURL() {
        let trimmed = baseURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme == "https", url.host != nil else {
            baseURLMessage = "Base URL harus URL https yang valid."
            return
        }
        settings.baseURLString = trimmed
        downloads.configure(baseURL: url)
        baseURLMessage = "Tersimpan."
    }

    private func resetBaseURL() {
        baseURLText = AppSettings.defaultBaseURL
        settings.baseURLString = AppSettings.defaultBaseURL
        if let url = URL(string: AppSettings.defaultBaseURL) {
            downloads.configure(baseURL: url)
        }
        baseURLMessage = "Tersimpan (default)."
    }
}


struct BackupFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
