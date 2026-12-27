import Foundation

struct PageImage: Hashable, Identifiable {
    var id: URL { url }
    let url: URL
    let width: Int
    let height: Int
}

enum ImageURL {
    /// Gabungkan base + path + nama file halaman menjadi URL.
    static func pageURL(base: String, path: String, file: String) -> URL? {
        guard !base.isEmpty, !file.isEmpty else { return nil }
        let trimmedBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let trimmedPath = path.hasPrefix("/") ? path : "/" + path
        return URL(string: trimmedBase + trimmedPath + file)
    }

    /// Daftar halaman chapter. `lowQuality` memakai `base_url_low` bila tersedia.
    static func pages(chapter: ChapterDetail, lowQuality: Bool) -> [PageImage] {
        let lowBase = chapter.baseURLLow ?? ""
        let base: String
        if lowQuality, !lowBase.isEmpty {
            base = lowBase
        } else {
            base = chapter.baseURL ?? lowBase
        }
        let path = chapter.chapter?.path ?? ""
        let files = chapter.chapter?.data ?? []
        let dims = chapter.chapter?.dims ?? []

        return files.enumerated().compactMap { index, file in
            guard let url = pageURL(base: base, path: path, file: file) else { return nil }
            let dim = index < dims.count ? dims[index] : []
            let width = dim.count > 0 ? dim[0] : 0
            let height = dim.count > 1 ? dim[1] : 0
            return PageImage(url: url, width: width, height: height)
        }
    }
}
