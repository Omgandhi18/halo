import AppKit
import Vision

/// Runs a picked item. Groups and history are handled by the wheel and never reach here.
@MainActor
struct ActionRunner {
    let terminal: String
    private static let comboStepDelay = Duration.milliseconds(150)

    func run(_ item: Item) async {
        do {
            try await perform(item)
        } catch {
            Toast.error("\(item.title): \(error.localizedDescription)")
        }
    }

    private func perform(_ item: Item) async throws {
        switch item.type {
        case .app:
            try await openApp(require(item.app, "app"))
        case .apps:
            for app in try require(item.apps, "apps") { try await openApp(app) }
        case .url:
            let raw = try require(item.url, "url").replacingOccurrences(of: "{clipboard}", with: Clip.string.urlComponentEncoded)
            guard let url = URL(string: raw), url.scheme != nil else { throw HaloError("“\(raw)” isn't a URL") }
            NSWorkspace.shared.open(url)
        case .folder:
            NSWorkspace.shared.open(try existingPath(require(item.path, "path")))
        case .terminal:
            let folder = try existingPath(require(item.path, "path"))
            try await Shell.run("/usr/bin/open", ["-a", item.app ?? terminal, folder.path])
        case .copy:
            Clip.write(try require(item.text, "text"))
            Toast.show("Copied")
        case .paste:
            try await Keyboard.paste(require(item.text, "text"))
        case .shell:
            // The clipboard goes in an env var, never into the command text, so copied text can't run as code.
            try await Shell.run("/bin/zsh", ["-lc", require(item.command, "command")], env: ["HALO_CLIPBOARD": Clip.string])
        case .applescript:
            try await Shell.run("/usr/bin/osascript", ["-e", require(item.script, "script")])
        case .shortcut:
            try await Shell.run("/usr/bin/shortcuts", ["run", require(item.shortcut, "shortcut")])
        case .keys:
            let keys = try require(item.keys, "keys")
            guard let combo = KeyCombo(keys) else { throw HaloError("can't read keys “\(keys)”") }
            try Keyboard.press(combo)
        case .clipboard:
            try applyClipboard(require(item.op, "transform"))
        case .screenshot:
            try await Screenshot.capture(item.capture ?? .selection, toFile: item.toFile ?? false)
        case .window:
            try WindowMover.move(require(item.position, "position"))
        case .combo:
            for step in try require(item.steps, "steps") {
                try await perform(step)
                try await Task.sleep(for: Self.comboStepDelay)
            }
        case .copyFiles, .copyPaths:
            pickFiles(asPaths: item.type == .copyPaths)
        case .group, .history:
            break
        }
    }

    private func require<T>(_ value: T?, _ field: String) throws -> T {
        guard let value else { throw HaloError("not set up yet, add its \(field) in Halo Settings") }
        return value
    }

    private func existingPath(_ path: String) throws -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: expanded) else { throw HaloError("\(path) doesn't exist") }
        return URL(fileURLWithPath: expanded)
    }

    private func openApp(_ name: String) async throws {
        guard let url = AppLocator.url(for: name) else { throw HaloError("can't find the app “\(name)”") }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    private func applyClipboard(_ op: ClipboardOp) throws {
        if op == .clear {
            NSPasteboard.general.clearContents()
            return Toast.show("Clipboard cleared")
        }
        switch try op.apply(to: Clip.string) {
        case .replace(let text):
            Clip.write(text)
            Toast.show(text.count > Defaults.historyTitleLength ? text.prefix(Defaults.historyTitleLength) + "…" : text)
        case .info(let text):
            Toast.show(text, symbol: "info.circle.fill")
        }
    }

    private func pickFiles(asPaths: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = asPaths
        panel.allowsMultipleSelection = true
        panel.prompt = "Copy"
        NSApp.activate()
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        if asPaths {
            Clip.write(panel.urls.map(\.path).joined(separator: "\n"))
        } else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects(panel.urls as [NSURL])
        }
        Toast.show(panel.urls.count == 1 ? "Copied \(panel.urls[0].lastPathComponent)" : "Copied \(panel.urls.count) items")
    }
}

// MARK: - Clipboard

@MainActor
enum Clip {
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static var string: String { NSPasteboard.general.string(forType: .string) ?? "" }

    /// `transient` marks the write so clipboard managers (ours included) skip it.
    static func write(_ text: String, transient: Bool = false) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if transient { pasteboard.setData(Data(), forType: transientType) }
    }

    /// Deep copy of every item and flavour, so images and files survive a restore.
    static func snapshot() -> [NSPasteboardItem] {
        (NSPasteboard.general.pasteboardItems ?? []).map { old in
            let copy = NSPasteboardItem()
            for type in old.types {
                if let data = old.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
    }

    static func restore(_ items: [NSPasteboardItem]) {
        NSPasteboard.general.clearContents()
        if !items.isEmpty { NSPasteboard.general.writeObjects(items) }
    }
}

/// Remembers recent text copies in memory only. Password-manager copies are skipped.
@MainActor
final class ClipboardHistory {
    private static let pollInterval = 0.5
    private static let skippedTypes: Set<NSPasteboard.PasteboardType> = [
        .init("org.nspasteboard.ConcealedType"), .init("org.nspasteboard.TransientType"),
    ]

    private(set) var entries: [String] = []
    var limit = Defaults.historySize
    private var lastChange = NSPasteboard.general.changeCount
    private var timer: Timer?

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    private func poll() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChange else { return }
        lastChange = pasteboard.changeCount
        guard Self.skippedTypes.isDisjoint(with: pasteboard.types ?? []),
              let text = pasteboard.string(forType: .string), !text.trimmed.isEmpty else { return }
        entries.removeAll { $0 == text }
        entries.insert(text, at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
    }
}

// MARK: - Keyboard, windows, screenshots

@MainActor
enum Keyboard {
    private static let restoreDelay = Duration.milliseconds(400)

    static func ensureTrusted() throws {
        // "AXTrustedCheckOptionPrompt" is the value of kAXTrustedCheckOptionPrompt, which Swift 6 flags as shared mutable state.
        guard AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) else {
            throw HaloError("allow Halo in System Settings → Privacy & Security → Accessibility")
        }
    }

    static func press(_ combo: KeyCombo) throws {
        try ensureTrusted()
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(combo.keyCode), keyDown: down)
            event?.flags = combo.eventFlags
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Pastes `text` into the front app, then puts the previous clipboard back.
    static func paste(_ text: String) async throws {
        try ensureTrusted()
        let saved = Clip.snapshot()
        Clip.write(text, transient: true)
        try press(KeyCombo("cmd+v")!)
        try await Task.sleep(for: restoreDelay)
        Clip.restore(saved)
    }
}

@MainActor
enum WindowMover {
    static func move(_ position: WindowPosition) throws {
        try Keyboard.ensureTrusted()
        guard let app = NSWorkspace.shared.frontmostApplication else { throw HaloError("no app in front") }
        var value: CFTypeRef?
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { throw HaloError("\(app.localizedName ?? "this app") has no window to move") }
        let window = value as! AXUIElement

        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main,
              let primary = NSScreen.screens.first else { throw HaloError("no screen") }
        let target = frame(for: position, in: screen.visibleFrame, current: size(of: window))
        // Accessibility uses a top-left origin measured from the primary screen.
        var origin = CGPoint(x: target.minX, y: primary.frame.maxY - target.maxY)
        var size = target.size
        guard let originValue = AXValueCreate(.cgPoint, &origin), let sizeValue = AXValueCreate(.cgSize, &size) else { return }
        // Size, move, size again: some apps clamp the size to the screen they're still on.
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originValue)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
    }

    /// Target frame in Cocoa coordinates (bottom-left origin).
    nonisolated static func frame(for position: WindowPosition, in v: CGRect, current: CGSize) -> CGRect {
        let w = v.width / 2, h = v.height / 2
        return switch position {
        case .left: CGRect(x: v.minX, y: v.minY, width: w, height: v.height)
        case .right: CGRect(x: v.midX, y: v.minY, width: w, height: v.height)
        case .top: CGRect(x: v.minX, y: v.midY, width: v.width, height: h)
        case .bottom: CGRect(x: v.minX, y: v.minY, width: v.width, height: h)
        case .topLeft: CGRect(x: v.minX, y: v.midY, width: w, height: h)
        case .topRight: CGRect(x: v.midX, y: v.midY, width: w, height: h)
        case .bottomLeft: CGRect(x: v.minX, y: v.minY, width: w, height: h)
        case .bottomRight: CGRect(x: v.midX, y: v.minY, width: w, height: h)
        case .maximize: v
        case .center:
            CGRect(x: v.midX - min(current.width, v.width) / 2, y: v.midY - min(current.height, v.height) / 2,
                   width: min(current.width, v.width), height: min(current.height, v.height))
        }
    }

    private static func size(of window: AXUIElement) -> CGSize {
        var value: CFTypeRef?
        var size = CGSize.zero
        if AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &value) == .success,
           let value, CFGetTypeID(value) == AXValueGetTypeID() {
            AXValueGetValue(value as! AXValue, .cgSize, &size)
        }
        return size
    }
}

@MainActor
enum Screenshot {
    static func capture(_ mode: Capture, toFile: Bool) async throws {
        var args = switch mode {
        case .selection, .text: ["-i"]
        case .window: ["-i", "-W"]
        case .screen: [String]()
        }
        if mode == .text { return try await copyText(args) }
        if toFile {
            let name = "Screenshot \(Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.omitted))).png"
            args.append(folder().appending(path: name).path)
        } else {
            args.append("-c")
        }
        // Pressing Esc in screencapture exits non-zero; that's a cancel, not an error.
        try await Shell.run("/usr/sbin/screencapture", args, check: false)
    }

    /// The folder macOS screenshots go to (Screenshot app setting), or the Desktop.
    private static func folder() -> URL {
        let custom = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")
        return URL(fileURLWithPath: ((custom ?? "~/Desktop") as NSString).expandingTildeInPath)
    }

    private static func copyText(_ args: [String]) async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "halo-ocr-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        try await Shell.run("/usr/sbin/screencapture", args + [file.path], check: false)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let observations = try await RecognizeTextRequest().perform(on: file)
        let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        guard !text.isEmpty else { return Toast.show("No text found", symbol: "text.viewfinder") }
        Clip.write(text)
        Toast.show("Copied \(text.components(separatedBy: .newlines).count) lines of text", symbol: "text.viewfinder")
    }
}

// MARK: - Processes and apps

enum Shell {
    struct Output: Sendable { let status: Int32; let stderr: String }

    /// Runs off the main thread. stdout is discarded; stderr becomes the error message.
    @discardableResult
    static func run(_ path: String, _ args: [String], env: [String: String] = [:], check: Bool = true) async throws -> Output {
        let output: Output = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = args
                process.environment = ProcessInfo.processInfo.environment.merging(env) { $1 }
                process.standardOutput = FileHandle.nullDevice
                let stderr = Pipe()
                process.standardError = stderr
                do { try process.run() } catch { return continuation.resume(throwing: error) }
                let data = stderr.fileHandleForReading.readDataToEndOfFile()  // drain before waiting so a chatty process can't block
                process.waitUntilExit()
                continuation.resume(returning: Output(status: process.terminationStatus, stderr: String(decoding: data, as: UTF8.self)))
            }
        }
        if check, output.status != 0 {
            let message = output.stderr.trimmed.components(separatedBy: .newlines).last ?? ""
            throw HaloError(message.isEmpty ? "exited with status \(output.status)" : message)
        }
        return output
    }
}

@MainActor
enum AppLocator {
    private static let folders = ["/Applications", "/Applications/Utilities", "/System/Applications",
                                  "/System/Applications/Utilities", "/System/Library/CoreServices", "~/Applications"]
    private static var icons: [String: NSImage] = [:]

    /// Accepts an app name ("Safari"), a bundle id ("com.apple.Safari") or a path.
    static func url(for app: String) -> URL? {
        let fm = FileManager.default
        if app.contains("/") {
            let path = (app as NSString).expandingTildeInPath
            return fm.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { return url }
        let bundle = app.hasSuffix(".app") ? app : app + ".app"
        return folders.lazy
            .map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath).appending(path: bundle) }
            .first { fm.fileExists(atPath: $0.path) }
    }

    static func icon(for app: String) -> NSImage? {
        if let cached = icons[app] { return cached }
        guard let url = url(for: app) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.resolvingSymlinksInPath().path)  // Safari is a link, whose icon has an arrow
        icons[app] = icon
        return icon
    }
}
