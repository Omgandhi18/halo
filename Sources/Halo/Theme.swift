import SwiftUI

/// How the halo looks. Saved under `theme` in the config; every field is optional there.
struct Theme: Codable, Equatable {
    enum Background: String, Codable, CaseIterable { case glass, clear, solid }
    enum Mode: String, Codable, CaseIterable { case system, light, dark }

    static let iconSizes = 20.0...44.0

    var background = Background.glass
    var mode = Mode.system
    var accent: String?  // "#RRGGBB"; nil follows the system accent colour
    var tint: String?    // "#RRGGBB"; nil leaves the disc untinted
    var art: Art?        // illustrations; nil for a plain disc
    var iconSize = Layout.iconSize
    var showLabels = true

    var accentColor: Color { accent.flatMap(Color.init(hex:)) ?? .accentColor }
    var tintColor: Color? { tint.flatMap(Color.init(hex:)) }

    var colorScheme: ColorScheme? {
        switch mode {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension Theme {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = Theme()
        background = try c.decodeIfPresent(Background.self, forKey: .background) ?? base.background
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? base.mode
        accent = try c.decodeIfPresent(String.self, forKey: .accent)
        tint = try c.decodeIfPresent(String.self, forKey: .tint)
        art = try c.decodeIfPresent(Art.self, forKey: .art)
        iconSize = try c.decodeIfPresent(Double.self, forKey: .iconSize) ?? base.iconSize
        showLabels = try c.decodeIfPresent(Bool.self, forKey: .showLabels) ?? base.showLabels
    }

    static let presets: [(name: String, theme: Theme)] = [
        ("System", Theme()),
        ("Midnight", Theme(background: .solid, mode: .dark, accent: "#7C8CFF", tint: "#14162B")),
        ("Ember", Theme(background: .solid, mode: .dark, accent: "#FF8A3D", tint: "#2A1512")),
        ("Forest", Theme(background: .solid, mode: .dark, accent: "#4CC38A", tint: "#10231B")),
        ("Paper", Theme(background: .solid, mode: .light, accent: "#D9822B", tint: "#F6F1E7")),
        ("Mono", Theme(background: .solid, mode: .dark, accent: "#8E8E93", tint: "#1C1C1E")),
    ]

    static let illustrated: [(name: String, theme: Theme)] = [
        ("Sakura", Theme(background: .solid, mode: .light, accent: "#F0447C", tint: "#FFEAF1", art: .sakura)),
        ("Haunted", Theme(background: .solid, mode: .dark, accent: "#1F9E63", tint: "#160C2A", art: .haunted)),
        ("Pixel", Theme(background: .solid, mode: .light, accent: "#FFD541", tint: "#8FDBFF", art: .pixel)),
        ("Toon", Theme(background: .solid, mode: .light, accent: "#F0383E", tint: "#FFC928", art: .toon)),
        ("Galaxy", Theme(background: .solid, mode: .dark, accent: "#F03FA5", tint: "#0E0B2B", art: .galaxy)),
        ("Deep Sea", Theme(background: .solid, mode: .dark, accent: "#E5533F", tint: "#0A3A6B", art: .ocean)),
    ]

    /// Takes a preset's colours and keeps the person's icon size and label choice.
    func applying(_ preset: Theme) -> Theme {
        var new = preset
        new.iconSize = iconSize
        new.showLabels = showLabels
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
