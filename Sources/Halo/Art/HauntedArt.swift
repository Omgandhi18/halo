import SwiftUI

/// A skeleton peers over the rim under a full moon, with ghosts, bats, a dancing friend and a pumpkin.
enum HauntedArt {
    private static let bone = Color(hex: "#F3EBD8")!, boneShade = Color(hex: "#CDBFA3")!, ink = Color(hex: "#150B26")!
    private static let night = Color(hex: "#3B2166")!, moon = Color(hex: "#F7EDC1")!, spirit = Color(hex: "#7CFFB2")!
    private static let pumpkin = Color(hex: "#F07F22")!

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back:
            for i in 0..<4 { bat(ctx, s, i) }
            skull(ctx.at(CGPoint(x: 0, y: -170 + 3 * s.wave(4)), turn: 3 * s.wave(7), scale: 62), look: s.look)
        case .disc: tomb(ctx, s)
        case .front:
            hand(ctx, middle: -25)
            hand(ctx, middle: 25)
            ghost(ctx, s, angle: 304, size: 46, phase: 0)
            ghost(ctx, s, angle: 62, size: 38, phase: 0.4)
            skeleton(ctx.at(ArtScene.point(224, 187), turn: -8 + 5 * s.wave(1.6)), s)
            jackOLantern(ctx.at(ArtScene.point(137, 180), turn: 6), s)
        }
    }

    // MARK: - On the disc

    private static func tomb(_ ctx: GraphicsContext, _ s: ArtScene) {
        let R = ArtScene.radius, inner = ArtScene.inner
        let disc = ctx.clipped(to: .circle(R))
        disc.fill(.circle(R), with: .radialGradient(Gradient(colors: [night, night.opacity(0.25), .clear]), center: .zero, startRadius: inner, endRadius: R))
        web(disc.at(ArtScene.point(315, R)), towards: 135)
        for i in 0..<5 {  // drifting mist
            let x = 60 * s.wave(14, phase: Double(i) / 5) + Double(i - 2) * 50
            disc.glow(CGPoint(x: x, y: 128), 62, .white.opacity(0.13))
        }
        for angle in s.dividers {
            longBone(disc.faded(0.5).at(ArtScene.point(angle, (R + inner) / 2 + 2), turn: angle), length: R - inner - 26, width: 5)
        }
        ctx.stroke(.circle(R - 1), with: .color(Color(hex: "#8E6BD1")!.opacity(0.6)), lineWidth: 2)
        ctx.glow(.zero, inner + 26, moon.opacity(0.45))
        ctx.fill(.circle(inner), with: .radialGradient(Gradient(colors: [Color(hex: "#FFFBE6")!, moon, Color(hex: "#E2CF92")!]), center: CGPoint(x: -14, y: -16), startRadius: 5, endRadius: inner * 1.4))
        for (x, y, r) in [(-34.0, -14.0, 7.0), (31, -27, 5), (36, 14, 8), (-26, 31, 6), (8, 42, 4), (-4, -44, 4)] {
            ctx.fill(.circle(CGPoint(x: x, y: y), r), with: .color(Color(hex: "#D3BE7E")!.opacity(0.55)))
            ctx.fill(.circle(CGPoint(x: x + 1, y: y + 1), r * 0.8), with: .color(Color(hex: "#E6D69F")!.opacity(0.7)))
        }
    }

    private static func web(_ ctx: GraphicsContext, towards angle: Double) {
        let spokes = stride(from: angle - 60, through: angle + 60, by: 20).map { $0 }
        for a in spokes { ctx.line(.line(.zero, ArtScene.point(a, 92)), .white.opacity(0.16), 0.8) }
        for r in stride(from: 18.0, through: 84, by: 16) {
            for (a, b) in zip(spokes, spokes.dropFirst()) {
                ctx.line(.curve(ArtScene.point(a, r), ArtScene.point(b, r), bend: ArtScene.point((a + b) / 2, r * 0.86)), .white.opacity(0.16), 0.8)
            }
        }
    }

    // MARK: - Bones

    /// A cartoon bone along the y axis, centred.
    private static func longBone(_ ctx: GraphicsContext, length: Double, width: Double, outlined: Bool = false) {
        let end = length / 2, knob = width * 0.62
        var path = Path(CGRect(x: -width / 2, y: -end, width: width, height: length))
        // Appended, not merged with union(): the fill hides the inner outlines, and merging every bone each frame is slow.
        for y in [-end, end] { for x in [-knob * 0.8, knob * 0.8] { path.addPath(.circle(CGPoint(x: x, y: y), knob)) } }
        if outlined { ctx.inked(path, bone, ink: ink, width: 1.2) } else { ctx.fill(path, with: .color(bone)) }
    }

    /// 1 wide, centred between the eyes.
    private static func skull(_ ctx: GraphicsContext, look: CGVector) {
        let head = Path.ellipse(0, -0.06, 0.5, 0.45).union(Path(roundedRect: CGRect(x: -0.3, y: 0.18, width: 0.6, height: 0.36), cornerRadius: 0.1))
        ctx.inked(head, bone, ink: ink, width: 0.035)
        ctx.clipped(to: head).fill(.ellipse(0.2, 0.3, 0.5, 0.5).symmetricDifference(.ellipse(0.02, 0.1, 0.55, 0.6)), with: .color(boneShade.opacity(0.5)))
        for side in [-1.0, 1] {
            ctx.at(CGPoint(x: side * 0.21, y: 0), turn: side * 12).fill(.ellipse(0, 0, 0.145, 0.165), with: .color(ink))
            let eye = CGPoint(x: side * 0.21 + look.dx * 0.06, y: look.dy * 0.07)
            ctx.glow(eye, 0.12, spirit.opacity(0.7))
            ctx.fill(.circle(eye, 0.042), with: .color(spirit))
        }
        ctx.fill(Path { p in
            p.move(to: CGPoint(x: 0, y: 0.13)); p.addLine(to: CGPoint(x: 0.055, y: 0.23)); p.addLine(to: CGPoint(x: -0.055, y: 0.23)); p.closeSubpath()
        }, with: .color(ink))
        for x in [-0.18, -0.06, 0.06, 0.18] { ctx.line(.line(CGPoint(x: x, y: 0.35), CGPoint(x: x, y: 0.5)), ink, 0.025) }
        ctx.line(.curve(CGPoint(x: -0.38, y: -0.28), CGPoint(x: -0.2, y: -0.4), bend: CGPoint(x: -0.33, y: -0.38)), .white.opacity(0.9), 0.045)
    }

    /// Four bony fingers hooked over the rim.
    private static func hand(_ ctx: GraphicsContext, middle: Double) {
        for i in 0..<4 {
            let angle = middle + (Double(i) - 1.5) * 4.6, reach = [0.0, 4, 3, -2][i]
            for (r, length, width) in [(158.0, 13.0, 5.0), (145, 11, 4.4), (134 - reach, 9, 3.8)] {
                longBone(ctx.at(ArtScene.point(angle, r), turn: angle), length: length, width: width, outlined: true)
            }
        }
    }

    private static func skeleton(_ ctx: GraphicsContext, _ s: ArtScene) {
        let swing = s.wave(1.6)
        func limb(_ from: CGPoint, _ upper: Double, _ lower: Double, _ length: Double) {
            var c = ctx.at(from, turn: upper)
            longBone(c.at(CGPoint(x: 0, y: length / 2)), length: length - 3, width: 3, outlined: true)
            c = c.at(CGPoint(x: 0, y: length), turn: lower)
            longBone(c.at(CGPoint(x: 0, y: length / 2)), length: length - 3, width: 2.8, outlined: true)
        }
        limb(CGPoint(x: -4, y: 24), 26 + 14 * swing, -34, 15)
        limb(CGPoint(x: 4, y: 24), -26 + 14 * swing, 34, 15)
        limb(CGPoint(x: -8, y: -4), 118 + 16 * swing, 48, 13)
        limb(CGPoint(x: 8, y: -4), -118 + 16 * swing, -48, 13)
        longBone(ctx.at(CGPoint(x: 0, y: 9)), length: 24, width: 3, outlined: true)
        for (y, w) in [(0.0, 10.0), (6, 9), (12, 7)] {
            for color in [(ink, 5.0), (bone, 2.8)] {
                ctx.line(.curve(CGPoint(x: -w, y: y - 3), CGPoint(x: w, y: y - 3), bend: CGPoint(x: 0, y: y + 5)), color.0, color.1)
            }
        }
        ctx.inked(.ellipse(0, 23, 7, 4), bone, ink: ink, width: 1.2)
        skull(ctx.at(CGPoint(x: 0, y: -20), turn: -6 * swing, scale: 27), look: s.look)
    }

    // MARK: - Ghosts, bats and pumpkin

    private static func ghost(_ ctx: GraphicsContext, _ s: ArtScene, angle: Double, size: Double, phase: Double) {
        let home = ArtScene.point(angle, 176)
        let c = ctx.at(CGPoint(x: home.x + 3 * s.wave(5, phase: phase), y: home.y + 7 * s.wave(3.2, phase: phase)), turn: 5 * s.wave(4.5, phase: phase), scale: size)
        var glowing = c
        glowing.addFilter(.shadow(color: spirit.opacity(0.7), radius: 0.15))
        let body = Path { p in
            p.move(to: CGPoint(x: -0.5, y: 0.55))
            p.addLine(to: CGPoint(x: -0.5, y: -0.1))
            p.addCurve(to: CGPoint(x: 0.5, y: -0.1), control1: CGPoint(x: -0.5, y: -0.78), control2: CGPoint(x: 0.5, y: -0.78))
            for step in 0...20 {
                let x = 0.5 - Double(step) / 20
                p.addLine(to: CGPoint(x: x, y: 0.55 + 0.09 * sin(x * 19 + s.time * 3)))
            }
            p.closeSubpath()
        }
        glowing.fill(body, with: .linearGradient(Gradient(colors: [.white, Color(hex: "#DDF7EA")!.opacity(0.94), Color(hex: "#B9EBD2")!.opacity(0.6)]),
                                                 startPoint: CGPoint(x: 0, y: -0.6), endPoint: CGPoint(x: 0, y: 0.65)))
        for side in [-1.0, 1] {
            c.fill(.ellipse(side * 0.17 + s.look.dx * 0.05, -0.12 + s.look.dy * 0.05, 0.07, 0.105), with: .color(ink))
            c.fill(.circle(CGPoint(x: side * 0.17 + 0.02 + s.look.dx * 0.05, y: -0.16 + s.look.dy * 0.05), 0.025), with: .color(.white))
            c.fill(.ellipse(side * 0.31, 0.05, 0.07, 0.04), with: .color(Color(hex: "#FF9EB5")!.opacity(0.7)))
        }
        c.fill(.ellipse(0, 0.12, 0.065, 0.09), with: .color(ink))
    }

    private static func bat(_ ctx: GraphicsContext, _ s: ArtScene, _ i: Int) {
        let angle = [335.0, 96, 262, 178][i] + 9 * s.wave(9, phase: Double(i) * 0.27), r = [196.0, 186, 182, 178][i]
        var c = ctx.at(ArtScene.point(angle, r + 5 * s.wave(2.3, phase: Double(i) * 0.4)), scale: [15.0, 13, 12, 10][i])
        c.scaleBy(x: 0.72 + 0.28 * s.wave(0.45, phase: Double(i) * 0.3), y: 1)
        c.fill(Path { p in
            p.move(to: CGPoint(x: 0, y: -0.25))
            for x in [1.0, -1] {
                p.addLine(to: CGPoint(x: x * 0.13, y: -0.5)); p.addLine(to: CGPoint(x: x * 0.24, y: -0.22))
                p.addQuadCurve(to: CGPoint(x: x * 1.35, y: -0.55), control: CGPoint(x: x * 0.7, y: -0.7))
                p.addQuadCurve(to: CGPoint(x: x * 0.95, y: 0.2), control: CGPoint(x: x * 1.35, y: -0.1))
                p.addQuadCurve(to: CGPoint(x: x * 0.5, y: 0.22), control: CGPoint(x: x * 0.72, y: -0.05))
                p.addQuadCurve(to: CGPoint(x: 0, y: 0.45), control: CGPoint(x: x * 0.22, y: 0.05))
                p.addLine(to: CGPoint(x: 0, y: -0.25))
            }
        }, with: .color(Color(hex: "#2A1748")!))
        for x in [-0.09, 0.09] { c.fill(.circle(CGPoint(x: x, y: -0.12), 0.045), with: .color(spirit)) }
    }

    private static func jackOLantern(_ ctx: GraphicsContext, _ s: ArtScene) {
        let flicker = 0.8 + 0.2 * s.wave(0.7) * s.wave(1.9)
        ctx.inked(Path { p in
            p.move(to: CGPoint(x: -3, y: -17)); p.addQuadCurve(to: CGPoint(x: 5, y: -29), control: CGPoint(x: -3, y: -27))
            p.addLine(to: CGPoint(x: 9, y: -26)); p.addQuadCurve(to: CGPoint(x: 4, y: -17), control: CGPoint(x: 3, y: -23))
        }, Color(hex: "#5C8A3A")!, ink: ink, width: 1.4)
        let body = Path.ellipse(-13, 0, 15, 19).union(.ellipse(13, 0, 15, 19)).union(.ellipse(0, 0, 15, 20))
        ctx.inked(body, pumpkin, ink: ink, width: 1.6)
        for x in [-13.0, 13] { ctx.fill(.ellipse(x, 0, 9, 18), with: .color(Color(hex: "#FFA047")!.opacity(0.45))) }
        ctx.line(.ellipse(0, 0, 9, 19.5), Color(hex: "#B95510")!.opacity(0.7), 1)
        let face = Path { p in
            for x in [-1.0, 1] {
                p.move(to: CGPoint(x: x * 5, y: -2)); p.addLine(to: CGPoint(x: x * 16, y: -2)); p.addLine(to: CGPoint(x: x * 11, y: -11)); p.closeSubpath()
            }
            p.move(to: CGPoint(x: -18, y: 4))
            for (x, y) in [(-11.0, 7.0), (-8, 4.5), (-4, 8), (0, 5.5), (4, 8), (8, 4.5), (11, 7), (18, 4)] { p.addLine(to: CGPoint(x: x, y: y)) }
            p.addQuadCurve(to: CGPoint(x: -18, y: 4), control: CGPoint(x: 0, y: 23))
        }
        ctx.glow(.zero, 34, Color(hex: "#FFD34D")!.opacity(0.35 * flicker))
        ctx.fill(face, with: .color(Color(hex: "#FFE066")!.opacity(flicker)))
        ctx.line(face, ink, 1)
    }
}
