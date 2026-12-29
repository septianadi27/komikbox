import SwiftUI
import UIKit
import Kingfisher

/// UIImageView custom yang menggambar gambar memenuhi frame (seperti object-fit: fill/cover)
/// dengan pembagian crop vertikal yang bisa diatur (mis. 2/3 crop di atas, 1/3 di bawah).
final class BiasFillUIView: UIView {
    var topCropFraction: CGFloat = 0.66
    var image: UIImage? {
        didSet {
            isHidden = image == nil
            setNeedsDisplay()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let image, bounds.width > 0, bounds.height > 0 else { return }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return }
        let scale = max(bounds.width / size.width, bounds.height / size.height)
        let drawWidth = size.width * scale
        let drawHeight = size.height * scale
        let overflowX = max(drawWidth - bounds.width, 0)
        let overflowY = max(drawHeight - bounds.height, 0)
        let x = -overflowX * 0.5
        let y = -overflowY * topCropFraction
        image.draw(in: CGRect(x: x, y: y, width: drawWidth, height: drawHeight))
    }
}

struct BiasFillImage: UIViewRepresentable {
    let url: URL
    var topCropFraction: CGFloat = 0.66
    var maxPixel: CGFloat = 2000
    let onSuccess: () -> Void
    let onFailure: (Error) -> Void

    final class Coordinator {
        var loadedURL: URL?
        var maxPixel: CGFloat = 0
        var task: DownloadTask?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> BiasFillUIView {
        let view = BiasFillUIView()
        view.isHidden = true
        view.topCropFraction = topCropFraction
        load(into: view, context: context)
        return view
    }

    func updateUIView(_ uiView: BiasFillUIView, context: Context) {
        uiView.topCropFraction = topCropFraction
        if context.coordinator.loadedURL != url || context.coordinator.maxPixel != maxPixel {
            uiView.image = nil
            load(into: uiView, context: context)
        }
    }

    static func dismantleUIView(_ uiView: BiasFillUIView, coordinator: Coordinator) {
        coordinator.task?.cancel()
    }

    private func load(into view: BiasFillUIView, context: Context) {
        context.coordinator.task?.cancel()
        context.coordinator.loadedURL = url
        context.coordinator.maxPixel = maxPixel
        let options: KingfisherOptionsInfo = [
            .processor(DownsamplingImageProcessor(size: CGSize(width: maxPixel, height: maxPixel))),
            .cacheOriginalImage
        ]
        let url = self.url
        let onSuccess = self.onSuccess
        let onFailure = self.onFailure
        context.coordinator.task = KingfisherManager.shared.retrieveImage(with: url, options: options) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let value):
                    view.image = value.image
                    onSuccess()
                case .failure(let error):
                    if !ImageFailure.isCancellation(error) {
                        onFailure(error)
                    }
                }
            }
        }
    }
}
