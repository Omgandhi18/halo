import SwiftUI

struct AppearanceScreen: View {
    @Bindable var store: SettingsStore
    @Environment(\.colorScheme) private var systemScheme

    private var scheme: ColorScheme { store.theme.colorScheme ?? systemScheme }

    var body: some View {
        VStack(spacing: 0) {
            HaloPreview(config: store.config, theme: store.theme)
            Form {
                Section("Illustrated themes") { gallery(Theme.illustrated, columns: 3) }
                Section("Plain themes") {
                    gallery(Theme.presets, columns: Theme.presets.count)
                    Picker("Mode", selection: $store.theme.mode) {
                        ForEach(Theme.Mode.allCases, id: \.self) { Text($0.label) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(store.theme.art != nil)  // illustrations are drawn for one mode
                }
                Section("Colors") {
                    Picker("Background", selection: $store.theme.background) {
                        ForEach(Theme.Background.allCases, id: \.self) { Text($0.label) }
                    }
                    ColorRow(label: "Highlight", hex: $store.theme.accent, color: store.theme.accentColor(scheme))
                    ColorRow(label: "Background tint", hex: $store.theme.tint, color: store.theme.tintColor(scheme) ?? Color(nsColor: .windowBackgroundColor))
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

    private func gallery(_ presets: [(name: String, theme: Theme)], columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: columns), spacing: 14) {
            ForEach(presets, id: \.name) { preset in
                let theme = store.theme.applying(preset.theme)
                let isCurrent = theme == store.theme
                Button {
                    store.theme = theme
                } label: {
                    VStack(spacing: 6) {
                        ThemeSwatch(theme: theme)
                            .environment(\.colorScheme, theme.colorScheme ?? systemScheme)
                            .padding(3)
                            .overlay {
                                RoundedRectangle(cornerRadius: preset.theme.art == nil ? ThemeSwatch.size : 14)
                                    .strokeBorder(isCurrent ? Color.accentColor : .clear, lineWidth: 2)
                            }
                        Text(preset.name).font(.caption)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
    }
}

/// The real wheel, drawn with the first menu that has slices.
private struct HaloPreview: View {
    private static let height = 280.0
    private static let scale = 0.55
    /// Leaves room for what sticks out of the wheel, even at the largest size.
    private static let artScale = height / (2 * (Layout.radii.upperBound + ArtView.margin(radius: Layout.radii.upperBound)))

    let config: HaloConfig
    let theme: Theme
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        WheelView(model: model)
            .scaleEffect(theme.art == nil ? Self.scale : Self.artScale)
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
    static let size = 40.0
    private static let artRadius = 32.0
    private static let artSlices = 6
    let theme: Theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if theme.art == nil { disc } else { illustration }
    }

    private var illustration: some View {
        WheelBackdrop(theme: theme, radius: Self.artRadius, count: Self.artSlices, highlighted: nil, isAnimated: false) { EmptyView() }
            .padding(ArtView.margin(radius: Self.artRadius))
    }

    private var disc: some View {
        Circle()
            .fill(theme.tintColor(colorScheme) ?? Color(nsColor: .windowBackgroundColor))
            .strokeBorder(.primary.opacity(0.2), lineWidth: 1)
            .overlay {
                Wedge(start: 0, end: .pi / 2, inner: Self.size * 0.18, outer: Self.size * 0.42).fill(theme.accentColor(colorScheme))
            }
            .frame(width: Self.size, height: Self.size)
    }
}

private struct ColorRow: View {
    let label: String
    @Binding var hex: String?
    let color: Color  // what shows now, custom or not

    var body: some View {
        LabeledContent(label) {
            if hex != nil { Button("Use Default") { hex = nil }.buttonStyle(.link) }
            ColorPicker(label, selection: Binding(get: { color }, set: { hex = $0.hex }),
                        supportsOpacity: false)
                .labelsHidden()
        }
    }
}
