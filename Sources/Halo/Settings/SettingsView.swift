import SwiftUI

struct SettingsView: View {
    private enum Screen: Hashable { case general, appearance, menu(Menu.ID) }

    let store: SettingsStore
    @State private var screen: Screen? = .general

    var body: some View {
        Group {
            if let error = store.loadError {
                ConfigErrorView(store: store, error: error)
            } else {
                NavigationSplitView {
                    sidebar.navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
                } detail: {
                    detail
                }
            }
        }
        .frame(minWidth: 720, minHeight: 520)
    }

    private var sidebar: some View {
        List(selection: $screen) {
            Label("General", systemImage: "gearshape").tag(Screen.general)
            Label("Appearance", systemImage: "paintpalette").tag(Screen.appearance)
            Section("Menus") {
                ForEach(store.config.menus) { menu in
                    Label(menu.name.isEmpty ? "Untitled" : menu.name, systemImage: "circle.circle")
                        .badge(menu.hotkey.flatMap { KeyCombo($0) }.map { Text($0.display) })
                        .tag(Screen.menu(menu.id))
                }
                .onMove { store.config.menus.move(fromOffsets: $0, toOffset: $1) }
            }
        }
        .safeAreaInset(edge: .bottom, alignment: .leading) {
            Button("Add Menu", systemImage: "plus") { screen = .menu(store.addMenu()) }
                .buttonStyle(.borderless)
                .padding(12)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch screen {
        case .general, nil: GeneralScreen(store: store)
        case .appearance: AppearanceScreen(store: store)
        case .menu(let id):
            if let menu = store.menu(id) {
                MenuScreen(store: store, menu: menu) { screen = .general }.id(id)
            } else {
                ContentUnavailableView("Pick a menu", systemImage: "circle.circle")
            }
        }
    }
}

/// Shown instead of the editors while the file is unreadable, so nothing here can overwrite it.
private struct ConfigErrorView: View {
    let store: SettingsStore
    let error: String
    @State private var confirmsStartOver = false

    var body: some View {
        ContentUnavailableView {
            Label("Halo can't read its config", systemImage: "exclamationmark.triangle")
        } description: {
            Text(error)
        } actions: {
            Button("Try Again") { store.load() }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([ConfigStore.url]) }
            Button("Start Over…", role: .destructive) { confirmsStartOver = true }
        }
        .confirmationDialog("Start over with the starter menus?", isPresented: $confirmsStartOver) {
            Button("Move Config to Trash", role: .destructive) { store.startOver() }
        } message: {
            Text("Your current config file goes to the Trash, so you can still get it back.")
        }
    }
}
