import AppKit
import Carbon.HIToolbox
import SwiftUI

enum Layout {
    static let defaultRadius = 150.0
    static let radii = 110.0...220.0
    static let innerRatio = 0.36       // centre disc, as a share of the outer radius
    static let deadZoneRatio = 0.25    // pointer this close to the centre picks nothing
    static let margin = 24.0           // panel padding around the wheel
    static let ringInset = 5.0
    static let wedgeGap = 0.02         // radians trimmed from each side of a wedge
    static let iconSize = 30.0
    static let labelWidth = 66.0
    static let runDelay = Duration.milliseconds(90)  // let focus return to the previous app first
    static let trackingInterval = 1.0 / 60
}

enum WheelGeometry {
    /// Wedge under a point given relative to the centre (y up), or nil inside the dead zone. Wedge 0 sits at 12 o'clock.
    static func index(dx: Double, dy: Double, count: Int, deadZone: Double) -> Int? {
        guard count > 0, hypot(dx, dy) >= deadZone else { return nil }
        var angle = atan2(dx, dy)  // clockwise from 12 o'clock
        if angle < 0 { angle += 2 * .pi }
        let slice = 2 * .pi / Double(count)
        return Int((angle + slice / 2) / slice) % count
    }

    /// Centre of wedge `i`, in radians clockwise from 12 o'clock.
    static func angle(of i: Int, count: Int) -> Double { 2 * .pi * Double(i) / Double(max(count, 1)) }
}

final class WheelPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
@Observable
final class WheelModel {
    var items: [Item] = []
    var highlighted: Int?
    var title = ""
    var hint = ""
    var menuIndex = 0
    var menuCount = 1
    var showsDots = false
    var appeared = false
    var radius = Layout.defaultRadius
    var theme = Theme()
}

/// Shows the wheel and turns pointer, key and hotkey input into a picked item.
@MainActor
final class WheelController {
    private struct Level { let title: String; let items: [Item] }

    let model = WheelModel()
    var menus: [Menu] = []
    var onRun: (Item) -> Void = { _ in }

    private let history: ClipboardHistory
    private lazy var panel = makePanel()
    private var levels: [Level] = []
    private var holding = false
    private var mouseMoved = false
    private var lastMouse = NSPoint.zero
    private var center = NSPoint.zero
    private var timer: Timer?
    private var monitors: [Any] = []

    init(history: ClipboardHistory) { self.history = history }

    var isVisible: Bool { panel.isVisible }

    /// Hold the hotkey, point, release to run. A quick tap leaves the wheel open for clicks and keys.
    func hotkey(menu: Int, pressed: Bool) {
        if pressed {
            if holding { return }
            if isVisible { hide(); return }
            show(menu: menu)
            holding = true
        } else if holding {
            holding = false
            if mouseMoved, let i = model.highlighted { activate(i) }
        }
    }

    func show(menu index: Int) {
        guard !menus.isEmpty else { return }
        if isVisible { hide() }
        setMenu(min(max(index, 0), menus.count - 1))

        let mouse = NSEvent.mouseLocation
        let half = model.radius + Layout.margin
        var c = mouse
        if let frame = (NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)?.visibleFrame {
            c.x = min(max(c.x, frame.minX + half), frame.maxX - half)
            c.y = min(max(c.y, frame.minY + half), frame.maxY - half)
        }
        center = c
        // Art may stick out further than the wheel's own margin; near a screen edge it just runs off screen.
        let reach = model.theme.art == nil ? half : model.radius + max(Layout.margin, ArtView.margin(radius: model.radius))
        panel.setFrame(NSRect(x: c.x - reach, y: c.y - reach, width: reach * 2, height: reach * 2), display: true)
        panel.appearance = model.theme.mode.appearance
        model.appeared = false
        panel.orderFrontRegardless()
        panel.makeKey()
        startTracking()
        Task { self.model.appeared = true }
    }

    func hide() {
        timer?.invalidate()
        timer = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        holding = false
        panel.orderOut(nil)
        model.appeared = false  // stops the art's animation
    }

    // MARK: - Navigation

    private func setMenu(_ index: Int) {
        model.menuIndex = index
        model.menuCount = menus.count
        levels = [Level(title: menus[index].name, items: menus[index].items)]
        applyLevel()
    }

    private func applyLevel() {
        guard let level = levels.last else { return }
        model.items = level.items
        model.highlighted = nil
        model.title = level.title
        model.showsDots = levels.count == 1 && menus.count > 1
        model.hint = levels.count > 1 ? "esc to go back" : (menus.count > 1 ? "tab to switch" : "")
        mouseMoved = false
        lastMouse = NSEvent.mouseLocation
    }

    private func activate(_ i: Int) {
        guard model.items.indices.contains(i) else { return }
        let item = model.items[i]
        switch item.type {
        case .group:
            guard let items = item.items, !items.isEmpty else { return Toast.error("“\(item.title)” has no items") }
            levels.append(Level(title: item.title, items: items))
            applyLevel()
        case .history:
            guard !history.entries.isEmpty else { return Toast.show("Clipboard history is empty", symbol: "clipboard") }
            levels.append(Level(title: item.title, items: history.entries.enumerated().map { Item.historyEntry($1, index: $0) }))
            applyLevel()
        default:
            hide()
            onRun(item)
        }
    }

    private func back() {
        if levels.count > 1 {
            levels.removeLast()
            applyLevel()
        } else {
            hide()
        }
    }

    private func switchMenu(_ delta: Int) {
        guard levels.count == 1, menus.count > 1 else { return }
        setMenu((model.menuIndex + delta + menus.count) % menus.count)
    }

    private func step(_ delta: Int) {
        let n = model.items.count
        guard n > 0 else { return }
        let start = model.highlighted ?? (delta > 0 ? -1 : 0)
        model.highlighted = (start + delta + n) % n
    }

    // MARK: - Input

    private func startTracking() {
        timer = Timer.scheduledTimer(withTimeInterval: Layout.trackingInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackMouse() }
        }
        let keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let code = Int(event.keyCode), shift = event.modifierFlags.contains(.shift)
            let repeated = event.isARepeat, chars = event.charactersIgnoringModifiers
            MainActor.assumeIsolated { self?.handleKey(code: code, shift: shift, repeated: repeated, chars: chars) }
            return nil
        }
        let clicks = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let right = event.type == .rightMouseDown
            MainActor.assumeIsolated { self?.handleClick(right: right) }
            return nil
        }
        let outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
        monitors = [keys, clicks, outside].compactMap { $0 }
    }

    private func trackMouse() {
        let m = NSEvent.mouseLocation
        guard m != lastMouse else { return }  // leave keyboard picks alone until the pointer moves
        lastMouse = m
        mouseMoved = true
        model.highlighted = WheelGeometry.index(dx: m.x - center.x, dy: m.y - center.y, count: model.items.count,
                                                deadZone: model.radius * Layout.deadZoneRatio)
    }

    private func handleClick(right: Bool) {
        let m = NSEvent.mouseLocation
        let dx = m.x - center.x, dy = m.y - center.y, distance = hypot(dx, dy)
        if right || distance > model.radius { return hide() }
        if distance < model.radius * Layout.innerRatio { return back() }
        if let i = WheelGeometry.index(dx: dx, dy: dy, count: model.items.count, deadZone: 0) { activate(i) }
    }

    private func handleKey(code: Int, shift: Bool, repeated: Bool, chars: String?) {
        switch code {
        case kVK_LeftArrow, kVK_UpArrow: step(-1)
        case kVK_RightArrow, kVK_DownArrow: step(1)
        // Tab and Esc must work while the hotkey is still held (hold ⌥Space, press Tab).
        case kVK_Tab where !repeated: switchMenu(shift ? -1 : 1)
        case kVK_Escape where !repeated, kVK_Delete where !repeated: back()
        case _ where repeated || holding: break  // a held hotkey must not fire Return/Space/digits
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            if let i = model.highlighted { activate(i) }
        default:
            if let digit = chars.flatMap({ Int($0) }), model.items.indices.contains(digit - 1) { activate(digit - 1) }
        }
    }

    private func makePanel() -> WheelPanel {
        let panel = WheelPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let host = NSHostingView(rootView: WheelView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        return panel
    }
}

// MARK: - Drawing

struct WheelView: View {
    let model: WheelModel
    var isAnimated = true
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let outer = model.radius
        let inner = outer * Layout.innerRatio
        let count = model.items.count
        let slice = 2 * Double.pi / Double(max(count, 1))
        let iconRadius = (outer + inner) / 2
        let theme = model.theme

        ZStack {
            WheelBackdrop(theme: theme, radius: outer, count: count, highlighted: model.highlighted, isAnimated: isAnimated && model.appeared) {
                if let i = model.highlighted, model.items.indices.contains(i) {
                    let mid = WheelGeometry.angle(of: i, count: count)
                    let wedge = Wedge(start: mid - slice / 2 + Layout.wedgeGap, end: mid + slice / 2 - Layout.wedgeGap,
                                      inner: inner + Layout.ringInset, outer: outer - Layout.ringInset)
                    (theme.art?.highlightShape(wedge, count: count) ?? AnyShape(wedge))
                        .fill(theme.accentColor(colorScheme).opacity(theme.art == nil ? 0.55 : 0.9))
                        .id(i)
                }
            }
            ForEach(Array(model.items.enumerated()), id: \.offset) { i, item in
                let mid = WheelGeometry.angle(of: i, count: count)
                let selected = model.highlighted == i
                VStack(spacing: 3) {
                    ItemIcon(item: item, isPixelated: theme.art == .pixel).frame(width: theme.iconSize, height: theme.iconSize)
                    if theme.showLabels {
                        Text(item.title)
                            .font(theme.art?.font(size: 9.5) ?? .system(size: 9.5, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: Layout.labelWidth)
                    }
                }
                .scaleEffect(selected ? 1.12 : 1)
                .offset(x: iconRadius * sin(mid), y: -iconRadius * cos(mid))
            }
            if theme.art == nil {
                Circle()
                    .strokeBorder(.primary.opacity(0.18), lineWidth: 1)
                    .frame(width: inner * 2, height: inner * 2)
            }
            VStack(spacing: 4) {
                Text(model.highlighted.flatMap { model.items.indices.contains($0) ? model.items[$0].title : nil } ?? model.title)
                    .font(theme.art?.font(size: 13) ?? .system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                if !model.hint.isEmpty {
                    Text(model.hint).font(theme.art?.font(size: 9) ?? .system(size: 9)).foregroundStyle(.secondary)
                }
                if model.showsDots {
                    HStack(spacing: 4) {
                        ForEach(0..<model.menuCount, id: \.self) { i in
                            Circle().fill(i == model.menuIndex ? Color.primary : Color.secondary.opacity(0.4)).frame(width: 5, height: 5)
                        }
                    }
                }
            }
            .frame(width: inner * 2 - 18)
            .environment(\.colorScheme, theme.art?.centerScheme ?? colorScheme)
        }
        .frame(width: outer * 2, height: outer * 2)
        .scaleEffect(model.appeared ? 1 : 0.85)
        .opacity(model.appeared ? 1 : 0)
        .animation(.spring(duration: 0.25, bounce: 0.25), value: model.appeared)
        .animation(.easeOut(duration: 0.1), value: model.highlighted)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The disc with its art, and `highlight` between what's printed on it and what sits on its rim.
struct WheelBackdrop<Highlight: View>: View {
    private static var artOnGlass: Double { 0.6 }  // lets glass show through the printed layer
    private static var tintOnLightGlass: Double { 0.35 }  // light glass turns a pale tint vivid, hiding the highlight

    let theme: Theme
    let radius: Double
    let count: Int
    let highlighted: Int?
    let isAnimated: Bool
    @ViewBuilder let highlight: Highlight
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            art(.back)
            disc.frame(width: radius * 2, height: radius * 2)
            art(.disc).opacity(theme.background == .solid ? 1 : Self.artOnGlass)
            highlight.frame(width: radius * 2, height: radius * 2)
            art(.front)
        }
        .frame(width: radius * 2, height: radius * 2)
    }

    @ViewBuilder
    private func art(_ layer: Art.Layer) -> some View {
        if let art = theme.art {
            ArtView(art: art, layer: layer, radius: radius, count: count, highlighted: highlighted, isAnimated: isAnimated)
        }
    }

    private var glassTint: Color? {
        theme.tintColor(colorScheme)?.opacity(colorScheme == .light ? Self.tintOnLightGlass : 1)
    }

    @ViewBuilder
    private var disc: some View {
        let shape = theme.art?.discShape(count: count) ?? AnyShape(Circle())
        switch theme.background {
        case .glass: Color.clear.glassEffect(.regular.tint(glassTint), in: shape)
        case .clear: Color.clear.glassEffect(.clear.tint(glassTint), in: shape)
        case .solid:
            shape
                .fill(theme.tintColor(colorScheme) ?? Color(nsColor: .windowBackgroundColor))
                .stroke(.primary.opacity(theme.art == nil ? 0.12 : 0), lineWidth: 1)
        }
    }
}

/// An annular slice; angles in radians clockwise from 12 o'clock.
struct Wedge: Shape {
    var start: Double, end: Double, inner: Double, outer: Double
    var petals: Int?  // follows the rim of a Flower with this many petals
    private static let segments = 32

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        func point(_ t: Int, _ r: Double) -> CGPoint {
            let a = start + (end - start) * Double(t) / Double(Self.segments)
            let r = r == outer ? r * (petals.map { Flower.rim(at: a, petals: $0) } ?? 1) : r
            return CGPoint(x: c.x + r * sin(a), y: c.y - r * cos(a))
        }
        var path = Path()
        path.move(to: point(0, inner))
        for t in 0...Self.segments { path.addLine(to: point(t, outer)) }
        for t in (0...Self.segments).reversed() { path.addLine(to: point(t, inner)) }
        path.closeSubpath()
        return path
    }
}

struct ItemIcon: View {
    let item: Item
    var isPixelated = false

    var body: some View {
        if item.icon == nil, item.type == .app || item.type == .apps,
           let app = item.app ?? item.apps?.first, let image = AppLocator.icon(for: app) {
            Image(nsImage: isPixelated ? PixelArt.icon(image, key: "app:" + app) : image).resizable().interpolation(isPixelated ? .none : .high)
        } else if isPixelated, let image = NSImage(systemSymbolName: item.icon ?? item.type.defaultSymbol, accessibilityDescription: nil) {
            Image(nsImage: PixelArt.icon(image, key: "symbol:" + (item.icon ?? item.type.defaultSymbol))).resizable().interpolation(.none).scaledToFit().padding(3)
        } else {
            Image(systemName: item.icon ?? item.type.defaultSymbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.medium)
                .padding(5)
        }
    }
}

extension ItemType {
    var defaultSymbol: String {
        switch self {
        case .app: "app"
        case .apps: "square.grid.3x3"
        case .url: "globe"
        case .folder: "folder"
        case .terminal: "terminal"
        case .paste: "doc.on.clipboard"
        case .copy: "doc.on.doc"
        case .shell: "chevron.left.forwardslash.chevron.right"
        case .applescript: "applescript"
        case .shortcut: "square.2.layers.3d"
        case .keys: "keyboard"
        case .clipboard: "wand.and.stars"
        case .history: "clock.arrow.circlepath"
        case .screenshot: "camera.viewfinder"
        case .window: "macwindow"
        case .group: "square.grid.2x2"
        case .combo: "square.stack.3d.up"
        case .copyFiles: "doc.badge.plus"
        case .copyPaths: "folder.badge.plus"
        }
    }
}
