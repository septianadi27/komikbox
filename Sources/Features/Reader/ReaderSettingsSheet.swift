import SwiftUI
import PhosphorSwift

struct ReaderSettingsSheet: View {
    var format: String? = nil

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    private var isLockedToScroll: Bool {
        let fmt = (format ?? "").lowercased()
        return fmt.contains("manhwa") || fmt.contains("manhua")
    }

    var body: some View {
        @Bindable var s = settings

        NavigationStack {
            Form {
                Section("Mode baca") {
                    Picker("Mode baca", selection: $s.readerMode) {
                        ForEach(ReaderModePreference.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isLockedToScroll)
                    if isLockedToScroll {
                        Label { Text("Komik format Manhwa/Manhua hanya bisa dibaca mode Gulir.") } icon: { PIcon(icon: Ph.lockSimple, size: 14) }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Format Manhwa/Manhua default Gulir.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Lebar halaman") {
                    Picker("Lebar halaman", selection: $s.pageWidth) {
                        ForEach(PageWidth.allCases) { width in
                            Text(width.label).tag(width)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("Pas layar: halaman muat di layar. Lebar: mengisi lebar layar.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Kecepatan autoscroll") {
                    Picker("Kecepatan", selection: $s.scrollSpeed) {
                        ForEach(ScrollSpeed.allCases) { speed in
                            Text(speed.label).tag(speed)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Lanjut otomatis") {
                    Toggle("Infinity Chapter", isOn: $s.autoNext)
                    Picker("Jeda sebelum lanjut", selection: $s.autoNextDelay) {
                        Text("Instan").tag(0)
                        Text("3 dtk").tag(3)
                        Text("5 dtk").tag(5)
                    }
                    Text("Setelah chapter ini, lanjut sendiri ke chapter berikutnya.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Pengaturan baca")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Common.done) { dismiss() }
                }
            }
        }
    }
}

struct ReaderChapterListSheet: View {
    let mangaID: String
    let currentChapterID: String
    let onSelect: (String) -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var chapters: [ChapterSummary] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List(chapters) { chapter in
                Button {
                    onSelect(chapter.chapterID)
                    dismiss()
                } label: {
                    HStack {
                        Text("Chapter \(chapter.chapterNumber)")
                            .font(.subheadline.weight(chapter.chapterID == currentChapterID ? .bold : .regular))
                        Spacer()
                        if chapter.chapterID == currentChapterID {
                            PIcon(icon: Ph.check, weight: .bold, color: AppColor.textSecondary, size: 16)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Daftar Chapter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Common.done) { dismiss() }
                }
            }
            .overlay {
                if isLoading { ProgressView() }
                if let errorMessage, chapters.isEmpty {
                    MessageView(icon: Ph.warning, title: "Gagal memuat daftar", message: errorMessage)
                }
            }
            .task {
                isLoading = true
                do {
                    chapters = try await APIClient(baseURL: settings.apiBaseURL).chapters(mangaID: mangaID)
                } catch {
                    errorMessage = (error as? APIError)?.errorDescription ?? "Gagal memuat daftar chapter"
                }
                isLoading = false
            }
        }
    }
}
