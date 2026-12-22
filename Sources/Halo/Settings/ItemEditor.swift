import SwiftUI

struct ItemEditor: View {
    @Binding var item: Item
    let isStep: Bool
    @Binding var path: [ItemRoute]

    var body: some View {
        Form {
            Section {
                TextField("Title", text: $item.title)
                LabeledContent("Icon") { IconPicker(item: $item) }
                Picker("Action", selection: Binding(get: { item.type }, set: { item.change(to: $0) })) {
                    ForEach(ItemType.choices(inCombo: isStep), id: \.self) { Label($0.name, systemImage: $0.defaultSymbol) }
                }
            } footer: {
                Text(item.type.help)
            }
            fields
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var fields: some View {
        switch item.type {
        case .app:
            Section { AppField(label: "App", app: chosenApp) }
        case .apps:
            AppList(apps: $item.apps.or([]))
        case .url:
            Section { TextField("Link", text: $item.url.or(""), prompt: Text("https://example.com/search?q={clipboard}")) }
        case .folder:
            Section { FolderField(path: $item.path) }
        case .terminal:
            Section {
                FolderField(path: $item.path)
                AppField(label: "Terminal", app: $item.app.or(""), emptyLabel: "Same as General")
                if item.app != nil { Button("Use the Terminal from General") { item.app = nil } }
            }
        case .paste, .copy:
            CodeField(label: "Text", text: $item.text.or(""), monospaced: false)
        case .shell:
            CodeField(label: "Command", text: $item.command.or(""), monospaced: true)
        case .applescript:
            CodeField(label: "Script", text: $item.script.or(""), monospaced: true)
        case .shortcut:
            Section { TextField("Shortcut name", text: $item.shortcut.or("")) }
        case .keys:
            keysField
        case .clipboard:
            Section { ChoicePicker(label: "Transform", selection: $item.op.or(.uppercase)) }
        case .screenshot:
            Section {
                ChoicePicker(label: "Capture", selection: $item.capture.or(.selection))
                if item.capture != .text { Toggle("Save to a file instead of the clipboard", isOn: $item.toFile.or(false)) }
            }
        case .window:
            Section { ChoicePicker(label: "Position", selection: $item.position.or(.left)) }
        case .group:
            ItemList(title: "Slices", isSteps: false, items: $item.items.or([]), path: $path)
        case .combo:
            ItemList(title: "Steps", isSteps: true, items: $item.steps.or([]), path: $path)
        case .history, .copyFiles, .copyPaths:
            EmptyView()
        }
    }

    /// Picking an app also names a slice that still has its placeholder title.
    private var chosenApp: Binding<String> {
        Binding(get: { item.app ?? "" }, set: { app in
            if item.title.isEmpty || item.title == ItemType.app.name {
                item.title = AppLocator.url(for: app)?.deletingPathExtension().lastPathComponent ?? app
            }
            item.app = app
        })
    }

    /// Typing stays possible because macOS takes combos like ⌃⌘Q before Halo can record them.
    private var keysField: some View {
        Section {
            TextField("Keys", text: $item.keys.or(""), prompt: Text("ctrl+cmd+q"))
            LabeledContent("Record") {
                KeyRecorder(current: item.keys) { combo in
                    item.keys = combo.text
                    return nil
                }
            }
            if let keys = item.keys, !keys.isEmpty, KeyCombo(keys) == nil {
                Text("Halo can't read these keys").foregroundStyle(.red)
            }
        } footer: {
            Text("Type combos that macOS reserves, such as ctrl+cmd+q, instead of recording them.")
        }
    }
}

private struct AppList: View {
    @Binding var apps: [String]

    var body: some View {
        Section("Apps") {
            ForEach(Array(apps.enumerated()), id: \.offset) { index, app in
                HStack {
                    AppLabel(app: app)
                    Spacer()
                    Button("Remove \(app)", systemImage: "trash") { apps.remove(at: index) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            Button("Add App…", systemImage: "plus") { if let app = AppLocator.choose() { apps.append(app) } }
        }
    }
}

private struct ChoicePicker<Choice: RawRepresentable & CaseIterable & Hashable>: View where Choice.RawValue == String, Choice.AllCases: RandomAccessCollection {
    let label: String
    @Binding var selection: Choice

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(Choice.allCases, id: \.self) { Text($0.label) }
        }
    }
}

private struct CodeField: View {
    let label: String
    @Binding var text: String
    let monospaced: Bool

    var body: some View {
        Section(label) {
            TextEditor(text: $text)
                .font(monospaced ? .body.monospaced() : .body)
                .frame(minHeight: 120)
                .scrollContentBackground(.hidden)
                .autocorrectionDisabled()
                .accessibilityLabel(label)
        }
    }
}

// MARK: - Editing rules and wording

extension Item {
    /// Fields of the old type are kept, so switching back loses nothing (a group keeps its slices).
    /// The one exception is `app`, which means "app to open" for one type and "terminal to use" for another.
    mutating func change(to new: ItemType) {
        guard new != type else { return }
        if type == .terminal || new == .terminal { app = nil }
        if title == type.name { title = new.name }
        type = new
        fillDefaults()
    }

    /// Writes down what a picker shows before anyone touches it.
    mutating func fillDefaults() {
        switch type {
        case .clipboard: op = op ?? .uppercase
        case .screenshot: capture = capture ?? .selection
        case .window: position = position ?? .left
        default: break
        }
    }
}

extension ItemType {
    static func choices(inCombo: Bool) -> [ItemType] {
        inCombo ? allCases.filter { $0 != .group && $0 != .history } : allCases
    }

    var name: String {
        switch self {
        case .app: "Open App"
        case .apps: "Open Several Apps"
        case .url: "Open Link"
        case .folder: "Open Folder"
        case .terminal: "Open in Terminal"
        case .paste: "Paste Snippet"
        case .copy: "Copy Text"
        case .shell: "Shell Command"
        case .applescript: "AppleScript"
        case .shortcut: "Apple Shortcut"
        case .keys: "Press Keys"
        case .clipboard: "Transform Clipboard"
        case .history: "Clipboard History"
        case .screenshot: "Screenshot"
        case .window: "Move Window"
        case .group: "Group"
        case .combo: "Run in Order"
        case .copyFiles: "Copy Files"
        case .copyPaths: "Copy File Paths"
        }
    }

    var help: String {
        switch self {
        case .app: "Opens the app, or brings it to the front."
        case .apps: "Opens all of these apps at once."
        case .url: "Opens a link. {clipboard} is replaced with what you last copied."
        case .folder: "Opens the folder in Finder."
        case .terminal: "Opens the folder in your terminal."
        case .paste: "Types the text into the front app, then restores your clipboard. Needs Accessibility access."
        case .copy: "Puts the text on the clipboard."
        case .shell: "Runs in zsh. Your clipboard is available as $HALO_CLIPBOARD."
        case .applescript: "Runs the script. macOS asks before it can control another app."
        case .shortcut: "Runs a shortcut from the Shortcuts app by its name."
        case .keys: "Presses the keys for you. Needs Accessibility access."
        case .clipboard: "Changes the text on your clipboard, or puts something new there."
        case .history: "Shows your last copies as a wheel. Pick one to copy it again."
        case .screenshot: "Takes a screenshot. Text copies the words in the area you select. Needs Screen Recording access."
        case .window: "Moves the front window on the screen your pointer is on. Needs Accessibility access."
        case .group: "Opens another wheel."
        case .combo: "Runs several actions, one after another."
        case .copyFiles: "Lets you pick files, then copies them."
        case .copyPaths: "Lets you pick files or folders, then copies their paths."
        }
    }
}

extension RawRepresentable where RawValue == String {
    /// "topLeft" → "Top Left", "jsonFormat" → "JSON Format".
    var label: String {
        ClipboardOp.words(rawValue)
            .map { ["json", "url", "rgb", "uuid"].contains($0.lowercased()) ? $0.uppercased() : $0.capitalized }
            .joined(separator: " ")
    }
}
