import SwiftUI
import UIKit
import Kingfisher

private struct PageFrameKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct ReaderView: View {
    let chapterID: String
    let mangaID: String
    let mangaTitle: String
    let coverURL: String?
    let format: String?

    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var store
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var vm = ReaderViewModel()
    @State private var monitor = NetworkMonitor.shared
    @State private var currentChapterID: String
    @State private var chromeVisible = true
    @State private var autoScrollOn = false
    @State private var showSettings = false
    @State private var showChapters = false
    @State private var scrollID: URL?
    @State private var pagedUnit: Int?
    @State private var autoOffset: Double = 0
    @State private var lastWidth: CGFloat = 390
    @State private var endHandled = false
    @State private var zoomScale: CGFloat = 1
    @State private var persistTask: Task<Void, Never>?
    @State private var jumpTick = 0
    @State private var didRestorePosition = false

    init(chapterID: String, mangaID: String, mangaTitle: String, coverURL: String?, format: String? = nil) {
        self.chapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.coverURL = coverURL
        self.format = format
        _currentChapterID = State(initialValue: chapterID)
    }

    private var readerBackground: Color {
        switch settings.readingBackground {
        case .system: return AppColor.background
        case .black: return .black
        case .white: return .white
        case .sepia: return Color(red: 0.96, green: 0.93, blue: 0.85)
        }
    }

    var body: some View {
        GeometryReader { geo in
            // Mode baca: Gulir saja (default & satu-satunya).
            let mode: ReaderMode = .scroll

            ZStack {
                readerBackground.ignoresSafeArea()

                if vm.isLoading {
                    ProgressView().controlSize(.large)
                } else if let message = vm.errorMessage {
                    MessageView(
                        icon: Ph.warning,
                        title: "Gagal memuat chapter",
                        message: message,
                        retry: { Task { await load(currentChapterID) } }
                    )
                } else if vm.pages.isEmpty {
                    MessageView(icon: Ph.images, title: "Chapter belum tersedia", message: "Tidak ada halaman untuk chapter ini.")
                } else {
                    content(geo: geo, mode: mode)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                chromeVisible.toggle()
                            }
                        }
                }

                if chromeVisible && !vm.pages.isEmpty {
                    chrome(geo: geo, mode: mode)
                }
            }
            .onAppear { lastWidth = geo.size.width }
            .onChange(of: geo.size.width) { _, newValue in lastWidth = newValue }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            persistTask?.cancel()
            vm.persistProgress(store: store)
        }
        .task {
            vm.configure(baseURL: settings.apiBaseURL)
            await load(currentChapterID)
        }
        .onChange(of: monitor.reconnectCount) { _, _ in
            vm.retryFailedImages()
        }
        .sensoryFeedback(.selection, trigger: autoScrollOn)
        .sensoryFeedback(.selection, trigger: currentChapterID)
        .sheet(isPresented: $showSettings) {
            ReaderSettingsSheet(format: format)
        }
        .sheet(isPresented: $showChapters) {
            ReaderChapterListSheet(mangaID: mangaID, currentChapterID: currentChapterID) { selected in
                Task { await load(selected) }
            }
        }
    }

    @ViewBuilder
    private func content(geo: GeometryProxy, mode: ReaderMode) -> some View {
        switch mode {
        case .scroll:
            scrollContent(geo: geo)
        case .paged:
            pagedContent(geo: geo, spread: false)
        case .spread:
            pagedContent(geo: geo, spread: true)
        }
    }

    @ViewBuilder
    private func scrollContent(geo: GeometryProxy) -> some View {
        let width = geo.size.width
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(vm.pages.enumerated()), id: \.element.id) { index, page in
                        pageView(
                            page,
                            width: width,
                            height: pageHeight(page, width: width),
                            shouldLoad: index >= vm.pageIndex - 2 && index <= vm.pageIndex + 2
                        )
                            .id(page.url)
                            .background(
                                GeometryReader { g in
                                    Color.clear.preference(
                                        key: PageFrameKey.self,
                                        value: [index: g.frame(in: .named("readerScroll"))]
                                    )
                                }
                            )
                    }
                    endCard
                        .id("endCard")
                        .background(
                            GeometryReader { g in
                                Color.clear.preference(
                                    key: PageFrameKey.self,
                                    value: [vm.pages.count: g.frame(in: .named("readerScroll"))]
                                )
                            }
                        )
                }
                .scrollTargetLayout()
            }
            .coordinateSpace(name: "readerScroll")
            .overlay(alignment: .top) {
                LinearGradient(colors: [readerBackground, readerBackground.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 44)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [readerBackground.opacity(0), readerBackground], startPoint: .top, endPoint: .bottom)
                    .frame(height: 44)
                    .allowsHitTesting(false)
            }
            .scrollPosition(id: $scrollID)
            .onPreferenceChange(PageFrameKey.self) { frames in
                handleFrames(frames)
            }
            .onChange(of: scrollID) { _, _ in
                recomputeAutoOffset()
            }
            .onChange(of: vm.pages) { _, newPages in
                restorePositionIfNeeded(proxy: proxy, pages: newPages)
            }
            .onChange(of: jumpTick) { _, _ in
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("endCard", anchor: .top)
                }
            }
            .task(id: autoScrollOn) {
                guard autoScrollOn else { return }
                while autoScrollOn && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 16_666_666)
                    if Task.isCancelled || !autoScrollOn { break }
                    tickAutoScroll(proxy: proxy, width: width)
                }
            }
            .onAppear {
                restorePositionIfNeeded(proxy: proxy, pages: vm.pages)
            }
        }
    }

    private func restorePositionIfNeeded(proxy: ScrollViewProxy, pages: [PageImage]) {
        guard !didRestorePosition, !pages.isEmpty, pages.indices.contains(vm.pageIndex) else { return }
        didRestorePosition = true
        let target = pages[vm.pageIndex]
        let offset = vm.pageOffset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            proxy.scrollTo(target.url, anchor: UnitPoint(x: 0.5, y: offset))
        }
    }

    private func handleFrames(_ frames: [Int: CGRect]) {
        guard !vm.pages.isEmpty else { return }
        let visible = frames.filter { $0.value.maxY > 0 }
        guard let top = visible.min(by: { $0.value.minY < $1.value.minY }) else { return }
        let index = top.key
        guard index < vm.pages.count else { return }
        let height = max(top.value.height, 1)
        let offset = min(max(-top.value.minY / height, 0), 1)
        if index != vm.pageIndex || abs(offset - vm.pageOffset) > 0.02 {
            vm.setPage(index, offset: Double(offset))
            schedulePersist()
            recomputeAutoOffset()
            if index >= vm.pages.count - 2 {
                prefetchIfNeeded()
            }
        }
    }

    private func schedulePersist() {
        persistTask?.cancel()
        persistTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            vm.persistProgress(store: store)
        }
    }

    private func prefetchIfNeeded() {
        Task { await vm.prefetchNext(settings: settings) }
    }

    private func tickAutoScroll(proxy: ScrollViewProxy, width: CGFloat) {
        let heights = vm.pages.map { pageHeight($0, width: width) }
        let total = heights.reduce(0, +)
        guard total > 0 else { return }
        // 60 fps, langkah kecil tanpa animasi supaya gerakan konsisten.
        autoOffset = min(autoOffset + settings.autoScrollSpeed / 60.0, total)
        if autoOffset >= total - 1 {
            autoScrollOn = false
            return
        }
        var remaining = autoOffset
        for (index, height) in heights.enumerated() {
            if remaining < height || index == heights.count - 1 {
                let fraction = height > 0 ? max(0, min(remaining / height, 1)) : 0
                proxy.scrollTo(vm.pages[index].url, anchor: UnitPoint(x: 0.5, y: fraction))
                return
            }
            remaining -= height
        }
    }

    @ViewBuilder
    private func pagedContent(geo: GeometryProxy, spread: Bool) -> some View {
        let units = unitsFor(spread: spread)
        let unitCount = units.count
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(Array(units.enumerated()), id: \.offset) { unitIndex, unit in
                    HStack(spacing: 0) {
                        ForEach(unit) { page in
                            pageView(page, width: spread ? geo.size.width / 2 : geo.size.width, height: geo.size.height, fill: settings.pageWidth == .fill)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .id(unitIndex)
                }
                endCard
                    .frame(width: geo.size.width, height: geo.size.height)
                    .id(unitCount)
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $pagedUnit)
        .environment(\.layoutDirection, settings.readingDirection == .rtl ? .rightToLeft : .leftToRight)
        .scaleEffect(settings.pinchZoom ? zoomScale : 1)
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { value in
                    guard settings.pinchZoom else { return }
                    zoomScale = min(max(value, 1), 3)
                }
                .onEnded { _ in
                    if zoomScale < 1.05 { zoomScale = 1 }
                }
        )
        .simultaneousGesture(
            SpatialTapGesture()
                .onEnded { value in
                    handlePagedTap(x: value.location.x, width: geo.size.width)
                }
        )
        .onChange(of: pagedUnit) { _, newValue in
            guard let newValue else { return }
            zoomScale = 1
            if newValue >= unitCount {
                handleEnd()
                return
            }
            let perUnit = spread ? 2 : 1
            let index = newValue * perUnit
            vm.setPage(index, offset: 0)
            schedulePersist()
            if index >= vm.pages.count - 2 {
                prefetchIfNeeded()
            }
        }
        .onChange(of: jumpTick) { _, _ in
            pagedUnit = unitCount
        }
    }

    private func handlePagedTap(x: CGFloat, width: CGFloat) {
        let leftZone = width * 0.3
        let rightZone = width * 0.7
        if x < leftZone {
            if let current = pagedUnit, current > 0 {
                pagedUnit = current - 1
            }
        } else if x > rightZone {
            if let current = pagedUnit, current < vm.pages.count - 1 {
                pagedUnit = current + 1
            }
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                chromeVisible.toggle()
            }
        }
    }

    private func unitsFor(spread: Bool) -> [[PageImage]] {
        guard spread else { return vm.pages.map { [$0] } }
        var result: [[PageImage]] = []
        var index = 0
        while index < vm.pages.count {
            if index + 1 < vm.pages.count {
                result.append([vm.pages[index], vm.pages[index + 1]])
                index += 2
            } else {
                result.append([vm.pages[index]])
                index += 1
            }
        }
        return result
    }

    private func pageView(_ page: PageImage, width: CGFloat, height: CGFloat, fill: Bool = false, shouldLoad: Bool = true) -> some View {
        PageImageView(
            page: page,
            state: vm.state(for: page.url),
            attempt: vm.attempts[page.url] ?? 0,
            fill: fill,
            shouldLoad: shouldLoad,
            onSuccess: { vm.imageSucceeded(page.url) },
            onFailure: { error in vm.imageFailed(page.url, error: error) },
            onRetry: { vm.retry(page.url) }
        )
        .frame(width: width, height: height)
    }

    private func pageHeight(_ page: PageImage, width: CGFloat) -> CGFloat {
        guard page.width > 0, page.height > 0 else { return max(width * 1.5, 240) }
        return max(width * CGFloat(page.height) / CGFloat(page.width), 120)
    }

    private var endCard: some View {
        VStack(spacing: Spacing.m) {
            Text(vm.nextChapterID != nil ? "Lanjut ke chapter berikutnya?" : "Seri ini sudah habis")
                .font(.headline)
                .multilineTextAlignment(.center)
            if let next = vm.nextChapterID {
                Button("Chapter berikutnya") {
                    autoScrollOn = false
                    Task { await load(next) }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Kembali ke seri") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(Spacing.xl)
        .onAppear {
            vm.completeCurrent(store: store)
            schedulePersist()
            prefetchIfNeeded()
            handleEnd()
        }
    }

    @ViewBuilder
    private func chrome(geo: GeometryProxy, mode: ReaderMode) -> some View {
        VStack {
            HStack(spacing: Spacing.m) {
                Button { dismiss() } label: {
                    PIcon(icon: Ph.x, weight: .bold, size: 18)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Tutup")
                VStack(alignment: .leading, spacing: 0) {
                    Text(mangaTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("Chapter \(Formatters.chapter(vm.chapterNumber))")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Button { showChapters = true } label: {
                    PIcon(icon: Ph.listDashes, size: 20)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Daftar chapter")
                Button { showSettings = true } label: {
                    PIcon(icon: Ph.slidersHorizontal, size: 20)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Pengaturan baca")
            }
            .padding(.horizontal, Spacing.s)
            .padding(.top, 4)
            .background(.ultraThinMaterial)

            Spacer()

            if autoScrollOn {
                HStack(spacing: Spacing.s) {
                    PIcon(icon: Ph.gauge, color: AppColor.textSecondary, size: 14)
                    Slider(value: Binding(get: { settings.autoScrollSpeed }, set: { settings.autoScrollSpeed = $0 }), in: 15...240, step: 5)
                    Text("\(Int(settings.autoScrollSpeed))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                }
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
            }

            HStack(spacing: Spacing.l) {
                Button {
                    Task { await goPrev() }
                } label: {
                    PIcon(icon: Ph.caretLeft, weight: .bold, size: 20)
                        .frame(width: 44, height: 44)
                }
                .disabled(vm.prevChapterID == nil)
                .accessibilityLabel("Chapter sebelumnya")

                Spacer()

                if mode == .scroll {
                    Button {
                        autoScrollOn.toggle()
                        if autoScrollOn { recomputeAutoOffset() }
                    } label: {
                        PIcon(icon: autoScrollOn ? Ph.pauseCircle : Ph.playCircle, weight: .fill, size: 26)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(autoScrollOn ? "Jeda auto-scroll" : "Mulai auto-scroll")
                }

                Text("\(vm.pageIndex + 1)/\(max(vm.pages.count, 1))")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button {
                    jumpTick += 1
                } label: {
                    PIcon(icon: Ph.caretDown, weight: .bold, size: 20)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Lompat ke bawah")

                Spacer()

                Button {
                    Task { await goNext() }
                } label: {
                    PIcon(icon: Ph.caretRight, weight: .bold, size: 20)
                        .frame(width: 44, height: 44)
                }
                .disabled(vm.nextChapterID == nil)
                .accessibilityLabel("Chapter berikutnya")
            }
            .padding(.horizontal, Spacing.s)
            .background(.ultraThinMaterial)
        }
    }

    private func load(_ id: String) async {
        currentChapterID = id
        endHandled = false
        autoScrollOn = false
        autoOffset = 0
        scrollID = nil
        pagedUnit = nil
        zoomScale = 1
        didRestorePosition = false
        await vm.load(
            chapterID: id,
            mangaID: mangaID,
            mangaTitle: mangaTitle,
            coverURLString: coverURL,
            settings: settings,
            store: store,
            downloads: downloads
        )
        if vm.pages.indices.contains(vm.pageIndex) {
            scrollID = vm.pages[vm.pageIndex].url
        }
        recomputeAutoOffset()
    }

    private func recomputeAutoOffset() {
        guard vm.pages.indices.contains(vm.pageIndex) else {
            autoOffset = 0
            return
        }
        let heights = vm.pages.map { pageHeight($0, width: lastWidth) }
        var total = 0.0
        for index in 0..<vm.pageIndex where index < heights.count {
            total += Double(heights[index])
        }
        if vm.pageIndex < heights.count {
            total += Double(heights[vm.pageIndex]) * vm.pageOffset
        }
        autoOffset = total
    }

    private func handleEnd() {
        guard !endHandled else { return }
        endHandled = true
        guard settings.autoNext else { return }
        if let next = vm.nextChapterID {
            let delay = settings.autoNextDelay
            Task {
                if delay > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
                }
                await load(next)
            }
        } else {
            dismiss()
        }
    }

    private func goNext() async {
        guard let next = vm.nextChapterID else {
            dismiss()
            return
        }
        await load(next)
    }

    private func goPrev() async {
        guard let prev = vm.prevChapterID else { return }
        await load(prev)
    }
}

// MARK: - PageImageView

struct PageImageView: View {
    let page: PageImage
    let state: ImageState
    let attempt: Int
    var fill: Bool = false
    var shouldLoad: Bool = true
    let onSuccess: () -> Void
    let onFailure: (Error) -> Void
    let onRetry: () -> Void

    @State private var localImage: UIImage?
    @State private var localFailed = false

    private var contentMode: SwiftUI.ContentMode { fill ? .fill : .fit }

    var body: some View {
        ZStack {
            if page.url.isFileURL {
                if let image = localImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .clipped()
                } else if localFailed {
                    failureView(.notFound)
                } else {
                    loadingPlaceholder
                }
            } else {
                switch state {
                case .failed(let failure):
                    failureView(failure)
                case .loading, .success:
                    if shouldLoad {
                    KFImage(page.url)
                        .placeholder { loadingPlaceholder }
                        .fade(duration: 0.15)
                        .cacheOriginalImage()
                        .cancelOnDisappear(true)
                        .onSuccess { _ in onSuccess() }
                        .onFailure { error in onFailure(error) }
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .clipped()
                        .id("\(page.url.absoluteString)-\(attempt)")
                    } else {
                        AppColor.surface.opacity(0.35)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.surface.opacity(0.25))
        .task(id: page.url) {
            guard page.url.isFileURL else { return }
            let url = page.url
            let image = await Task.detached(priority: .userInitiated) {
                LocalImageLoader.image(for: url)
            }.value
            if let image {
                localImage = image
                localFailed = false
            } else {
                localFailed = true
            }
        }
    }

    private var loadingPlaceholder: some View {
        ZStack {
            AppColor.surface.opacity(0.35)
            ProgressView()
        }
    }

    private func failureView(_ failure: ImageFailure) -> some View {
        ZStack {
            AppColor.surface.opacity(0.5)
            VStack(spacing: Spacing.s) {
                PIcon(icon: Ph.warning, weight: .duotone, color: AppColor.textSecondary, size: 24)
                Text(failure.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.m)
                Button(Strings.Common.retry, action: onRetry)
                    .buttonStyle(.bordered)
            }
            .padding(Spacing.l)
        }
    }
}
