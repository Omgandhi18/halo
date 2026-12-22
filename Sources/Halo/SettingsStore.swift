import SwiftUI

/// The live settings. Every change applies at once and is saved to the config file shortly after.
@MainActor
@Observable
final class SettingsStore {
    private static let saveDelay = Duration.milliseconds(300)

    var config = HaloConfig(menus: []) {
        didSet {
            onChange()
            if !isLoading { scheduleSave() }
        }
    }
    /// Set while the file on disk can't be read. Nothing is saved until it can, so a hand edit is never overwritten.
    private(set) var loadError: String?

    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var fileDate: Date?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    // MARK: - File

    func load() {
        pendingSave?.cancel()
        pendingSave = nil
        isLoading = true
        defer {
            isLoading = false
            fileDate = ConfigStore.modificationDate()
        }
        do {
            config = try ConfigStore.load()
            loadError = nil
        } catch {
            loadError = ConfigStore.describe(error)
        }
    }

    /// Returns true when the file had changed, readable or not.
    @discardableResult
    func reloadIfChanged() -> Bool {
        guard ConfigStore.modificationDate() != fileDate else { return false }
        load()
        return true
    }

    /// Moves an unreadable config to the Trash and starts again from the starter menus.
    func startOver() {
        do {
            try FileManager.default.trashItem(at: ConfigStore.url, resultingItemURL: nil)
            load()
        } catch {
            Toast.error("Couldn't move the config: \(error.localizedDescription)")
        }
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task {
            try? await Task.sleep(for: Self.saveDelay)
            if !Task.isCancelled { saveNow() }
        }
    }

    /// Writes a waiting change right away, e.g. before quitting.
    func saveNow() {
        guard pendingSave != nil, loadError == nil else { return }
        pendingSave?.cancel()
        pendingSave = nil
        do {
            try ConfigStore.save(config)
            fileDate = ConfigStore.modificationDate()
        } catch {
            Toast.error("Couldn't save settings: \(error.localizedDescription)")
        }
    }

    // MARK: - Editing

    var theme: Theme {
        get { config.theme ?? Theme() }
        set { config.theme = newValue }
    }

    func menu(_ id: Menu.ID) -> Binding<Menu>? {
        guard let current = config.menus.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { self.config.menus.first { $0.id == id } ?? current },
            set: { new in
                if let i = self.config.menus.firstIndex(where: { $0.id == id }) { self.config.menus[i] = new }
            })
    }

    /// Finds an item at any depth, so an open editor survives reordering around it.
    func item(_ id: Item.ID) -> Binding<Item>? {
        guard let current = findItem(id) else { return nil }
        return Binding(
            get: { self.findItem(id) ?? current },
            set: { new in
                for i in self.config.menus.indices where self.config.menus[i].items.find(id) != nil {
                    self.config.menus[i].items.replace(new)
                }
            })
    }

    private func findItem(_ id: Item.ID) -> Item? {
        config.menus.lazy.compactMap { $0.items.find(id) }.first
    }

    func addMenu() -> Menu.ID {
        let menu = Menu(name: "New Menu", hotkey: nil, items: [])
        config.menus.append(menu)
        return menu.id
    }
}
