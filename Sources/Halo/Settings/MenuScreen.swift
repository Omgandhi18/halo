import SwiftUI

struct ItemRoute: Hashable {
    let id: Item.ID
    let isStep: Bool  // inside a combo, where groups and history can't run
}

struct MenuScreen: View {
    let store: SettingsStore
    @Binding var menu: Menu
    let onDelete: () -> Void
    @State private var path: [ItemRoute] = []
    @State private var confirmsDelete = false

    // A NavigationStack shows no Back button in an AppKit-hosted window, so the path is drawn as breadcrumbs.
    var body: some View {
        Group {
            if let route = path.last, let item = store.item(route.id) {
                VStack(alignment: .leading, spacing: 0) {
                    breadcrumbs
                    ItemEditor(item: item, isStep: route.isStep, path: $path).id(route.id)
                }
            } else {
                overview
            }
        }
        .navigationTitle(menu.name)
    }

    private var breadcrumbs: some View {
        HStack(spacing: 6) {
            crumb(menu.name, depth: 0)
            ForEach(Array(path.enumerated()), id: \.element) { index, route in
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                crumb(store.item(route.id)?.wrappedValue.title ?? "", depth: index + 1)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 22)
        .padding(.top, 14)
    }

    @ViewBuilder
    private func crumb(_ title: String, depth: Int) -> some View {
        let title = title.isEmpty ? "Untitled" : title
        if depth == path.count {
            Text(title).fontWeight(.semibold)
        } else {
            Button(title) { path.removeLast(path.count - depth) }
                .buttonStyle(.link)
                .keyboardShortcut(depth == path.count - 1 ? KeyboardShortcut("[", modifiers: .command) : nil)
        }
    }

    private var overview: some View {
        Form {
            Section {
                TextField("Name", text: $menu.name)
                LabeledContent("Hotkey") {
                    KeyRecorder(current: menu.hotkey, record: setHotkey)
                    if menu.hotkey != nil {
                        Button("Remove Hotkey", systemImage: "xmark.circle.fill") { menu.hotkey = nil }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    }
                }
            } footer: {
                Text("Hold the hotkey, point and release to run a slice. Tab moves between menus.")
            }
            ItemList(title: "Slices", isSteps: false, items: $menu.items, path: $path)
            Section {
                Button("Delete Menu…", role: .destructive) { confirmsDelete = true }
                    .disabled(store.config.menus.count == 1)  // the config needs at least one
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete “\(menu.name)”?", isPresented: $confirmsDelete) {
            Button("Delete Menu", role: .destructive) {
                let id = menu.id
                onDelete()
                store.config.menus.removeAll { $0.id == id }
            }
        } message: {
            Text("Its \(menu.items.count) slices go with it. This can't be undone.")
        }
    }

    private func setHotkey(_ combo: KeyCombo) -> String? {
        guard combo.worksAsHotkey else { return "Add ⌘, ⌥ or ⌃" }
        let other = store.config.menus.first { $0.id != menu.id && $0.hotkey.flatMap { KeyCombo($0) } == combo }
        if let other { return "Already used by “\(other.name)”" }
        menu.hotkey = combo.text
        return nil
    }
}

/// Slices of a menu or group, or the steps of a combo.
struct ItemList: View {
    let title: String
    let isSteps: Bool
    @Binding var items: [Item]
    @Binding var path: [ItemRoute]
    @State private var deleting: Item?

    var body: some View {
        Section {
            ForEach(items) { item in
                row(item)
                    .dropDestination(for: String.self) { ids, _ in drop(ids, on: item) }
                    .contextMenu {
                        Button("Move Up") { move(item, by: -1) }.disabled(item.id == items.first?.id)
                        Button("Move Down") { move(item, by: 1) }.disabled(item.id == items.last?.id)
                        Divider()
                        Button("Delete…", role: .destructive) { deleting = item }
                    }
            }
            if items.isEmpty { Text("Nothing here yet").foregroundStyle(.secondary) }
        } header: {
            HStack {
                Text(title)
                Spacer()
                SwiftUI.Menu("Add", systemImage: "plus") {
                    ForEach(ItemType.choices(inCombo: isSteps), id: \.self) { type in
                        Button(type.name, systemImage: type.defaultSymbol) { add(type) }
                    }
                }
                .fixedSize()
            }
        }
        .confirmationDialog("Delete “\(deleting?.title ?? "")”?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { item in
            Button("Delete", role: .destructive) { items.removeAll { $0.id == item.id } }
        } message: { _ in
            Text("This can't be undone.")
        }
    }

    private func row(_ item: Item) -> some View {
        HStack(spacing: 10) {
            // A grouped Form ignores onMove on macOS, so rows are dragged by this handle.
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .frame(width: 16, height: 26)
                .contentShape(.rect)
                .draggable(item.id.uuidString)
                .accessibilityHidden(true)  // Move Up and Move Down do the same from the context menu
            Button { open(item) } label: {
                HStack(spacing: 10) {
                    ItemIcon(item: item).frame(width: 26, height: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title.isEmpty ? "Untitled" : item.title)
                        Text(item.type.name).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(item.title)")
            Button("Delete \(item.title)", systemImage: "trash") { deleting = item }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .contentShape(.rect)
    }

    private func add(_ type: ItemType) {
        var item = Item(title: type.name, type: type)
        item.fillDefaults()
        items.append(item)
        open(item)
    }

    private func open(_ item: Item) { path.append(ItemRoute(id: item.id, isStep: isSteps)) }

    private func move(_ item: Item, by delta: Int) {
        guard let i = items.firstIndex(where: { $0.id == item.id }), items.indices.contains(i + delta) else { return }
        items.swapAt(i, i + delta)
    }

    private func drop(_ ids: [String], on target: Item) {
        if let id = ids.first.flatMap(UUID.init(uuidString:)) { items.move(id, onto: target.id) }
    }
}
