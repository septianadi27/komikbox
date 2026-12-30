import SwiftUI
import UIKit
import Kingfisher

/// UIImageView custom yang menggambar gambar memenuhi frame (seperti object-fit: fill/cover)
/// dengan pembagian crop vertikal yang bisa diatur (mis. 2/3 crop di atas, 1/3 di bawah).
final class BiasFillUIView: UIView {
    private let imageView = UIImageView()

    var topCropFraction: CGFloat = 0.66 {
        didSet { layoutImage() }
    }

    var image: UIImage? {
        didSet {
            imageView.image = image
            isHidden = image == nil
            layoutImage()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        addSubview(imageView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutImage()
    }

    private func layoutImage() {
        guard let size = image?.size, size.width > 0, size.height > 0,
              bounds.width > 0, bounds.height > 0 else { return }
        let scale = max(bounds.width / size.width, bounds.height / size.height)
        let w = size.width * scale
        let h = size.height * scale
        let cropY = max(h - bounds.height, 0) * topCropFraction
        imageView.frame = CGRect(
            x: (bounds.width - w) / 2,
            y: -cropY,
            width: w,
            height: h
        )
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
            .processor(DownsamplingImageProcessor(size: CGSize(width: maxPixel, height: maxPixel)))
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
