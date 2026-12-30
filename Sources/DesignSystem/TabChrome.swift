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
        if y > 60, y > lastOffset + 4 {
            if !collapsed {
                withAnimation(.easeInOut(duration: 0.2)) { collapsed = true }
            }
        } else if y < 20 || y < lastOffset - 12 {
            if collapsed {
                withAnimation(.easeInOut(duration: 0.2)) { collapsed = false }
            }
        }
        lastOffset = y
    }

    func scrollToTop() {
        if let sv = controllers[selection]?.scrollView {
            sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: -sv.adjustedContentInset.top), animated: true)
        }
        if collapsed {
            withAnimation(.easeInOut(duration: 0.2)) { collapsed = false }
        }
        lastOffset = 0
    }

    func select(_ tab: Int) {
        guard tab != selection else {
            scrollToTop()
            return
        }
        selection = tab
        lastOffset = 0
        if collapsed {
            withAnimation(.easeInOut(duration: 0.2)) { collapsed = false }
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

/// Penanda nol-tinggi di dalam ScrollView: melapor posisi gulir & menangkap UIScrollView untuk scroll-to-top.
struct ScrollPin: View {
    let controller: ScrollOffsetController

    var body: some View {
        GeometryReader { geo in
            Color.clear
                .preference(key: ScrollYKey.self, value: geo.frame(in: .named("tabScroll")).minY)
        }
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
        Button {
            chrome.goBack()
        } label: {
            HStack(spacing: 6) {
                PIcon(icon: Ph.caretLeft, weight: .bold, size: 14)
                Text("Kembali")
                    .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                    .fill(AppColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Layout.radiusL, style: .continuous)
                    .stroke(AppColor.textSecondary.opacity(0.18), lineWidth: 1)
            )
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Kembali")
    }

    @ViewBuilder
    private var tabBar: some View {
        if chrome.collapsed {
            Button {
                chrome.scrollToTop()
            } label: {
                HStack(spacing: 6) {
                    PIcon(icon: chrome.activeTab.icon, weight: .fill, color: AppColor.accent, size: 13)
                    Text(chrome.activeTab.title)
                        .font(.footnote.weight(.semibold))
                    PIcon(icon: Ph.caretUp, weight: .bold, color: AppColor.textSecondary, size: 9)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(.regularMaterial)
                )
                .overlay(
                    Capsule().stroke(AppColor.textSecondary.opacity(0.16), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.12), radius: 8, y: 3)
                .padding(.bottom, 10)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kembali ke atas, \(chrome.activeTab.title)")
            .transition(.opacity.combined(with: .scale(scale: 0.9)))
        } else {
            HStack(spacing: 0) {
                ForEach(chrome.items) { item in
                    let selected = chrome.selection == item.id
                    Button {
                        chrome.select(item.id)
                    } label: {
                        VStack(spacing: 3) {
                            PIcon(
                                icon: item.icon,
                                weight: selected ? .fill : .regular,
                                color: selected ? AppColor.accent : AppColor.textSecondary,
                                size: 20
                            )
                            Text(item.title)
                                .font(.caption2.weight(selected ? .semibold : .regular))
                                .foregroundStyle(selected ? AppColor.accent : AppColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                }
            }
            .background(
                Rectangle()
                    .fill(.regularMaterial)
                    .ignoresSafeArea(edges: .bottom)
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(AppColor.textSecondary.opacity(0.14))
                    .frame(height: 0.5)
            }
            .transition(.opacity)
        }
    }
}
