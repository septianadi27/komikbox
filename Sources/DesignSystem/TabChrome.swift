import SwiftUI
import Observation

struct ScrollYKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// Pengatur tab bar bawah: mengecil saat menggulir ke bawah, membesar saat ke atas,
/// serta tombol Kembali menggantikan tab bar di layar turunan (Detail/TaggedList).
@Observable
@MainActor
final class TabChrome {
    static let shared = TabChrome()

    struct TabItem: Identifiable {
        let id: Int
        let title: String
        let icon: Ph
    }

    let items: [TabItem] = [
        TabItem(id: 0, title: "Beranda", icon: Ph.bookOpen),
        TabItem(id: 1, title: "Jelajah", icon: Ph.books),
        TabItem(id: 2, title: "Cari", icon: Ph.magnifyingGlass),
        TabItem(id: 3, title: "Rak", icon: Ph.bookmarkSimple)
    ]

    var selection: Int = 0
    var collapsed: Bool = false
    var hiddenDepth: Int = 0
    private var lastOffset: CGFloat = 0
    private var travelled: CGFloat = 0
    private var controllers: [Int: ScrollOffsetController] = [:]
    private var backStack: [(id: UUID, action: () -> Void)] = []

    var activeTab: TabItem {
        items.first(where: { $0.id == selection }) ?? items[0]
    }

    var showsBackBar: Bool {
        !backStack.isEmpty
    }

    func setController(_ controller: ScrollOffsetController, tab: Int) {
        controllers[tab] = controller
    }

    func updateOffset(_ offset: CGFloat) {
        guard hiddenDepth == 0, backStack.isEmpty else { return }
        let y = max(offset, 0)
        let delta = y - lastOffset
        lastOffset = y
        if y <= 4 {
            travelled = 0
            if collapsed {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = false }
            }
            return
        }
        if !collapsed {
            if delta > 0 {
                travelled += delta
                if y > 20, travelled > 6 {
                    travelled = 0
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = true }
                }
            } else {
                travelled = 0
            }
        } else {
            if delta < 0 {
                travelled += -delta
                if travelled > 5 {
                    travelled = 0
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = false }
                }
            } else {
                travelled = 0
            }
        }
        lastOffset = y
    }

    func scrollToTop() {
        if let sv = controllers[selection]?.scrollView {
            sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: -sv.adjustedContentInset.top), animated: true)
        }
        if collapsed {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = false }
        }
        lastOffset = 0
        travelled = 0
    }

    /// Ketuk pil ringkas: kembali ke mode penuh tanpa berpindah halaman.
    func expandOnly() {
        travelled = 0
        if collapsed {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = false }
        }
    }

    func select(_ tab: Int) {
        guard tab != selection else {
            scrollToTop()
            return
        }
        selection = tab
        lastOffset = 0
        travelled = 0
        if collapsed {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { collapsed = false }
        }
    }

    func registerBack(_ action: @escaping () -> Void) -> UUID {
        let id = UUID()
        backStack.append((id: id, action: action))
        return id
    }

    func unregisterBack(_ id: UUID) {
        backStack.removeAll { $0.id == id }
    }

    func goBack() {
        backStack.last?.action()
    }

    func hideBar() {
        hiddenDepth += 1
    }

    func showBar() {
        hiddenDepth = max(hiddenDepth - 1, 0)
    }
}

/// Penanda nol-tinggi di dalam ScrollView: menangkap UIScrollView untuk lapor offset & scroll-to-top.
struct ScrollProbe: View {
    let controller: ScrollOffsetController

    var body: some View {
        Color.clear
            .frame(height: 0)
            .background(
                ScrollViewAccessor(controller: controller)
                    .frame(width: 0, height: 0)
            )
    }
}

/// Tab bar bawah: penuh (4 tab) atau pill kecil (tab aktif) saat mengecil.
struct TabChromeBar: View {
    private let chrome = TabChrome.shared

    var body: some View {
        if chrome.hiddenDepth == 0 {
            if chrome.showsBackBar {
                backBar
            } else {
                tabBar
            }
        }
    }

    private var backBar: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Button {
                chrome.goBack()
            } label: {
                HStack(spacing: 6) {
                    PIcon(icon: Ph.caretLeft, weight: .bold, size: 14)
                    Text("Kembali")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(
                    Capsule(style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Capsule(style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.22), Color.clear],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .shadow(color: Color.black.opacity(0.16), radius: 14, y: 5)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.55), Color.white.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .foregroundStyle(AppColor.textPrimary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kembali")
            Spacer(minLength: 0)
        }
        .padding(.bottom, 8)
    }

    @Namespace private var indicatorNamespace

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(chrome.items) { item in
                let selected = chrome.selection == item.id
                if !chrome.collapsed || selected {
                    Button {
                        if chrome.collapsed {
                            chrome.expandOnly()
                        } else {
                            chrome.select(item.id)
                        }
                    } label: {
                        itemContent(item, selected: selected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .transition(
                        chrome.collapsed
                            ? .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.7)),
                                removal: .opacity.combined(with: .scale(scale: 0.7)).animation(.easeOut(duration: 0.18))
                            )
                            : .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.7)).animation(.easeOut(duration: 0.25).delay(0.08)),
                                removal: .opacity.combined(with: .scale(scale: 0.7)).animation(.easeOut(duration: 0.18))
                            )
                    )
                }
            }
        }
        .padding(.horizontal, chrome.collapsed ? 16 : 8)
        .padding(.vertical, chrome.collapsed ? 9 : 8)
        .frame(maxWidth: chrome.collapsed ? nil : .infinity)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.28), Color.clear, Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .allowsHitTesting(false)
                )
                .shadow(color: Color.black.opacity(0.20), radius: 16, y: 6)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.60), Color.white.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .padding(.horizontal, chrome.collapsed ? 0 : 16)
        .padding(.bottom, 8)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: chrome.collapsed)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: chrome.selection)
    }

    @ViewBuilder
    private func itemContent(_ item: TabChrome.TabItem, selected: Bool) -> some View {
        if chrome.collapsed {
            // Mode ringkas: ikon di kiri, label di kanan (horizontal), tanpa indikator.
            HStack(spacing: 7) {
                PIcon(
                    icon: item.icon,
                    weight: selected ? .fill : .regular,
                    color: AppColor.accent,
                    size: 16
                )
                Text(item.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                    .fixedSize()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        } else {
            // Mode penuh: vertikal ikon di atas, label di bawah, indikator garis kecil untuk aktif.
            VStack(spacing: 4) {
                ZStack {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(AppColor.accent.opacity(0.16))
                            .frame(width: 44, height: 28)
                            .matchedGeometryEffect(id: "tabCapsule", in: indicatorNamespace)
                    }
                    PIcon(
                        icon: item.icon,
                        weight: selected ? .fill : .regular,
                        color: selected ? AppColor.accent : AppColor.textSecondary,
                        size: 19
                    )
                }
                .frame(width: 44, height: 28)
                Text(item.title)
                    .font(.caption2.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? AppColor.textPrimary : AppColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
    }
}
