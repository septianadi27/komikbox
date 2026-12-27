import Foundation
import Kingfisher

enum ImageCacheSetup {
    static func configure() {
        let cache = ImageCache.default
        cache.memoryStorage.config.totalCostLimit = 200 * 1024 * 1024
        cache.memoryStorage.config.countLimit = 120
        cache.diskStorage.config.sizeLimit = 1024 * 1024 * 1024
        cache.diskStorage.config.expiration = .days(14)
    }
}
