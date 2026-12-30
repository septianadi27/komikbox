import SwiftUI
import UIKit

/// Jembatan untuk mengakses UIScrollView milik SwiftUI ScrollView
/// dan menggeser contentOffset langsung (60 fps, tanpa layout pass).
final class ScrollOffsetController {
    weak var scrollView: UIScrollView?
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

        func attachIfNeeded() {
            guard controller?.scrollView == nil else { return }
            var current: UIView? = superview
            while let view = current {
                if let scroll = view as? UIScrollView {
                    controller?.scrollView = scroll
                    return
                }
                current = view.superview
            }
        }
    }
}
