import SwiftUI
import UIKit

/// Jembatan untuk mengakses UIScrollView milik SwiftUI ScrollView
/// dan menggeser contentOffset langsung (60 fps, tanpa layout pass).
final class ScrollOffsetController {
    weak var scrollView: UIScrollView?
    var onOffsetChange: (@MainActor (CGFloat) -> Void)?
    private var offsetObservation: NSKeyValueObservation?

    func bind(_ scroll: UIScrollView) {
        if scrollView === scroll, offsetObservation != nil { return }
        offsetObservation?.invalidate()
        scrollView = scroll
        offsetObservation = scroll.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
            let y = scrollView.contentOffset.y + scrollView.adjustedContentInset.top
            let callback = self?.onOffsetChange
            Task { @MainActor in
                callback?(y)
            }
        }
    }
}

struct ScrollViewAccessor: UIViewRepresentable {
    let controller: ScrollOffsetController

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.controller = controller
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.controller = controller
        uiView.attachIfNeeded()
    }

    final class ProbeView: UIView {
        weak var controller: ScrollOffsetController?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachIfNeeded()
        }

        override func didMoveToSuperview() {
            super.didMoveToSuperview()
            attachIfNeeded()
        }

        func attachIfNeeded() {
            // Selalu ikat ulang ke UIScrollView terdekat: setelah ganti chapter,
            // SwiftUI bisa membuat UIScrollView baru sementara yang lama masih hidup.
            var current: UIView? = superview
            while let view = current {
                if let scroll = view as? UIScrollView {
                    controller?.bind(scroll)
                    return
                }
                current = view.superview
            }
        }
    }
}
