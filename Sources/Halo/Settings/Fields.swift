import SwiftUI
import UniformTypeIdentifiers

extension Binding {
    /// Shows `fallback` while the stored value is nil.
    func or<T: Sendable>(_ fallback: T) -> Binding<T> where Value == T? {
        Binding<T>(get: { wrappedValue ?? fallback }, set: { wrappedValue = $0 })
    }
}

// MARK: - Apps and folders

struct AppLabel: View {
    let app: String

    var body: some View {
        if let icon = AppLocator.icon(for: app) {
            Label { Text(AppLocator.url(for: app)?.deletingPathExtension().lastPathComponent ?? app) } icon: {
                Image(nsImage: icon).resizable().frame(width: 18, height: 18)
            }
        } else {
            Label("\(app) (not found)", systemImage: "questionmark.app").foregroundStyle(.red)
        }
    }
}

struct AppField: View {
    let label: String
    @Binding var app: String
    var emptyLabel = "None"

    var body: some View {
        LabeledContent(label) {
            if app.isEmpty { Text(emptyLabel) } else { AppLabel(app: app) }
            Button("Choose…") { if let chosen = AppLocator.choose() { app = chosen } }
        }
    }
}

struct FolderField: View {
    @Binding var path: String?

    var body: some View {
        LabeledContent("Folder") {
            Text(path ?? "None").lineLimit(1).truncationMode(.middle)
            Button("Choose…", action: choose)
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        path = (url.path as NSString).abbreviatingWithTildeInPath
    }
}

extension AppLocator {
    /// Asks for an app. Returns its name when that is enough to find it again, otherwise its path.
    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        guard panel.runModal() == .OK, let chosen = panel.url else { return nil }
        let name = chosen.deletingPathExtension().lastPathComponent
        return url(for: name)?.standardizedFileURL.path == chosen.standardizedFileURL.path ? name : chosen.path
    }
}

// MARK: - Keys

/// A button that turns the next key press into a combo. `record` returns a problem to show, or nil to accept.
struct KeyRecorder: View {
    let current: String?
    let record: (KeyCombo) -> String?
    @State private var monitor: Any?
    @State private var problem: String?

    var body: some View {
        if let problem { Text(problem).foregroundStyle(.red) }
        Button(monitor == nil ? current.flatMap { KeyCombo($0) }?.display ?? "Record…" : "Press keys, or Esc") {
            if monitor == nil { start() } else { stop() }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        problem = nil
        HotkeyCenter.shared.isPaused = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let code = event.keyCode, modifiers = event.modifierFlags
            MainActor.assumeIsolated { handle(code: code, modifiers: modifiers) }
            return nil
        }
    }

    private func handle(code: UInt16, modifiers: NSEvent.ModifierFlags) {
        stop()
        guard let combo = KeyCombo(keyCode: code, modifiers: modifiers) else {
            problem = "Halo can't use that key"
            return
        }
        if combo == KeyCombo("esc") { return }
        problem = record(combo)
    }

    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        HotkeyCenter.shared.isPaused = false
    }
}

// MARK: - Icons

struct IconPicker: View {
    private static let columns = Array(repeating: GridItem(.fixed(34), spacing: 6), count: 8)
    private static let symbols = [
        "star", "heart", "bolt", "sparkles", "flame", "leaf", "moon", "sun.max",
        "house", "building.2", "briefcase", "cart", "creditcard", "gift", "gamecontroller", "airplane",
        "hammer", "wrench.and.screwdriver", "terminal", "curlybraces", "chevron.left.forwardslash.chevron.right", "ladybug", "cpu", "server.rack",
        "folder", "doc", "doc.text", "doc.on.doc", "clipboard", "tray", "archivebox", "trash",
        "globe", "link", "magnifyingglass", "bookmark", "envelope", "message", "phone", "video",
        "camera", "photo", "text.viewfinder", "music.note", "play", "speaker.wave.2", "speaker.slash", "mic",
        "calendar", "clock", "timer", "bell", "checkmark.circle", "list.bullet", "pencil", "paintbrush",
        "lock", "key", "person", "person.2", "gearshape", "power", "keyboard", "display",
        "rectangle.lefthalf.filled", "rectangle.righthalf.filled", "rectangle.fill", "square.grid.2x2", "textformat", "number", "wand.and.stars", "circle.lefthalf.filled",
    ]

    @Binding var item: Item
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: { ItemIcon(item: item).frame(width: 24, height: 24) }
            .accessibilityLabel("Change icon")
            .popover(isPresented: $isOpen) { picker }
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Self.columns, spacing: 6) {
                ForEach(Self.symbols, id: \.self) { symbol in
                    Button { choose(symbol) } label: {
                        Image(systemName: symbol)
                            .frame(width: 34, height: 30)
                            .background(item.icon == symbol ? Color.accentColor.opacity(0.3) : .clear, in: .rect(cornerRadius: 6))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(symbol)
                }
            }
            HStack {
                TextField("Any SF Symbol name", text: Binding(get: { item.icon ?? "" }, set: { item.icon = $0.isEmpty ? nil : $0 }))
                    .textFieldStyle(.roundedBorder)
                Button("Use Default") { choose(nil) }
            }
            if let icon = item.icon, NSImage(systemSymbolName: icon, accessibilityDescription: nil) == nil {
                Text("There's no symbol with this name").font(.caption).foregroundStyle(.red)
            }
        }
        .padding(14)
        .frame(width: 344)
    }

    private func choose(_ symbol: String?) {
        item.icon = symbol
        isOpen = false
    }
}
