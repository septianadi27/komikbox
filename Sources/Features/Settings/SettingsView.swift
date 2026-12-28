import SwiftUI
import PhosphorSwift
import Kingfisher

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.dismiss) private var dismiss

    @State private var baseURLText: String = ""
    @State private var baseURLMessage: String?
    @State private var cacheCleared = false
    @State private var cacheSize: UInt = 0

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
        }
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
