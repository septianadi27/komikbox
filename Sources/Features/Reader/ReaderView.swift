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

    @State private var vm = ReaderViewModel()
    @State private var monitor = NetworkMonitor.shared
    @State private var currentChapterID: String
    @State private var chromeVisible = true
    @State private var autoScrollOn = false
    @State private var showSettings = false
    @State private var showChapters = false
    @State private var pageHeights: [CGFloat] = []
    @State private var scrollController = ScrollOffsetController()
    @State private var endHandled = false
    @State private var persistTask: Task<Void, Never>?
    @State private var didRestorePosition = false
    @State private var bookmarked = false
    @State private var lastContentMinY: CGFloat = 0

    init(chapterID: String, mangaID: String, mangaTitle: String, coverURL: String?, format: String? = nil) {
        self.chapterID = chapterID
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.coverURL = coverURL
        self.format = format
        _currentChapterID = State(initialValue: chapterID)
    }

    private var readerBackground: Color {
        AppColor.background
    }

    var body: some View {
        GeometryReader { geo in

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
                    scrollContent(geo: geo)
                        .onTapGesture(count: 2) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                chromeVisible.toggle()
                            }
                        }
                        .onTapGesture(count: 1) {
                            if settings.tapToScroll {
                                scrollDownOneScreen()
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    chromeVisible.toggle()
                                }
                            }
                        }
                }

                if chromeVisible && !vm.pages.isEmpty {
                    chrome(geo: geo)
                        .transition(.opacity)
                }

                if !vm.pages.isEmpty {
                    VStack(spacing: 0) {
                        progressBar
                        Spacer(minLength: 0)
                    }
                    .allowsHitTesting(false)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: chromeVisible)
            .onAppear { lastKnownWidth = geo.size.width; rebuildHeights(width: geo.size.width) }
            .onChange(of: geo.size.width) { _, newValue in lastKnownWidth = newValue; rebuildHeights(width: newValue) }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            readerOpenedAt = Date()
            awakeExpired = false
            applyIdleTimer()
            TabChrome.shared.hideBar()
            bookmarked = store.bookmark(mangaID: mangaID) != nil
        }
        .onDisappear {
            awakeTask?.cancel()
            awakeTask = nil
            UIApplication.shared.isIdleTimerDisabled = false
            persistTask?.cancel()
            vm.persistProgress(store: store)
            TabChrome.shared.showBar()
        }
        .onChange(of: settings.alwaysAwake) { _, _ in applyIdleTimer() }
        .onChange(of: settings.alwaysAwakeMinutes) { _, _ in applyIdleTimer() }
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
            ReaderSettingsSheet()
        }
        .sheet(isPresented: $showChapters) {
            ReaderChapterListSheet(mangaID: mangaID, currentChapterID: currentChapterID) { selected in
                Task { await load(selected) }
            }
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
                            height: index < pageHeights.count ? pageHeights[index] : pageHeight(page, width: width),
                            shouldLoad: index >= vm.pageIndex - 3 && index <= vm.pageIndex + 5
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
                .background(
                    ScrollViewAccessor(controller: scrollController)
                        .frame(width: 0, height: 0)
                )
            }
            .coordinateSpace(name: "readerScroll")
            .onPreferenceChange(PageFrameKey.self) { frames in
                handleFrames(frames)
            }
            .onChange(of: vm.pages) { _, newPages in
                pageHeights = newPages.map { pageHeight($0, width: width) }
                restorePositionIfNeeded(proxy: proxy, pages: newPages)
            }
            .task(id: autoScrollOn) {
                guard autoScrollOn else { return }
                while autoScrollOn && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 16_666_666)
                    if Task.isCancelled || !autoScrollOn { break }
                    tickScroll()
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
        let currentMinY = top.value.minY
        let scrollDelta = currentMinY - lastContentMinY
        lastContentMinY = currentMinY
        // Saat Tap to Scroll aktif: UI sembunyi ketika menggulir turun, muncul saat menggulir naik.
        if settings.tapToScroll, abs(scrollDelta) > 10 {
            if scrollDelta < 0, chromeVisible {
                withAnimation(.easeInOut(duration: 0.2)) { chromeVisible = false }
            } else if scrollDelta > 0, !chromeVisible {
                withAnimation(.easeInOut(duration: 0.2)) { chromeVisible = true }
            }
        }
        let index = top.key
        guard index < vm.pages.count else { return }
        let height = max(top.value.height, 1)
        let offset = min(max(-top.value.minY / height, 0), 1)
        if index != vm.pageIndex || abs(offset - vm.pageOffset) > 0.02 {
            vm.setPage(index, offset: Double(offset))
            schedulePersist()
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

    /// Atur izin layar selalu menyala + batas waktu mutlak sejak reader dibuka.
    private func applyIdleTimer() {
        awakeTask?.cancel()
        awakeTask = nil
        guard settings.alwaysAwake, !awakeExpired else {
            UIApplication.shared.isIdleTimerDisabled = false
            return
        }
        let limit = TimeInterval(settings.alwaysAwakeMinutes * 60)
        let elapsed = Date().timeIntervalSince(readerOpenedAt)
        let remaining = limit - elapsed
        guard remaining > 0 else {
            expireAwakeTimer()
            return
        }
        UIApplication.shared.isIdleTimerDisabled = true
        awakeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            guard !Task.isCancelled else { return }
            expireAwakeTimer()
        }
    }

    private func expireAwakeTimer() {
        awakeExpired = true
        UIApplication.shared.isIdleTimerDisabled = false
        autoScrollOn = false
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    private func scrollDownOneScreen() {
        guard let sv = scrollController.scrollView else { return }
        let maxY = max(sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom, 0)
        let step = max(sv.bounds.height * 0.5, 120)
        let next = min(sv.contentOffset.y + step, maxY)
        guard next > sv.contentOffset.y + 1 else { return }
        sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: next), animated: true)
    }

    private func rebuildHeights(width: CGFloat) {
        guard width > 0 else { return }
        pageHeights = vm.pages.map { pageHeight($0, width: width) }
    }

    /// Auto-scroll menggeser UIScrollView.contentOffset langsung (tanpa scrollTo / layout pass).
    private func tickScroll() {
        guard let sv = scrollController.scrollView else { return }
        let maxY = max(sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom, 0)
        let current = sv.contentOffset.y
        guard current < maxY - 0.5 else { return }
        let next = min(current + CGFloat(settings.autoScrollSpeed) / 60.0, maxY)
        sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: next), animated: false)
    }

    private func pageView(_ page: PageImage, width: CGFloat, height: CGFloat, shouldLoad: Bool = true) -> some View {
        PageImageView(
            page: page,
            state: vm.state(for: page.url),
            attempt: vm.attempts[page.url] ?? 0,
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

    private var readProgress: Double {
        guard !vm.pages.isEmpty else { return 0 }
        let current = Double(vm.pageIndex) + min(max(vm.pageOffset, 0), 1)
        return min(max(current / Double(vm.pages.count), 0), 1)
    }

    /// Garis kemajuan baca — selalu tampil, termasuk saat chrome disembunyikan.
    private var progressBar: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(AppColor.textSecondary.opacity(0.18))
                Rectangle().fill(AppColor.accent)
                    .frame(width: max(g.size.width * readProgress, 0))
            }
        }
        .frame(height: 2.5)
        .animation(.linear(duration: 0.15), value: readProgress)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func chrome(geo: GeometryProxy) -> some View {
        ZStack {
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
            }
            VStack(spacing: Spacing.s) {
                Spacer(minLength: 0)
                if autoScrollOn {
                    autoSpeedSlider
                }
                bottomPill
                    .padding(.bottom, 8)
            }
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    quickActions
                }
                .padding(.trailing, Spacing.l)
                .padding(.bottom, 96)
            }
        }
        .transition(.opacity)
    }

    // MARK: - Top bar

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                Button { dismiss() } label: {
                    topIcon(Ph.arrowLeft)
                }
                .accessibilityLabel("Kembali")

                VStack(alignment: .leading, spacing: 1) {
                    Text(mangaTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text("Chapter \(Formatters.chapter(vm.chapterNumber))")
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: Spacing.s)

                Button {
                    toggleBookmark()
                } label: {
                    topIcon(Ph.bookmarkSimple, filled: bookmarked)
                }
                .accessibilityLabel(bookmarked ? "Hapus bookmark" : "Tandai bookmark")

                Menu {
                    Button {
                        showChapters = true
                    } label: {
                        Label { Text("Daftar chapter") } icon: { PIcon(icon: Ph.listDashes, size: 14) }
                    }
                    Button {
                        showSettings = true
                    } label: {
                        Label { Text("Pengaturan baca") } icon: { PIcon(icon: Ph.slidersHorizontal, size: 14) }
                    }
                    Button(role: .destructive) {
                        dismiss()
                    } label: {
                        Label { Text("Tutup reader") } icon: { PIcon(icon: Ph.x, size: 14) }
                    }
                } label: {
                    topIcon(Ph.dotsThreeVertical)
                }
                .accessibilityLabel("Menu lainnya")
            }
            .padding(.horizontal, Spacing.m)
            .padding(.top, 6)
            .padding(.bottom, 4)
        }
    }

    private func topIcon(_ icon: Ph, filled: Bool = false, weight: Ph.IconWeight = .regular) -> some View {
        PIcon(icon: icon, weight: filled ? .fill : weight, color: AppColor.accent, size: 18)
            .frame(width: 40, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppColor.textSecondary.opacity(0.16), lineWidth: 1)
            )
    }

    // MARK: - Floating bottom pill

    private var autoSpeedSlider: some View {
        HStack(spacing: Spacing.s) {
            PIcon(icon: Ph.gauge, color: AppColor.textSecondary, size: 14)
            Slider(value: Binding(get: { settings.autoScrollSpeed }, set: { settings.autoScrollSpeed = $0 }), in: 15...240, step: 5)
            Text("\(Int(settings.autoScrollSpeed))")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
                .frame(width: 28, alignment: .trailing)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(AppColor.surface)
                .shadow(color: Color.black.opacity(0.12), radius: 10, y: 4)
        )
        .padding(.horizontal, 28)
    }

    private var bottomPill: some View {
        HStack(spacing: 2) {
            pillIconButton(icon: Ph.caretLeft, disabled: vm.prevChapterID == nil) {
                Task { await goPrev() }
            }
            .accessibilityLabel("Chapter sebelumnya")
            pillDivider
            pillLabelButton(icon: Ph.listDashes, title: "Chapter") {
                showChapters = true
            }
            pillLabelButton(icon: autoScrollOn ? Ph.pauseCircle : Ph.playCircle, title: "Auto", active: autoScrollOn) {
                autoScrollOn.toggle()
            }
            pillLabelButton(icon: Ph.slidersHorizontal, title: "Mode") {
                showSettings = true
            }
            pillLabelButton(icon: Ph.arrowUp, title: "Top") {
                scrollReaderToTop()
            }
            pillDivider
            pillIconButton(icon: Ph.caretRight, disabled: vm.nextChapterID == nil) {
                Task { await goNext() }
            }
            .accessibilityLabel("Chapter berikutnya")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(AppColor.surface)
                .shadow(color: Color.black.opacity(0.18), radius: 14, y: 5)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(AppColor.textSecondary.opacity(0.16), lineWidth: 1)
        )
    }

    private var pillDivider: some View {
        Rectangle()
            .fill(AppColor.textSecondary.opacity(0.18))
            .frame(width: 1, height: 26)
    }

    private func pillLabelButton(icon: Ph, title: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                PIcon(icon: icon, weight: active ? .fill : .regular, color: AppColor.accent, size: 18)
                    .frame(width: 34, height: 24)
                    .background(Capsule().fill(active ? AppColor.accent.opacity(0.16) : Color.clear))
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(minWidth: 52)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pillIconButton(icon: Ph, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PIcon(icon: icon, weight: .bold, color: AppColor.accent, size: 16)
                .frame(width: 34, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
    }

    // MARK: - Floating quick actions

    private var quickActions: some View {
        VStack(spacing: 10) {
            Button {
                goHome()
            } label: {
                quickButtonLabel(Ph.house)
            }
            .accessibilityLabel("Beranda")

            Button {
                scrollReaderToBottom()
            } label: {
                quickButtonLabel(Ph.caretDoubleDown)
            }
            .accessibilityLabel("Ke bawah")
        }
    }

    private func quickButtonLabel(_ icon: Ph) -> some View {
        PIcon(icon: icon, weight: .bold, color: AppColor.accent, size: 18)
            .frame(width: 44, height: 44)
            .background(
                Circle()
                    .fill(AppColor.surface)
                    .shadow(color: Color.black.opacity(0.16), radius: 10, y: 4)
            )
            .overlay(
                Circle().stroke(AppColor.textSecondary.opacity(0.16), lineWidth: 1)
            )
    }

    // MARK: - Reader actions

    private func scrollReaderToTop() {
        guard let sv = scrollController.scrollView else { return }
        sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: -sv.adjustedContentInset.top), animated: true)
    }

    private func scrollReaderToBottom() {
        guard let sv = scrollController.scrollView else { return }
        let maxY = max(sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom, 0)
        sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: maxY), animated: true)
    }

    private func goHome() {
        TabChrome.shared.selection = 0
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            popNavigationToRoot()
        }
    }

    private func popNavigationToRoot() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first,
              let root = window.rootViewController else { return }
        var navs: [UINavigationController] = []
        func walk(_ vc: UIViewController) {
            if let nav = vc as? UINavigationController {
                navs.append(nav)
            }
            vc.children.forEach(walk)
            if let presented = vc.presentedViewController {
                walk(presented)
            }
        }
        walk(root)
        for nav in navs where nav.viewControllers.count > 1 {
            nav.popToRootViewController(animated: false)
        }
    }

    private func toggleBookmark() {
        if bookmarked {
            store.removeBookmark(mangaID: mangaID)
            bookmarked = false
        } else {
            store.upsertBookmark(
                mangaID: mangaID,
                title: mangaTitle,
                coverURLString: coverURL,
                latestChapterNumber: vm.chapterNumber,
                latestChapterID: currentChapterID,
                status: .reading
            )
            bookmarked = true
        }
    }

    private func load(_ id: String) async {
        let keepAutoScroll = autoScrollOn
        currentChapterID = id
        endHandled = false
        autoScrollOn = false
        didRestorePosition = false
        lastContentMinY = 0
        await vm.load(
            chapterID: id,
            mangaID: mangaID,
            mangaTitle: mangaTitle,
            coverURLString: coverURL,
            settings: settings,
            store: store,
            downloads: downloads
        )
        rebuildHeights(width: lastKnownWidth)
        bookmarked = store.bookmark(mangaID: mangaID) != nil
        if keepAutoScroll, !vm.pages.isEmpty {
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                if !Task.isCancelled, !autoScrollOn {
                    autoScrollOn = true
                }
            }
        }
    }

    @State private var lastKnownWidth: CGFloat = 390
    @State private var readerOpenedAt = Date()
    @State private var awakeTask: Task<Void, Never>?
    @State private var awakeExpired = false

    private func handleEnd() {
        guard !endHandled else { return }
        endHandled = true
        guard settings.autoNext, let next = vm.nextChapterID else {
            autoScrollOn = false
            return
        }
        let delay = settings.autoNextDelay
        Task {
            if delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
            }
            await load(next)
        }
    }

    private func goNext() async {
        guard let next = vm.nextChapterID else { return }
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
    var shouldLoad: Bool = true
    let onSuccess: () -> Void
    let onFailure: (Error) -> Void
    let onRetry: () -> Void

    @State private var localImage: UIImage?
    @State private var localFailed = false

    var body: some View {
        ZStack {
            if page.url.isFileURL {
                if let image = localImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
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
                        .cancelOnDisappear(true)
                        .onSuccess { _ in onSuccess() }
                        .onFailure { error in onFailure(error) }
                        .resizable()
                        .aspectRatio(contentMode: .fit)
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
