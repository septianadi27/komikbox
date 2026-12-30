import Foundation
import SwiftData
import Observation
import Kingfisher

@Observable
@MainActor
final class DownloadManager {
    private(set) var progress: [String: Double] = [:]
    private(set) var changeTick: Int = 0
    private var cancelledIDs = Set<String>()

    private let context: ModelContext
    private let settings: AppSettings
    private var api: APIClient
    private let fileManager = FileManager.default
    private var queue: [String] = []
    private var running = 0
    private let maxParallel = 2

    init(context: ModelContext, settings: AppSettings) {
        self.context = context
        self.settings = settings
        self.api = APIClient(baseURL: settings.apiBaseURL)
        resetInterrupted()
        startNext()
    }

    func configure(baseURL: URL) {
        api = APIClient(baseURL: baseURL)
    }

    // MARK: - Queries

    func record(chapterID: String) -> DownloadedChapter? {
        let descriptor = FetchDescriptor<DownloadedChapter>(predicate: #Predicate<DownloadedChapter> { $0.chapterID == chapterID })
        return (try? context.fetch(descriptor))?.first
    }

    func allRecords() -> [DownloadedChapter] {
        let descriptor = FetchDescriptor<DownloadedChapter>(sortBy: [SortDescriptor(\.downloadedAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func doneRecord(chapterID: String) -> DownloadedChapter? {
        guard let item = record(chapterID: chapterID), item.state == .done else { return nil }
        return item
    }

    func totalBytes() -> Int64 {
        allRecords().filter { $0.state == .done }.reduce(0) { $0 + $1.byteSize }
    }

    private func save() {
        try? context.save()
        changeTick += 1
    }

    // MARK: - Enqueue / cancel / delete

    func enqueue(
        mangaID: String,
        mangaTitle: String,
        chapter: ChapterSummary,
        siblingNumbers: [Int],
        orderedChapterIDs: [String]
    ) {
        cancelledIDs.remove(chapter.chapterID)
        if let existing = record(chapterID: chapter.chapterID) {
            if existing.state == .done || existing.state == .downloading { return }
            existing.state = .queued
            existing.qualityRaw = settings.downloadQuality.rawValue
            existing.orderedChapterIDs = orderedChapterIDs
            existing.chapterNumber = Int(chapter.chapterNumber.rounded())
            existing.chapterNumberValue = chapter.chapterNumber
        } else {
            let item = DownloadedChapter(
                chapterID: chapter.chapterID,
                mangaID: mangaID,
                mangaTitle: mangaTitle,
                chapterNumber: Int(chapter.chapterNumber.rounded()),
                quality: settings.downloadQuality,
                state: .queued,
                siblingChapterNumbers: siblingNumbers,
                orderedChapterIDs: orderedChapterIDs,
                chapterNumberValue: chapter.chapterNumber
            )
            context.insert(item)
        }
        save()
        if !queue.contains(chapter.chapterID) {
            queue.append(chapter.chapterID)
        }
        startNext()
    }

    func delete(chapterID: String) {
        queue.removeAll { $0 == chapterID }
        guard let item = record(chapterID: chapterID) else { return }
        if item.state == .downloading || item.state == .queued {
            cancelledIDs.insert(chapterID)
        }
        let dir = downloadsRoot.appendingPathComponent(item.mangaID, isDirectory: true).appendingPathComponent(chapterID, isDirectory: true)
        try? fileManager.removeItem(at: dir)
        context.delete(item)
        progress[chapterID] = nil
        save()
    }

    func cancel(chapterID: String) {
        delete(chapterID: chapterID)
    }

    func deleteSeries(mangaID: String) {
        let items = allRecords().filter { $0.mangaID == mangaID }
        for item in items {
            if item.state == .downloading || item.state == .queued {
                cancelledIDs.insert(item.chapterID)
            }
            queue.removeAll { $0 == item.chapterID }
            context.delete(item)
        }
        try? fileManager.removeItem(at: downloadsRoot.appendingPathComponent(mangaID, isDirectory: true))
        save()
    }

    func deleteAll() {
        queue.removeAll()
        for item in allRecords() {
            if item.state == .downloading || item.state == .queued {
                cancelledIDs.insert(item.chapterID)
            }
            context.delete(item)
        }
        progress.removeAll()
        try? fileManager.removeItem(at: downloadsRoot)
        save()
    }

    // MARK: - Files

    private var downloadsRoot: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Downloads", isDirectory: true)
    }

    private func chapterDirectory(mangaID: String, chapterID: String) throws -> URL {
        let dir = downloadsRoot
            .appendingPathComponent(mangaID, isDirectory: true)
            .appendingPathComponent(chapterID, isDirectory: true)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func pageFiles(in dir: URL) -> [URL] {
        let allowed = Set(["jpg", "jpeg", "png", "webp"])
        let files = (try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { allowed.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Halaman lokal untuk chapter terunduh (kosong bila belum selesai).
    func localPages(chapterID: String) -> [PageImage] {
        guard let item = doneRecord(chapterID: chapterID) else { return [] }
        let dir = downloadsRoot
            .appendingPathComponent(item.mangaID, isDirectory: true)
            .appendingPathComponent(chapterID, isDirectory: true)
        let widths = item.pageWidths ?? []
        let heights = item.pageHeights ?? []
        return pageFiles(in: dir).enumerated().map { index, url in
            let w = index < widths.count ? widths[index] : 0
            let h = index < heights.count ? heights[index] : 0
            return PageImage(url: url, width: w, height: h)
        }
    }

    // MARK: - Worker

    private func resetInterrupted() {
        for item in allRecords() where item.state == .downloading || item.state == .queued {
            item.state = .queued
            if !queue.contains(item.chapterID) {
                queue.append(item.chapterID)
            }
        }
        save()
    }

    private func startNext() {
        while running < maxParallel, !queue.isEmpty {
            let next = queue.removeFirst()
            guard let item = record(chapterID: next), item.state == .queued || item.state == .failed else { continue }
            item.state = .downloading
            progress[next] = 0
            save()
            running += 1
            Task { [weak self] in
                await self?.download(chapterID: next)
            }
        }
    }

    private func download(chapterID: String) async {
        defer {
            running = max(0, running - 1)
            startNext()
        }
        guard let item = record(chapterID: chapterID) else { return }
        do {
            let detail = try await api.chapterDetail(id: chapterID)
            let pages = ImageURL.pages(chapter: detail, lowQuality: settings.lowQualityImages)
            guard !pages.isEmpty else {
                throw APIError.api(-1, "Chapter tidak punya halaman")
            }
            let dir = try chapterDirectory(mangaID: item.mangaID, chapterID: chapterID)
            var total: Int64 = 0

            for (index, page) in pages.enumerated() {
                if cancelledIDs.contains(chapterID) || record(chapterID: chapterID) == nil {
                    try? fileManager.removeItem(at: dir)
                    cancelledIDs.remove(chapterID)
                    progress[chapterID] = nil
                    return
                }
                let ext = page.url.pathExtension.isEmpty ? "jpg" : page.url.pathExtension
                let fileName = String(format: "page-%04d.%@", index + 1, ext)
                let target = dir.appendingPathComponent(fileName)

                if fileManager.fileExists(atPath: target.path) {
                    let size = ((try? fileManager.attributesOfItem(atPath: target.path))?[.size] as? NSNumber)?.int64Value ?? 0
                    total += size
                } else {
                    let (data, response) = try await URLSession.shared.data(from: page.url)
                    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                        throw APIError.http(http.statusCode)
                    }
                    try await Task.detached(priority: .utility) {
                        try data.write(to: target, options: .atomic)
                    }.value
                    total += Int64(data.count)
                }

                guard !cancelledIDs.contains(chapterID), let live = record(chapterID: chapterID) else {
                    try? fileManager.removeItem(at: dir)
                    cancelledIDs.remove(chapterID)
                    progress[chapterID] = nil
                    return
                }
                live.byteSize = total
                live.pageCount = pages.count
                progress[chapterID] = Double(index + 1) / Double(pages.count)
            }

            guard !cancelledIDs.contains(chapterID), let live = record(chapterID: chapterID) else {
                try? fileManager.removeItem(at: dir)
                cancelledIDs.remove(chapterID)
                progress[chapterID] = nil
                return
            }
            live.localPath = "\(live.mangaID)/\(chapterID)"
            live.pageWidths = pages.map { $0.width }
            live.pageHeights = pages.map { $0.height }
            live.state = .done
            live.downloadedAt = Date()
            progress[chapterID] = nil
            cancelledIDs.remove(chapterID)
            save()
        } catch {
            if cancelledIDs.contains(chapterID) || record(chapterID: chapterID) == nil {
                cancelledIDs.remove(chapterID)
                progress[chapterID] = nil
                return
            }
            if let live = record(chapterID: chapterID) {
                live.state = .failed
            }
            progress[chapterID] = nil
            save()
        }
    }
}
