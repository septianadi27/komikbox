import SwiftUI
import SwiftData

struct ReaderSettingsSheet: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var s = settings

        NavigationStack {
            Form {
                Section("Kecepatan autoscroll") {
                    HStack(spacing: Spacing.s) {
                        PIcon(icon: Ph.gauge, color: AppColor.textSecondary, size: 14)
                        Slider(value: $s.autoScrollSpeed, in: 15...240, step: 5)
                        Text("\(Int(s.autoScrollSpeed)) pt/dtk")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 64, alignment: .trailing)
                    }
                }

                Section("Membaca") {
                    Toggle(isOn: $s.alwaysAwake) {
                        Label { Text("Layar selalu menyala") } icon: { PIcon(icon: Ph.lightning, size: 16) }
                    }
                    if s.alwaysAwake {
                        Picker("Batas waktu menyala", selection: $s.alwaysAwakeMinutes) {
                            ForEach(AwakeTimeout.allCases) { item in
                                Text(item.label).tag(item.rawValue)
                            }
                        }
                        Text("Dihitung sejak reader dibuka. Setelah batas tercapai layar boleh padam, auto-scroll dijeda, dan ada getaran.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Toggle(isOn: $s.tapToScroll) {
                        Label { Text("Tap untuk turun 1 layar") } icon: { PIcon(icon: Ph.caretDown, weight: .bold, size: 16) }
                    }
                    Text("Saat aktif, ketuk layar untuk menggulir turun satu layar; ketuk dua kali untuk menyembunyikan kontrol.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Lanjut otomatis") {
                    Toggle(isOn: $s.autoNext) {
                        Label { Text("Infinity Chapter") } icon: { PIcon(icon: Ph.infinity, size: 16) }
                    }
                    Picker("Jeda sebelum lanjut", selection: $s.autoNextDelay) {
                        Text("Instan").tag(0)
                        Text("3 dtk").tag(3)
                        Text("5 dtk").tag(5)
                    }
                    Text("Setelah chapter ini, lanjut sendiri ke chapter berikutnya.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Tampilan baca") {
                    Picker("Latar baca", selection: $s.readingBackground) {
                        ForEach(ReadingBackground.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                }
            }
            .navigationTitle("Pengaturan baca")
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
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
    @Query(sort: \ChapterProgress.updatedAt, order: .reverse) private var progressList: [ChapterProgress]
    @State private var chapters: [ChapterSummary] = []
    @State private var query = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var completedIDs: Set<String> {
        Set(progressList.filter { $0.isCompleted }.map { $0.chapterID })
    }

    private var readIDs: Set<String> {
        Set(progressList.map { $0.chapterID })
    }

    private var filtered: [ChapterSummary] {
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return chapters }
        return chapters.filter { Formatters.chapter($0.chapterNumber).contains(key) || ($0.chapterTitle ?? "").localizedCaseInsensitiveContains(key) }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { chapter in
                Button {
                    onSelect(chapter.chapterID)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Text("Chapter \(Formatters.chapter(chapter.chapterNumber))")
                            .font(.subheadline.weight(chapter.chapterID == currentChapterID ? .bold : .regular))
                            .foregroundStyle(AppColor.textPrimary)
                        if completedIDs.contains(chapter.chapterID) {
                            Text("Dibaca")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(AppColor.surface))
                                .foregroundStyle(.secondary)
                        } else if readIDs.contains(chapter.chapterID) {
                            Text("Sebagian")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if chapter.chapterID == currentChapterID {
                            PIcon(icon: Ph.check, weight: .bold, color: AppColor.accent, size: 16)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cari chapter...")
            .navigationTitle("\(chapters.count) chapter")
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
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
