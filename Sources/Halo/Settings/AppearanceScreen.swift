import SwiftUI

struct AppearanceScreen: View {
    @Bindable var store: SettingsStore

    var body: some View {
        VStack(spacing: 0) {
            HaloPreview(config: store.config, theme: store.theme)
            Form {
                Section("Theme") { presets }
                Section("Colors") {
                    Picker("Background", selection: $store.theme.background) {
                        ForEach(Theme.Background.allCases, id: \.self) { Text($0.label) }
                    }
                    Picker("Mode", selection: $store.theme.mode) {
                        ForEach(Theme.Mode.allCases, id: \.self) { Text($0.label) }
                    }
                    ColorRow(label: "Highlight", hex: $store.theme.accent, fallback: .accentColor)
                    ColorRow(label: "Background tint", hex: $store.theme.tint, fallback: Color(nsColor: .windowBackgroundColor))
                }
                Section("Size") {
                    Slider(value: $store.config.radius.or(Layout.defaultRadius), in: Layout.radii) { Text("Halo") }
                    Slider(value: $store.theme.iconSize, in: Theme.iconSizes) { Text("Icons") }
                    Toggle("Show labels", isOn: $store.theme.showLabels)
                }
            }
            .formStyle(.grouped)
        }
        .navigationTitle("Appearance")
    }

    private var presets: some View {
        HStack(spacing: 14) {
            ForEach(Theme.presets, id: \.name) { preset in
                let theme = store.theme.applying(preset.theme)
                let isCurrent = theme == store.theme
                Button {
                    store.theme = theme
                } label: {
                    VStack(spacing: 6) {
                        ThemeSwatch(theme: preset.theme)
                            .padding(3)
                            .overlay { Circle().strokeBorder(isCurrent ? Color.accentColor : .clear, lineWidth: 2) }
                        Text(preset.name).font(.caption)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The real wheel, drawn with the first menu that has slices.
private struct HaloPreview: View {
    private static let scale = 0.55
    private static let height = Layout.radii.upperBound * 2 * scale + 16

    let config: HaloConfig
    let theme: Theme
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        WheelView(model: model)
            .scaleEffect(Self.scale)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .environment(\.colorScheme, theme.colorScheme ?? systemScheme)
            .background {
                LinearGradient(colors: [.indigo, .pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.55)
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel("Halo preview")
    }

    private var model: WheelModel {
        let model = WheelModel()
        let menu = config.menus.first { !$0.items.isEmpty }
        model.items = menu?.items ?? []
        model.title = menu?.name ?? ""
        model.highlighted = model.items.count > 1 ? 1 : nil
        model.radius = config.radius ?? Layout.defaultRadius
        model.theme = theme
        model.appeared = true
        return model
    }
}

private struct ThemeSwatch: View {
    private static let size = 40.0
    let theme: Theme

    var body: some View {
        Circle()
            .fill(theme.tintColor ?? Color(nsColor: .windowBackgroundColor))
            .strokeBorder(.primary.opacity(0.2), lineWidth: 1)
            .overlay {
                Wedge(start: 0, end: .pi / 2, inner: Self.size * 0.18, outer: Self.size * 0.42).fill(theme.accentColor)
            }
            .frame(width: Self.size, height: Self.size)
    }
}

private struct ColorRow: View {
    let label: String
    @Binding var hex: String?
    let fallback: Color

    var body: some View {
        LabeledContent(label) {
            if hex != nil { Button("Use Default") { hex = nil }.buttonStyle(.link) }
            ColorPicker(label, selection: Binding(get: { hex.flatMap(Color.init(hex:)) ?? fallback }, set: { hex = $0.hex }),
                        supportsOpacity: false)
                .labelsHidden()
        }
    }
}
