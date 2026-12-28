import SwiftUI
import SwiftData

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
                Section {
                    HStack(spacing: 8) {
                        ForEach(ReaderModePreference.allCases) { mode in
                            modeCard(mode, settings: s)
                        }
                    }
                    if isLockedToScroll {
                        Label { Text("Komik format Manhwa/Manhua hanya bisa dibaca mode Gulir.") } icon: { PIcon(icon: Ph.lockSimple, size: 14) }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Format Manhwa/Manhua default Gulir.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Mode baca")
                }

                Section("Lebar halaman") {
                    Picker("Lebar halaman", selection: $s.pageWidth) {
                        ForEach(PageWidth.allCases) { width in
                            Text(width.label).tag(width)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Kecepatan autoscroll") {
                    HStack(spacing: 8) {
                        ForEach(ScrollSpeed.allCases) { speed in
                            FilterChip(title: speed.label, isOn: s.scrollSpeed == speed) {
                                s.scrollSpeed = speed
                            }
                        }
                    }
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
                    Picker("Arah baca", selection: $s.readingDirection) {
                        ForEach(ReadingDirection.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    Toggle(isOn: $s.pinchZoom) {
                        Label { Text("Cubit untuk zoom") } icon: { PIcon(icon: Ph.magnifyingGlassPlus, size: 16) }
                    }
                    Text("Arah baca berlaku untuk mode Per halaman/Dua halaman.")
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

    private func modeCard(_ mode: ReaderModePreference, settings s: AppSettings) -> some View {
        let selected = s.readerMode == mode
        let locked = isLockedToScroll && mode != .scroll
        return Button {
            if !locked { s.readerMode = mode }
        } label: {
            VStack(spacing: 6) {
                PIcon(icon: icon(for: mode), weight: selected ? .fill : .regular, color: selected ? AppColor.accent : AppColor.textSecondary, size: 20)
                Text(shortLabel(mode))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(selected ? AppColor.accent : AppColor.textPrimary)
                if locked {
                    PIcon(icon: Ph.lockSimple, color: AppColor.textSecondary, size: 11)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                    .fill(selected ? AppColor.accent.opacity(0.14) : AppColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Layout.radiusM, style: .continuous)
                    .stroke(selected ? AppColor.accent : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .opacity(locked ? 0.55 : 1)
    }

    private func shortLabel(_ mode: ReaderModePreference) -> String {
        switch mode {
        case .auto: return "Auto"
        case .scroll: return "Gulir"
        case .paged: return "Halaman"
        case .spread: return "Dua hal."
        }
    }

    private func icon(for mode: ReaderModePreference) -> Ph {
        switch mode {
        case .auto: return Ph.lightning
        case .scroll: return Ph.scroll
        case .paged: return Ph.book
        case .spread: return Ph.arrowsOutLineHorizontal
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
