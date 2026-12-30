import UIKit
import ImageIO

/// Dekode gambar lokal ter-downsampling & cache (dipanggil di luar main thread).
/// Hanya mengecilkan bila lebar gambar melebihi lebar layar; halaman webtoon tinggi tetap tajam.
enum LocalImageLoader {
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 128 * 1024 * 1024
        cache.countLimit = 12
        return cache
    }()

    static func image(for url: URL, maxPixel: Int = 2048) -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = props?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = props?[kCGImagePropertyPixelHeight] as? Int ?? 0
        let screenPx = Int(UIScreen.main.scale * 430)
        let longest = max(width, height)
        let limit: Int
        if width > screenPx, width > 0 {
            limit = max(Int(Double(longest) * Double(screenPx) / Double(width)), 1)
        } else {
            limit = max(longest, maxPixel)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: limit,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        cache.setObject(image, forKey: url as NSURL, cost: cgImage.bytesPerRow * cgImage.height)
        return image
    }
}
