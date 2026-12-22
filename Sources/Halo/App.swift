import AppKit
import SwiftUI

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let settingsSize = NSSize(width: 820, height: 680)

    private let history = ClipboardHistory()
    private lazy var wheel = WheelController(history: history)
    private let store = SettingsStore()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var registeredHotkeys: [String?]?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The unit tests load inside the app; don't take over hotkeys or write a config there.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        // Curly quotes, long dashes and "…" typed into a command or script would break it.
        for key in ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled", "NSAutomaticTextReplacementEnabled"] {
            UserDefaults.standard.set(false, forKey: key)
        }
        history.start()
        wheel.onRun = { [weak self] item in self?.run(item) }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem?.button?.image = NSImage(resource: .menuBarIcon)
        statusItem?.button?.setAccessibilityLabel("Halo")
        NSApp.mainMenu = makeMainMenu()
        store.onChange = { [weak self] in self?.apply() }
        store.load()
        reportLoad()
        if CommandLine.arguments.contains("--show") { wheel.show(menu: 0) }
        if CommandLine.arguments.contains("--settings") { openSettings() }
    }

    func applicationWillTerminate(_ notification: Notification) { store.saveNow() }

    /// Opening Halo again from Finder or Spotlight shows Settings, since there is no Dock icon to click.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    private func run(_ item: Item) {
        let runner = ActionRunner(terminal: store.config.terminal ?? Defaults.terminal)
        Task {
            try? await Task.sleep(for: Layout.runDelay)
            await runner.run(item)
        }
    }

    // MARK: - Settings

    /// Pushes the current settings into the running app.
    private func apply() {
        let config = store.config
        wheel.menus = config.menus
        wheel.model.radius = config.radius ?? Layout.defaultRadius
        wheel.model.theme = store.theme
        history.limit = config.historySize ?? Defaults.historySize
        let hotkeys = config.menus.map(\.hotkey)
        if hotkeys != registeredHotkeys {
            registerHotkeys(config.menus)
            registeredHotkeys = hotkeys
        }
        rebuildMenu()
    }

    private func reloadIfChanged() {
        if store.reloadIfChanged() { reportLoad() }
    }

    private func reportLoad() {
        if let error = store.loadError { Toast.error("Config error: \(error)") }
        rebuildMenu()
    }

    @objc private func openSettings() {
        store.reloadIfChanged()
        let window = settingsWindow ?? makeSettingsWindow()
        settingsWindow = window
        NSApp.setActivationPolicy(.regular)  // a Dock icon and menu bar while Settings is open
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeSettingsWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(store: store)))
        window.title = "Halo Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.setContentSize(Self.settingsSize)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("Settings")
        return window
    }

    func windowDidBecomeKey(_ notification: Notification) { store.reloadIfChanged() }

    func windowWillClose(_ notification: Notification) { NSApp.setActivationPolicy(.accessory) }

    private func registerHotkeys(_ menus: [Menu]) {
        HotkeyCenter.shared.unregisterAll()
        var problems: [String] = []
        for (index, menu) in menus.enumerated() {
            guard let text = menu.hotkey else { continue }
            guard let combo = KeyCombo(text) else {
                problems.append("“\(text)” isn't a key combo")
                continue
            }
            let registered = HotkeyCenter.shared.register(combo) { [weak self] pressed in
                guard let self else { return }
                if pressed && !wheel.isVisible { reloadIfChanged() }
                wheel.hotkey(menu: index, pressed: pressed)
            }
            if !registered { problems.append("\(text) is already taken by another app") }
        }
        if !problems.isEmpty { Toast.error(problems.joined(separator: "\n")) }
    }

    // MARK: - Menu bar

    private func rebuildMenu() {
        let menu = NSMenu()
        for (index, wheelMenu) in store.config.menus.enumerated() {
            let hotkey = wheelMenu.hotkey.map { KeyCombo($0)?.display ?? $0 }
            let title = hotkey.map { "\(wheelMenu.name)   \($0)" } ?? wheelMenu.name
            addItem(to: menu, title, #selector(openMenu(_:))).tag = index
        }
        if store.loadError != nil { menu.addItem(withTitle: "Config has an error", action: nil, keyEquivalent: "") }
        menu.addItem(.separator())
        addItem(to: menu, "Settings…", #selector(openSettings), key: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Halo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem?.menu = menu
    }

    /// Shown while Settings is open. Without an Edit menu, ⌘C and ⌘V do nothing in text fields.
    private func makeMainMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "About Halo", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        addItem(to: app, "Settings…", #selector(openSettings), key: ",")
        app.addItem(.separator())
        app.addItem(withTitle: "Quit Halo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")

        let main = NSMenu()
        for submenu in [app, edit, window] {
            main.addItem(withTitle: submenu.title, action: nil, keyEquivalent: "").submenu = submenu
        }
        return main
    }

    @discardableResult
    private func addItem(to menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func openMenu(_ sender: NSMenuItem) {
        let index = sender.tag
        DispatchQueue.main.async { self.wheel.show(menu: index) }  // after the status menu finishes closing
    }
}
