import Foundation

struct HaloConfig: Codable {
    var radius: Double?
    var theme: Theme?
    var terminal: String?
    var historySize: Int?
    var menus: [Menu]
}

struct Menu: Codable, Identifiable {
    var id = UUID()  // for the settings UI only, never saved
    var name: String
    var hotkey: String?
    var items: [Item]

    private enum CodingKeys: CodingKey { case name, hotkey, items }
}

enum ItemType: String, Codable, CaseIterable {
    case app, apps, url, folder, terminal, paste, copy, shell, applescript, shortcut, keys
    case clipboard, history, screenshot, window, group, combo, copyFiles, copyPaths
}

enum Capture: String, Codable, CaseIterable { case selection, window, screen, text }

enum WindowPosition: String, Codable, CaseIterable {
    case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight, maximize, center
}

/// One slice of a wheel. Which optional fields matter depends on `type` (see README).
struct Item: Codable, Identifiable {
    var id = UUID()  // for the settings UI only, never saved
    var title: String
    var type: ItemType
    var icon: String? = nil
    var app: String? = nil
    var apps: [String]? = nil
    var url: String? = nil
    var path: String? = nil
    var text: String? = nil
    var command: String? = nil
    var script: String? = nil
    var shortcut: String? = nil
    var keys: String? = nil
    var op: ClipboardOp? = nil
    var capture: Capture? = nil
    var toFile: Bool? = nil
    var position: WindowPosition? = nil
    var items: [Item]? = nil
    var steps: [Item]? = nil

    private enum CodingKeys: CodingKey {
        case title, type, icon, app, apps, url, path, text, command, script, shortcut, keys
        case op, capture, toFile, position, items, steps
    }
}

extension [Item] {
    /// Looks through groups and combos too.
    func find(_ id: Item.ID) -> Item? {
        for item in self {
            if item.id == id { return item }
            if let nested = item.items?.find(id) ?? item.steps?.find(id) { return nested }
        }
        return nil
    }

    /// Puts one item where another is, shifting the rest. False if either isn't in this list.
    @discardableResult
    mutating func move(_ id: Item.ID, onto target: Item.ID) -> Bool {
        guard let from = firstIndex(where: { $0.id == id }), let to = firstIndex(where: { $0.id == target }) else { return false }
        insert(remove(at: from), at: to)
        return true
    }

    mutating func replace(_ new: Item) {
        for i in indices {
            if self[i].id == new.id {
                self[i] = new
                return
            }
            self[i].items?.replace(new)
            self[i].steps?.replace(new)
        }
    }
}

enum Defaults {
    static let terminal = "Terminal"
    static let historySize = 8
    static let historyTitleLength = 40
}

struct HaloError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum ConfigStore {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/halo/config.json")
        .resolvingSymlinksInPath()  // saving atomically would otherwise replace a symlinked dotfile

    /// Loads the config, writing the starter config first if none exists. Never overwrites an existing file.
    static func load() throws -> HaloConfig {
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(starter.utf8).write(to: url)
        }
        let config = try JSONDecoder().decode(HaloConfig.self, from: Data(contentsOf: url))
        guard !config.menus.isEmpty else { throw HaloError("add at least one menu") }
        return config
    }

    static func encode(_ config: HaloConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(config)
    }

    static func save(_ config: HaloConfig) throws {
        try encode(config).write(to: url, options: .atomic)
    }

    static func modificationDate() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    static func describe(_ error: Error) -> String {
        guard let error = error as? DecodingError else { return error.localizedDescription }
        func path(_ context: DecodingError.Context) -> String {
            context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
        }
        switch error {
        case .keyNotFound(let key, let context):
            return "missing “\(key.stringValue)” at \(path(context))"
        case .typeMismatch(_, let context), .valueNotFound(_, let context):
            return "\(path(context)): \(context.debugDescription)"
        case .dataCorrupted(let context):
            let detail = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
            return [path(context), detail ?? context.debugDescription].filter { !$0.isEmpty }.joined(separator: ": ")
        @unknown default:
            return error.localizedDescription
        }
    }

    static let starter = """
    {
      "radius": 150,
      "terminal": "Ghostty",
      "historySize": 8,
      "menus": [
        {
          "name": "Apps",
          "hotkey": "ctrl+space",
          "items": [
            { "title": "Finder", "type": "app", "app": "Finder" },
            { "title": "Chrome", "type": "app", "app": "Google Chrome" },
            { "title": "Xcode", "type": "app", "app": "Xcode" },
            { "title": "VS Code", "type": "app", "app": "Visual Studio Code" },
            { "title": "Ghostty", "type": "app", "app": "Ghostty" },
            { "title": "Slack", "type": "app", "app": "Slack" },
            { "title": "Claude", "type": "app", "app": "Claude" },
            { "title": "Dev", "type": "group", "icon": "hammer", "items": [
              { "title": "Documents", "type": "terminal", "path": "~/Documents" },
              { "title": "New UUID", "type": "clipboard", "op": "uuid" },
              { "title": "Timestamp", "type": "clipboard", "op": "timestamp", "icon": "clock" },
              { "title": "Format JSON", "type": "clipboard", "op": "jsonFormat", "icon": "curlybraces" },
              { "title": "Minify JSON", "type": "clipboard", "op": "jsonMinify", "icon": "arrow.down.right.and.arrow.up.left" },
              { "title": "Base64 Encode", "type": "clipboard", "op": "base64Encode", "icon": "lock.doc" },
              { "title": "Base64 Decode", "type": "clipboard", "op": "base64Decode", "icon": "lock.open" },
              { "title": "GitHub", "type": "url", "url": "https://github.com/search?q={clipboard}", "icon": "chevron.left.forwardslash.chevron.right" }
            ]}
          ]
        },
        {
          "name": "Clipboard",
          "hotkey": "ctrl+opt+v",
          "items": [
            { "title": "History", "type": "history" },
            { "title": "Google", "type": "url", "url": "https://www.google.com/search?q={clipboard}", "icon": "magnifyingglass" },
            { "title": "Ask Claude", "type": "url", "url": "https://claude.ai/new?q={clipboard}", "icon": "sparkles" },
            { "title": "Plain Text", "type": "clipboard", "op": "plainText", "icon": "textformat" },
            { "title": "Clean Link", "type": "clipboard", "op": "cleanLink", "icon": "link" },
            { "title": "Case", "type": "group", "icon": "textformat.size", "items": [
              { "title": "UPPERCASE", "type": "clipboard", "op": "uppercase", "icon": "textformat.size.larger" },
              { "title": "lowercase", "type": "clipboard", "op": "lowercase", "icon": "textformat.size.smaller" },
              { "title": "Title Case", "type": "clipboard", "op": "titleCase", "icon": "textformat" },
              { "title": "camelCase", "type": "clipboard", "op": "camelCase", "icon": "character.cursor.ibeam" },
              { "title": "snake_case", "type": "clipboard", "op": "snakeCase", "icon": "underline" },
              { "title": "kebab-case", "type": "clipboard", "op": "kebabCase", "icon": "minus" },
              { "title": "slug", "type": "clipboard", "op": "slugify", "icon": "link.badge.plus" }
            ]},
            { "title": "Screen Text", "type": "screenshot", "capture": "text", "icon": "text.viewfinder" },
            { "title": "Count", "type": "clipboard", "op": "count", "icon": "number" }
          ]
        },
        {
          "name": "System",
          "items": [
            { "title": "Left Half", "type": "window", "position": "left", "icon": "rectangle.lefthalf.filled" },
            { "title": "Right Half", "type": "window", "position": "right", "icon": "rectangle.righthalf.filled" },
            { "title": "Maximize", "type": "window", "position": "maximize", "icon": "rectangle.fill" },
            { "title": "Center", "type": "window", "position": "center", "icon": "rectangle.center.inset.filled" },
            { "title": "Screenshot", "type": "screenshot", "capture": "selection" },
            { "title": "Dark Mode", "type": "applescript", "icon": "circle.lefthalf.filled",
              "script": "tell application \\"System Events\\" to tell appearance preferences to set dark mode to not dark mode" },
            { "title": "Mute", "type": "applescript", "icon": "speaker.slash",
              "script": "set volume output muted not (output muted of (get volume settings))" },
            { "title": "Lock", "type": "keys", "keys": "ctrl+cmd+q", "icon": "lock" },
            { "title": "Sleep", "type": "shell", "command": "pmset sleepnow", "icon": "moon.zzz" }
          ]
        }
      ]
    }

    """
}

extension Item {
    static func historyEntry(_ text: String, index: Int) -> Item {
        let firstLine = text.trimmed.components(separatedBy: .newlines).first ?? ""
        let title = firstLine.count > Defaults.historyTitleLength
            ? firstLine.prefix(Defaults.historyTitleLength) + "…" : firstLine
        return Item(title: String(title), type: .copy, icon: "\(index + 1).circle", text: text)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// Percent-encodes everything except RFC 3986 unreserved characters, safe inside a query value.
    var urlComponentEncoded: String { addingPercentEncoding(withAllowedCharacters: Self.unreserved) ?? self }
}
