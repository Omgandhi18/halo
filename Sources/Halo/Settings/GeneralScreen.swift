import ServiceManagement
import SwiftUI

struct GeneralScreen: View {
    private static let historySizes = 3...12

    @Bindable var store: SettingsStore
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: Binding(get: { launchesAtLogin }, set: setLaunchAtLogin))
            }
            Section {
                AppField(label: "Terminal", app: $store.config.terminal.or(Defaults.terminal))
            } footer: {
                Text("Used by “\(ItemType.terminal.name)” slices.")
            }
            Section {
                Stepper(value: $store.config.historySize.or(Defaults.historySize), in: Self.historySizes) {
                    LabeledContent("Clipboard history", value: "\(store.config.historySize ?? Defaults.historySize) copies")
                }
            } footer: {
                Text("Kept in memory only. Copies that password managers mark as private are skipped.")
            }
            Section {
                LabeledContent("Config file") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([ConfigStore.url]) }
                }
            } footer: {
                Text("Everything here is saved to this file. Copy it to back up your menus or move them to another Mac.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Toast.error("Launch at login: \(error.localizedDescription)")
        }
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }
}
