import SwiftUI
import UIKit
import Combine
import Kingfisher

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

    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(chapterID: String, mangaID: String, mangaTitle: String, coverURL: String?, format: String? = nil) {
        self.chapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.coverURL = coverURL
        self.format = format
        _currentChapterID = State(initialValue: chapterID)
    }

    var body: some View {
        GeometryReader { geo in
            let spread = settings.readerMode == .spread && geo.size.width >= 700 && geo.size.width > geo.size.height
            let mode = vm.mode(settings: settings, format: format, isWideLandscape: spread)

            ZStack {
                AppColor.background.ignoresSafeArea()

                if vm.isLoading {
                    ProgressView().controlSize(.large)
                } else if let message = vm.errorMessage {
                    MessageView(
                        icon: "exclamationmark.triangle",
                        title: "Gagal memuat chapter",
                        message: message,
                        retry: { Task { await load(currentChapterID) } }
                    )
                } else if vm.pages.isEmpty {
                    MessageView(icon: "photo.on.rectangle", title: "Chapter belum tersedia", message: "Tidak ada halaman untuk chapter ini.")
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
        }
        .task {
            vm.configure(baseURL: settings.apiBaseURL)
            await load(currentChapterID)
        }
        .onChange(of: monitor.reconnectCount) { _, _ in
            vm.retryFailedImages()
        }
        .onReceive(timer) { _ in
            // auto-scroll ditangani di dalam ScrollViewReader
        }
        .sheet(isPresented: $showSettings) {
            ReaderSettingsSheet(format: format)
        }
        .sheet(isPresented: $showChapters) {
            ReaderChapterListSheet(mangaID: mangaID, currentChapterID: currentChapterID) { selected in
                Task { await load(selected) }
            }
        }
    }

    // MARK: - Content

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
                    ForEach(Array(vm.pages.enumerated()), id: \.element.id) { _, page in
                        pageView(page, width: width, height: pageHeight(page, width: width))
                            .id(page.url)
                    }
                    endCard
                }
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrollID)
            .onChange(of: scrollID) { _, newValue in
                handleScrollChange(newValue)
            }
            .onReceive(timer) { _ in
                guard autoScrollOn, !vm.pages.isEmpty else { return }
                tickAutoScroll(proxy: proxy, width: width)
            }
        }
    }

    private func handleScrollChange(_ newValue: URL?) {
        guard let newValue, let index = vm.pages.firstIndex(where: { $0.url == newValue }) else { return }
        vm.onPageVisible(index, offset: 0, store: store)
        recomputeAutoOffset()
    }

    private func tickAutoScroll(proxy: ScrollViewProxy, width: CGFloat) {
        let heights = vm.pages.map { pageHeight($0, width: width) }
        let total = heights.reduce(0, +)
        guard total > 0 else { return }
        autoOffset = min(autoOffset + Double(settings.scrollSpeed.pointsPerSecond) * 0.1, total)
        if autoOffset >= total - 1 {
            autoScrollOn = false
            return
        }
        var remaining = autoOffset
        for (index, height) in heights.enumerated() {
            if remaining < height || index == heights.count - 1 {
                let fraction = height > 0 ? max(0, min(remaining / height, 1)) : 0
                withAnimation(.linear(duration: 0.1)) {
                    proxy.scrollTo(vm.pages[index].url, anchor: UnitPoint(x: 0.5, y: fraction))
                }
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
        .onChange(of: pagedUnit) { _, newValue in
            guard let newValue else { return }
            if newValue >= unitCount {
                handleEnd()
                return
            }
            let perUnit = spread ? 2 : 1
            let index = newValue * perUnit
            vm.onPageVisible(index, offset: 0, store: store)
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

    private func pageView(_ page: PageImage, width: CGFloat, height: CGFloat, fill: Bool = false) -> some View {
        PageImageView(
            page: page,
            state: vm.state(for: page.url),
            attempt: vm.attempts[page.url] ?? 0,
            fill: fill,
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
            handleEnd()
        }
    }

    // MARK: - Chrome

    @ViewBuilder
    private func chrome(geo: GeometryProxy, mode: ReaderMode) -> some View {
        VStack {
            HStack(spacing: Spacing.m) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Tutup")
                VStack(alignment: .leading, spacing: 0) {
                    Text(mangaTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("Chapter \(vm.chapterNumber)")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Button { showChapters = true } label: {
                    Image(systemName: "list.bullet")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Daftar chapter")
                Button { showSettings = true } label: {
                    Image(systemName: "textformat.size")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Pengaturan baca")
            }
            .padding(.horizontal, Spacing.s)
            .padding(.top, 4)
            .background(.ultraThinMaterial)

            Spacer()

            HStack(spacing: Spacing.l) {
                Button {
                    Task { await goPrev() }
                } label: {
                    Image(systemName: "chevron.left")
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
                        Image(systemName: autoScrollOn ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title2)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(autoScrollOn ? "Jeda auto-scroll" : "Mulai auto-scroll")
                }

                Text("\(vm.pageIndex + 1)/\(max(vm.pages.count, 1))")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    Task { await goNext() }
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 44, height: 44)
                }
                .disabled(vm.nextChapterID == nil)
                .accessibilityLabel("Chapter berikutnya")
            }
            .padding(.horizontal, Spacing.s)
            .background(.ultraThinMaterial)
        }
    }

    // MARK: - Actions

    private func load(_ id: String) async {
        currentChapterID = id
        endHandled = false
        autoScrollOn = false
        autoOffset = 0
        scrollID = nil
        pagedUnit = nil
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
    let onSuccess: () -> Void
    let onFailure: (Error) -> Void
    let onRetry: () -> Void

    private var contentMode: ContentMode { fill ? .fill : .fit }

    var body: some View {
        ZStack {
            if page.url.isFileURL {
                if let image = UIImage(contentsOfFile: page.url.path) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .clipped()
                } else {
                    failureView(.notFound)
                }
            } else {
                switch state {
                case .failed(let failure):
                    failureView(failure)
                case .loading, .success:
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
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.surface.opacity(0.25))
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
                Image(systemName: "exclamationmark.triangle")
                    .font(.title2)
                    .foregroundStyle(.secondary)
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
