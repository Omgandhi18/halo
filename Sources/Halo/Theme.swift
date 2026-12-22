import SwiftUI

/// How the halo looks. Saved under `theme` in the config; every field is optional there.
struct Theme: Codable, Equatable {
    enum Background: String, Codable, CaseIterable { case glass, clear, solid }
    enum Mode: String, Codable, CaseIterable { case system, light, dark }

    static let iconSizes = 20.0...44.0

    var background = Background.glass
    var mode = Mode.system
    var palette: Palette?  // colours with a light and a dark version; nil for the system's own
    var accent: String?  // "#RRGGBB"; nil follows the palette, or the system accent colour
    var tint: String?    // "#RRGGBB"; nil follows the palette, or leaves the disc untinted
    var art: Art?        // illustrations; nil for a plain disc
    var iconSize = Layout.iconSize
    var showLabels = true

    func accentColor(_ scheme: ColorScheme) -> Color {
        (accent ?? palette?.colors(scheme).accent).flatMap(Color.init(hex:)) ?? .accentColor
    }

    func tintColor(_ scheme: ColorScheme) -> Color? {
        (tint ?? palette?.colors(scheme).tint).flatMap(Color.init(hex:))
    }

    var colorScheme: ColorScheme? {
        switch mode {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// The colours of a plain theme.
enum Palette: String, Codable, CaseIterable {
    case midnight, ember, forest, paper, mono

    func colors(_ scheme: ColorScheme) -> (accent: String, tint: String) {
        let isDark = scheme == .dark
        return switch self {
        case .midnight: isDark ? ("#7C8CFF", "#14162B") : ("#5B6CFF", "#E8EAFF")
        case .ember: isDark ? ("#FF8A3D", "#2A1512") : ("#F0732A", "#FFE6D8")
        case .forest: isDark ? ("#4CC38A", "#10231B") : ("#2FA36B", "#E0F2E7")
        case .paper: isDark ? ("#E09A4A", "#2B251D") : ("#D9822B", "#F6F1E7")
        case .mono: isDark ? ("#8E8E93", "#1C1C1E") : ("#8E8E93", "#F2F2F4")
        }
    }
}

extension Theme {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = Theme()
        background = try c.decodeIfPresent(Background.self, forKey: .background) ?? base.background
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? base.mode
        palette = try c.decodeIfPresent(Palette.self, forKey: .palette)
        accent = try c.decodeIfPresent(String.self, forKey: .accent)
        tint = try c.decodeIfPresent(String.self, forKey: .tint)
        art = try c.decodeIfPresent(Art.self, forKey: .art)
        iconSize = try c.decodeIfPresent(Double.self, forKey: .iconSize) ?? base.iconSize
        showLabels = try c.decodeIfPresent(Bool.self, forKey: .showLabels) ?? base.showLabels

        // Plain themes used to be saved as one fixed pair of colours. Recognise those, so they get both versions.
        if palette == nil, let accent, let tint, let match = Palette.allCases.first(where: { palette in
            [ColorScheme.light, .dark].contains { palette.colors($0) == (accent, tint) }
        }) {
            palette = match
            self.accent = nil
            self.tint = nil
        }
    }

    static let presets: [(name: String, theme: Theme)] = [
        ("System", Theme()),
        ("Midnight", Theme(background: .solid, palette: .midnight)),
        ("Ember", Theme(background: .solid, palette: .ember)),
        ("Forest", Theme(background: .solid, palette: .forest)),
        ("Paper", Theme(background: .solid, palette: .paper)),
        ("Mono", Theme(background: .solid, palette: .mono)),
    ]

    static let illustrated: [(name: String, theme: Theme)] = [
        ("Sakura", Theme(background: .solid, mode: .light, accent: "#F0447C", tint: "#FFEAF1", art: .sakura)),
        ("Haunted", Theme(background: .solid, mode: .dark, accent: "#1F9E63", tint: "#160C2A", art: .haunted)),
        ("Pixel", Theme(background: .solid, mode: .light, accent: "#FFD541", tint: "#8FDBFF", art: .pixel)),
        ("Toon", Theme(background: .solid, mode: .light, accent: "#F0383E", tint: "#FFC928", art: .toon)),
        ("Galaxy", Theme(background: .solid, mode: .dark, accent: "#F03FA5", tint: "#0E0B2B", art: .galaxy)),
        ("Deep Sea", Theme(background: .solid, mode: .dark, accent: "#E5533F", tint: "#0A3A6B", art: .ocean)),
    ]

    /// Takes a preset's colours and keeps the person's icon size, label choice and, between plain themes, light or dark.
    func applying(_ preset: Theme) -> Theme {
        var new = preset
        new.iconSize = iconSize
        new.showLabels = showLabels
        if art == nil, preset.art == nil { new.mode = mode }
        return new
    }
}

extension Theme.Mode {
    /// nil follows the system.
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

extension Color {
    init?(hex: String) {
        let digits = hex.trimmed.replacingOccurrences(of: "#", with: "")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(.sRGB, red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    var hex: String? {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        let parts = [c.redComponent, c.greenComponent, c.blueComponent].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
    }
}
