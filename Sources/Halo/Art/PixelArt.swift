import AppKit
import SwiftUI

/// An 8-bit world: stepped edges, drifting clouds and collectibles around the rim.
enum PixelArt {
    private static let block = 5.0
    private static let half = 30  // blocks from the centre to the rim

    private static let palette: [Character: Color] = [
        "k": Color(hex: "#1D1B33")!, "w": .white, "r": Color(hex: "#F2415A")!, "R": Color(hex: "#B3214B")!, "p": Color(hex: "#FF9EB0")!,
        "y": Color(hex: "#FFD541")!, "o": Color(hex: "#F28C28")!, "g": Color(hex: "#5FD35A")!, "G": Color(hex: "#2F9E4F")!, "l": Color(hex: "#B7F078")!,
        "b": Color(hex: "#3FA7F5")!, "B": Color(hex: "#2566C4")!, "c": Color(hex: "#BFEFFF")!, "s": Color(hex: "#C9D3E6")!, "S": Color(hex: "#7F8CB0")!,
        "n": Color(hex: "#9A5B34")!, "N": Color(hex: "#6E3B26")!, "v": Color(hex: "#9B5DE5")!,
        // the scene
        "1": Color(hex: "#6CCBFF")!, "2": Color(hex: "#8FDBFF")!, "3": Color(hex: "#B5E9FF")!, "4": Color(hex: "#D9F5FF")!, "h": Color(hex: "#45BF5B")!, "f": Color(hex: "#FFF4D6")!, "F": Color(hex: "#F1D9A0")!,
    ]

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back: break
        case .disc: scene(ctx, s)
        case .front:
            let hop = max(0, s.wave(1.4)) > 0.5 ? 2.0 : 0
            sprite(ctx, heart, at: ArtScene.point(316, 184), lift: s.wave(2) > 0 ? 1 : 0)
            sprite(ctx, coins[Int(s.time * 5) % coins.count], at: ArtScene.point(44, 184), lift: 0)
            sprite(ctx, slime, at: ArtScene.point(222, 190), lift: hop)
            sprite(ctx, potion, at: ArtScene.point(137, 188), lift: 0)
            sprite(ctx, invader(s.wave(1) > 0), at: ArtScene.point(0, 176), lift: 0, shift: (s.wave(6) * 6).rounded())
            for i in 0..<5 where s.loop(2, phase: Double(i) * 0.23) < 0.5 {
                sprite(ctx, sparkle, at: ArtScene.point([25.0, 72, 118, 246, 291][i], [180.0, 170, 172, 172, 172][i]), lift: 0)
            }
        }
    }

    // MARK: - The scene

    private static func scene(_ ctx: GraphicsContext, _ s: ArtScene) {
        var paths: [Character: Path] = [:]
        for row in -half..<half {
            var start = -half, current: Character?
            for column in -half...half {
                let next = column < half ? color(column, row, s) : nil
                guard next != current else { continue }
                if let current {
                    paths[current, default: Path()].addRect(CGRect(x: Double(start) * block, y: Double(row) * block, width: Double(column - start) * block, height: block))
                }
                (start, current) = (column, next)
            }
        }
        for (key, path) in paths { ctx.fill(path, with: .color(palette[key]!), style: FillStyle(antialiased: false)) }
    }

    private static func color(_ x: Int, _ y: Int, _ s: ArtScene) -> Character? {
        let r = hypot(Double(x) + 0.5, Double(y) + 0.5), checker = (x + y).isMultiple(of: 2)
        if r > 30 { return nil }
        if r > 28.9 { return "k" }
        if r > 27.9 { return x + y < 0 ? "w" : "3" }
        if r < 9.8 { return x + y > 9 ? "F" : "f" }
        if r < 10.8 { return "k" }

        let near = 15 + Int((2.2 * sin(Double(x) / 5)).rounded()), far = 9 + Int((2.6 * sin(Double(x) / 7 + 2)).rounded())
        if y >= 26 { return (x * 7 + y * 13) % 11 == 0 ? "N" : "n" }
        if y == 25 { return checker ? "G" : "n" }
        if y >= near {
            if y >= 23, (x * 5 + y * 3) % 23 == 0 { return ["w", "y", "p"][abs(x + y) % 3] }  // flowers
            return y == near ? "l" : (checker && y == 24 ? "G" : "g")
        }
        if y >= far { return y == far ? "g" : "h" }

        for (i, cloud) in [(-26, -17), (4, -24), (-4, 1), (24, -9)].enumerated() {
            let drift = (cloud.0 + Int(s.time * (0.8 + 0.3 * Double(i % 2))) + 45) % 90 - 45
            let dx = x - drift, dy = y - cloud.1
            if (dy == 0 && (0...9).contains(dx)) || (dy == -1 && (1...8).contains(dx)) || (dy == -2 && (3...6).contains(dx)) { return "w" }
        }
        // Bands of sky, blended by a checkerboard where they meet.
        let bands: [Character] = ["1", "2", "3", "4"]
        let depth = y + 28, band = min(depth / 10, 3)
        return depth % 10 >= 8 && checker ? bands[min(band + 1, 3)] : bands[band]
    }

    // MARK: - Sprites

    private static func sprite(_ ctx: GraphicsContext, _ rows: [String], at point: CGPoint, lift: Double, shift: Double = 0) {
        let width = Double(rows[0].count), height = Double(rows.count)
        let left = (point.x / block - width / 2).rounded() + shift, top = (point.y / block - height / 2).rounded() - lift
        for (y, row) in rows.enumerated() {
            for (x, key) in row.enumerated() {
                guard let color = palette[key] else { continue }
                ctx.fill(Path(CGRect(x: (left + Double(x)) * block, y: (top + Double(y)) * block, width: block, height: block)),
                         with: .color(color), style: FillStyle(antialiased: false))
            }
        }
    }

    private static let heart = [
        ".kk...kk.", "krrk.krrk", "kpprkrrrk", "kprrrrrRk", "krrrrrrRk", ".krrrrRk.", "..krrRk..", "...kRk...", "....k....",
    ]
    private static let coins = [
        ["..kkkk..", ".kyyyok.", "kywyyyok", "kywyoyok", "kywyoyok", "kywyoyok", "kyyyyyok", ".kyyyok.", "..kkkk.."],
        ["...kk...", "..kyok..", ".kywyok.", ".kywyok.", ".kywyok.", ".kywyok.", ".kywyok.", "..kyok..", "...kk..."],
        ["...kk...", "...kk...", "..kyok..", "..kyok..", "..kyok..", "..kyok..", "..kyok..", "...kk...", "...kk..."],
        ["...kk...", "..kyok..", ".kywyok.", ".kywyok.", ".kywyok.", ".kywyok.", ".kywyok.", "..kyok..", "...kk..."],
    ]
    private static let slime = [
        "....kkkk....", "..kkggggkk..", ".kglwgggggk.", ".klwggggggk.", "kggkkggkkgGk", "kggwkggwkgGk", "kpggggggggpk", "kggggkkgggGk", "kgggggggGGGk", ".kkkkkkkkkk.",
    ]
    private static let potion = [
        "..kkkk..", "..knnk..", "...kck..", "...kck..", "..kcvck.", ".kcvvvvk", "kcwvvvvk", "kvwvpvvk", "kvvvvvvk", ".kvvvvk.", "..kkkk..",
    ]
    private static func invader(_ open: Bool) -> [String] {
        ["..v.....v..", "...v...v...", "..vvvvvvv..", ".vvwvvvwvv.", "vvvkvvvkvvv", open ? "v.vvvvvvv.v" : ".vvvvvvvvv.", open ? "..v.....v.." : "..vv...vv..", open ? ".v.......v." : "...v...v..."]
    }
    private static let sparkle = [".w.", "wyw", ".w."]

    // MARK: - Icons

    /// Icons shrunk to a few chunky pixels. Kept, since the wheel asks for them on every redraw.
    @MainActor private static var icons: [String: NSImage] = [:]
    private static let iconPixels = 18

    @MainActor static func icon(_ image: NSImage, key: String) -> NSImage {
        if let cached = icons[key] { return cached }
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: iconPixels, pixelsHigh: iconPixels, bitsPerSample: 8, samplesPerPixel: 4,
                                            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return image }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        let side = Double(iconPixels), fit = side / max(image.size.width, image.size.height, 1)
        let size = NSSize(width: image.size.width * fit, height: image.size.height * fit)
        image.draw(in: NSRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        NSGraphicsContext.restoreGraphicsState()
        if image.isTemplate {  // thin strokes would fade to grey this small
            for y in 0..<iconPixels {
                for x in 0..<iconPixels {
                    bitmap.setColor(NSColor(deviceRed: 0, green: 0, blue: 0, alpha: (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.3 ? 1 : 0), atX: x, y: y)
                }
            }
        }
        let small = NSImage(size: NSSize(width: side, height: side))
        small.addRepresentation(bitmap)
        small.isTemplate = image.isTemplate
        icons[key] = small
        return small
    }
}
