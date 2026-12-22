import SwiftUI

/// The wheel is a cherry blossom, with a flowering branch behind it and petals drifting down.
enum SakuraArt {
    private static let bark = Color(hex: "#5E3B36")!, barkLight = Color(hex: "#94675C")!
    private static let blush = Color(hex: "#F58FB0")!, pale = Color(hex: "#FFF3F7")!, deep = Color(hex: "#D9476F")!
    private static let pollen = Color(hex: "#F6B93B")!
    private static let blossoms: [(angle: Double, r: Double, size: Double, turn: Double)] = [
        (229, 164, 27, 10), (247, 170, 20, 50), (212, 173, 21, 80), (237, 193, 17, 30), (262, 166, 14, 0), (221, 192, 14, 15),
        (47, 166, 23, 24), (62, 170, 16, 60), (35, 176, 15, 5),
    ]
    private static let buds: [(angle: Double, r: Double)] = [(273, 176), (202, 180), (249, 194), (72, 174), (27, 170), (53, 192)]
    private static let petalCount = 16

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back: branches(ctx)
        case .disc: flower(ctx, s)
        case .front:
            for b in buds { bud(ctx.at(ArtScene.point(b.angle, b.r), turn: b.angle)) }
            for b in blossoms { blossom(ctx.at(ArtScene.point(b.angle, b.r), turn: b.turn + 3 * s.wave(6, phase: b.angle)), size: b.size) }
            falling(ctx, s)
        }
    }

    // MARK: - Behind and on the disc

    private static func branches(_ ctx: GraphicsContext) {
        for (path, width) in [
            (arc(from: 192, to: 284, r: 158, wobble: 7), 7.0), (twig(214, 160, 206, 188), 3.5), (twig(232, 162, 240, 198), 4),
            (twig(255, 160, 251, 198), 3), (arc(from: 22, to: 78, r: 160, wobble: 5), 5), (twig(46, 160, 54, 196), 3),
        ] {
            ctx.line(path, bark, width)
            ctx.at(CGPoint(x: -width * 0.15, y: -width * 0.2)).line(path, barkLight, width * 0.3)
        }
    }

    private static func arc(from: Double, to: Double, r: Double, wobble: Double) -> Path {
        Path { path in
            for a in stride(from: from, through: to, by: 2) {
                let p = ArtScene.point(a, r + wobble * sin(a / 9))
                if a == from { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
    }

    private static func twig(_ a1: Double, _ r1: Double, _ a2: Double, _ r2: Double) -> Path {
        .curve(ArtScene.point(a1, r1), ArtScene.point(a2, r2), bend: ArtScene.point(a1, (r1 + r2) / 2 + 4))
    }

    private static func flower(_ ctx: GraphicsContext, _ s: ArtScene) {
        let petals = Flower.petals(for: s.count), R = ArtScene.radius, inner = ArtScene.inner
        let outline = Flower(petals: petals).path(in: CGRect(x: -R, y: -R, width: R * 2, height: R * 2))
        let disc = ctx.clipped(to: outline)
        disc.fill(outline, with: .radialGradient(Gradient(stops: [
            .init(color: blush.opacity(0.85), location: 0.3), .init(color: blush.opacity(0.28), location: 0.62), .init(color: pale.opacity(0.7), location: 1),
        ]), center: .zero, startRadius: 0, endRadius: R))
        for i in 0..<petals {
            let middle = Double(i) * 360 / Double(petals), half = 180 / Double(petals)
            for vein in [-0.55, -0.28, 0, 0.28, 0.55] {
                let path = Path.curve(ArtScene.point(middle + vein * half * 0.5, inner + 6), ArtScene.point(middle + vein * half * 1.15, R * 0.9),
                                      bend: ArtScene.point(middle + vein * half * 0.7, R * 0.65))
                disc.line(path, deep.opacity(0.10), 1)
            }
            disc.line(.line(ArtScene.point(middle + half, inner), ArtScene.point(middle + half, R)), deep.opacity(0.28), 1.4)
        }
        ctx.stroke(outline, with: .color(deep.opacity(0.35)), lineWidth: 1.5)
        for i in 0..<30 {
            let a = Double(i) * 12 + 4 * ArtScene.scatter(i, 1), end = ArtScene.point(a, inner + 7 + 9 * ArtScene.scatter(i, 2))
            ctx.line(.line(ArtScene.point(a, inner - 2), end), deep.opacity(0.55), 1)
            ctx.fill(.circle(end, 2.1), with: .color(pollen))
        }
        ctx.fill(.circle(inner), with: .radialGradient(Gradient(colors: [.white, Color(hex: "#FFE3EC")!]), center: .zero, startRadius: 10, endRadius: inner))
        ctx.stroke(.circle(inner), with: .color(deep.opacity(0.4)), lineWidth: 1.2)
    }

    // MARK: - Blossoms and petals

    /// One petal pointing up from the origin, 1 long.
    private static let petal = Path { p in
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x: -0.17, y: -0.98), control1: CGPoint(x: -0.55, y: -0.28), control2: CGPoint(x: -0.56, y: -0.86))
        p.addQuadCurve(to: CGPoint(x: 0, y: -0.83), control: CGPoint(x: -0.05, y: -0.96))
        p.addQuadCurve(to: CGPoint(x: 0.17, y: -0.98), control: CGPoint(x: 0.05, y: -0.96))
        p.addCurve(to: .zero, control1: CGPoint(x: 0.56, y: -0.86), control2: CGPoint(x: 0.55, y: -0.28))
    }

    private static func blossom(_ ctx: GraphicsContext, size: Double) {
        let c = ctx.at(.zero, scale: size)
        var shaded = c
        shaded.addFilter(.shadow(color: deep.opacity(0.35), radius: 0.08, y: 0.04))
        for i in 0..<5 {
            shaded.at(.zero, turn: Double(i) * 72).fill(petal, with: .radialGradient(
                Gradient(colors: [blush, Color(hex: "#FFC9D9")!, pale]), center: .zero, startRadius: 0.08, endRadius: 0.95))
        }
        for i in 0..<5 { c.at(.zero, turn: Double(i) * 72).stroke(petal, with: .color(deep.opacity(0.35)), lineWidth: 0.025) }
        for i in 0..<10 {
            let end = ArtScene.point(Double(i) * 36 + 12, i.isMultiple(of: 2) ? 0.46 : 0.34)
            c.line(.line(.zero, end), deep.opacity(0.75), 0.03)
            c.fill(.circle(end, 0.055), with: .color(pollen))
        }
        c.fill(.circle(0.1), with: .color(deep))
    }

    private static func bud(_ ctx: GraphicsContext) {
        ctx.line(.line(CGPoint(x: 0, y: 12), .zero), bark, 1.6)
        ctx.fill(.ellipse(0, -4, 4.6, 6.5), with: .linearGradient(Gradient(colors: [Color(hex: "#FFC3D5")!, deep]), startPoint: CGPoint(x: 0, y: -10), endPoint: CGPoint(x: 0, y: 3)))
        ctx.fill(.ellipse(0, 1.5, 3.2, 2.6), with: .color(Color(hex: "#8A3B4C")!))
    }

    private static func falling(_ ctx: GraphicsContext, _ s: ArtScene) {
        let reach = ArtScene.radius + ArtView.margin
        for i in 0..<petalCount {
            let t = s.loop(9 + 6 * ArtScene.scatter(i, 3), phase: ArtScene.scatter(i, 4))
            let x = (ArtScene.scatter(i, 5) * 2 - 1) * reach + 34 * t + 16 * s.wave(4, phase: ArtScene.scatter(i, 6))
            let flutter = 0.55 + 0.45 * abs(s.wave(3.4, phase: ArtScene.scatter(i, 7)))
            var c = ctx.faded(0.9 * min(1, 6 * t, 6 * (1 - t))).at(CGPoint(x: x, y: (t * 2 - 1) * reach), turn: 360 * t + Double(i) * 40)
            c.scaleBy(x: 9 * flutter, y: 10)
            c.fill(petal, with: .linearGradient(Gradient(colors: [blush, pale]), startPoint: .zero, endPoint: CGPoint(x: 0, y: -1)))
        }
    }
}
