import SwiftUI

/// Under the sea: an octopus hugs the wheel while fish and bubbles go by.
enum OceanArt {
    private static let deep = Color(hex: "#0A3A6B")!, aqua = Color(hex: "#1A8FB0")!, foam = Color(hex: "#D8FBFF")!
    private static let coral = Color(hex: "#FF7A6B")!, rose = Color(hex: "#F2557E")!, ink = Color(hex: "#07203F")!
    private static let octopus = Color(hex: "#FF7F96")!, octopusDark = Color(hex: "#D94B74")!

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back:
            for (x, y, lean, height) in [(-118.0, 130.0, -46.0, 62.0), (-122, 126, -31, 84), (-126, 120, -18, 70), (138, 102, 26, 66), (142, 96, 11, 56)] {
                weed(ctx.at(CGPoint(x: x, y: y), turn: lean), s, height: height)
            }
            head(ctx.at(CGPoint(x: 0, y: -168 + 2.5 * s.wave(3.6))), s)
        case .disc: water(ctx, s)
        case .front:
            for (angle, dip, side) in [(-52.0, 20.0, -1.0), (-30, 27, -1), (52, 20, 1), (30, 27, 1)] { arm(ctx, s, angle: angle, dip: dip, side: side) }
            coralFan(ctx.at(ArtScene.point(219, 172), turn: 218 - 180))
            starfish(ctx.at(ArtScene.point(143, 164), turn: 12 + 4 * s.wave(5)))
            shell(ctx.at(ArtScene.point(123, 172), turn: -28))
            for i in 0..<3 { fish(ctx, s, i) }
            bubbles(ctx, s)
        }
    }

    private static func water(_ ctx: GraphicsContext, _ s: ArtScene) {
        let R = ArtScene.radius, inner = ArtScene.inner, disc = ctx.clipped(to: .circle(R))
        disc.fill(.circle(R), with: .linearGradient(Gradient(colors: [aqua.opacity(0.95), Color(hex: "#166FA3")!.opacity(0.85), deep.opacity(0.6)]), startPoint: CGPoint(x: 0, y: -R), endPoint: CGPoint(x: 0, y: R)))
        for i in 0..<6 {  // light from the surface
            let x = -110.0 + Double(i) * 42 + 10 * s.wave(8, phase: Double(i) * 0.17), w = 12.0 + 10 * ArtScene.scatter(i, 1)
            disc.fill(Path { p in
                p.move(to: CGPoint(x: x, y: -R)); p.addLine(to: CGPoint(x: x + w, y: -R))
                p.addLine(to: CGPoint(x: x + w * 2.6 + 40, y: R * 0.75)); p.addLine(to: CGPoint(x: x + 20, y: R * 0.75))
            }, with: .linearGradient(Gradient(colors: [.white.opacity(0.26), .white.opacity(0)]), startPoint: CGPoint(x: x, y: -R), endPoint: CGPoint(x: x + 30, y: R * 0.75)))
        }
        for (y, color) in [(118.0, Color(hex: "#C9B27C")!.opacity(0.55)), (128, Color(hex: "#EBD7A0")!.opacity(0.85))] {
            disc.fill(Path { p in
                p.move(to: CGPoint(x: -R, y: R))
                for x in stride(from: -R, through: R, by: 6) { p.addLine(to: CGPoint(x: x, y: y + 4 * sin(x / 22 + y))) }
                p.addLine(to: CGPoint(x: R, y: R))
            }, with: .color(color))
        }
        for angle in s.dividers {
            disc.line(Path { p in
                for r in stride(from: inner + 6, through: R - 4, by: 3) {
                    let q = ArtScene.point(angle + 1.1 * sin(r / 6 + s.time * 1.6), r)
                    if r == inner + 6 { p.move(to: q) } else { p.addLine(to: q) }
                }
            }, foam.opacity(0.28), 1.4)
        }
        ctx.stroke(.circle(R - 1), with: .color(foam.opacity(0.55)), lineWidth: 2)
        // The centre is one big bubble.
        ctx.fill(.circle(inner), with: .radialGradient(Gradient(colors: [deep.opacity(0.75), Color(hex: "#1E86B8")!.opacity(0.9), foam.opacity(0.85)]), center: CGPoint(x: 6, y: 8), startRadius: 18, endRadius: inner * 1.2))
        ctx.stroke(.circle(inner), with: .color(foam.opacity(0.8)), lineWidth: 1.6)
        ctx.line(Path { $0.addArc(center: .zero, radius: inner - 8, startAngle: .degrees(196), endAngle: .degrees(244), clockwise: false) }, .white.opacity(0.85), 4)
        ctx.fill(.circle(ArtScene.point(345, inner - 9), 2.4), with: .color(.white.opacity(0.85)))
    }

    // MARK: - Octopus

    private static func head(_ ctx: GraphicsContext, _ s: ArtScene) {
        let dome = Path { p in
            p.move(to: CGPoint(x: -34, y: 40))
            p.addCurve(to: CGPoint(x: 0, y: -37), control1: CGPoint(x: -30, y: 14), control2: CGPoint(x: -52, y: -37))
            p.addCurve(to: CGPoint(x: 34, y: 40), control1: CGPoint(x: 52, y: -37), control2: CGPoint(x: 30, y: 14))
        }
        ctx.inked(dome, octopus, ink: ink, width: 1.6)
        ctx.clipped(to: dome).fill(dome, with: .linearGradient(Gradient(colors: [.white.opacity(0.35), .clear, octopusDark.opacity(0.7)]), startPoint: CGPoint(x: -20, y: -36), endPoint: CGPoint(x: 18, y: 34)))
        for (x, y, r) in [(-18.0, -24.0, 4.0), (-8, -30, 2.4), (17, -25, 3), (24, -17, 2)] { ctx.fill(.circle(CGPoint(x: x, y: y), r), with: .color(octopusDark.opacity(0.5))) }
        let blinking = s.loop(5) > 0.97
        for x in [-14.0, 14] {
            ctx.inked(.ellipse(x, -3, 9.5, blinking ? 1.5 : 11), .white, ink: ink, width: 1.4)
            guard !blinking else { continue }
            ctx.fill(.ellipse(x + s.look.dx * 4, -2 + s.look.dy * 5, 5.5, 7), with: .color(ink))
            ctx.fill(.circle(CGPoint(x: x + 2 + s.look.dx * 4, y: -5 + s.look.dy * 5), 2.2), with: .color(.white))
        }
        for x in [-25.0, 25] { ctx.fill(.ellipse(x, 8, 5, 3), with: .color(rose.opacity(0.7))) }
    }

    /// A tentacle that comes from the head, over the rim and curls on the disc.
    private static func arm(_ ctx: GraphicsContext, _ s: ArtScene, angle: Double, dip: Double, side: Double) {
        let R = ArtScene.radius, sway = 1.6 * s.wave(3, phase: angle / 90)
        let spine = (0...80).map { step -> (CGPoint, Double) in
            let t = Double(step) / 80
            // Along the outside of the rim first, then over it, ending in a curl.
            let a = angle - side * (abs(angle) - 12) * pow(1 - t, 2) + side * 5 * sin(t * 4) + sway * t
            let r = R + 12 - (dip + 12) * t * t * (3 - 2 * t)
            return (ArtScene.point(a, r), 9 * (1 - 0.72 * t))
        }
        for (extra, color) in [(1.6, ink), (0, octopus)] {
            var shape = Path()
            for (p, w) in spine { shape.addPath(.circle(p, w + extra)) }
            ctx.fill(shape, with: .color(color))
        }
        for (p, w) in spine.enumerated().filter({ $0.offset.isMultiple(of: 11) && $0.offset > 30 }).map(\.element) {
            ctx.fill(.circle(p, w * 0.42), with: .color(Color(hex: "#FFD0D8")!))
        }
    }

    // MARK: - Sea life

    private static func fish(_ ctx: GraphicsContext, _ s: ArtScene, _ i: Int) {
        let clockwise = i != 1
        let angle = (clockwise ? 1 : -1) * s.loop([26.0, 34, 30][i], phase: [0.21, 0.42, 0.6][i]) * 360
        var c = ctx.at(ArtScene.point(angle, [177.0, 184, 181][i] + 4 * s.wave(2.4, phase: Double(i) * 0.3)), turn: angle + (clockwise ? 0 : 180), scale: [1.0, 0.85, 0.75][i])
        // Roll over at the sides, so fish are never belly up.
        let roll = max(-1, min(1, cos(angle * .pi / 180) * 6))
        c.scaleBy(x: 1, y: clockwise ? roll : -roll)
        let (body, stripe) = [(Color(hex: "#FF9D2E")!, Color.white), (Color(hex: "#FFE14D")!, Color(hex: "#3B6FE0")!), (Color(hex: "#8C7BFF")!, Color(hex: "#FFD6F5")!)][i]
        var tail = c.at(CGPoint(x: -13, y: 0))
        tail.scaleBy(x: 0.8 + 0.2 * s.wave(0.5, phase: Double(i) * 0.3), y: 1)
        tail.inked(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: -12, y: -9)); $0.addQuadCurve(to: CGPoint(x: -12, y: 9), control: CGPoint(x: -7, y: 0)); $0.closeSubpath() }, body, ink: ink, width: 1.3)
        c.inked(Path { $0.move(to: CGPoint(x: -6, y: -8)); $0.addQuadCurve(to: CGPoint(x: 6, y: -9), control: CGPoint(x: 0, y: -18)) }, body, ink: ink, width: 1.3)
        let shape = Path.ellipse(0, 0, 16, 10.5)
        c.inked(shape, body, ink: ink, width: 1.3)
        let skin = c.clipped(to: shape)
        for x in [-8.0, 3] { skin.line(.curve(CGPoint(x: x, y: -12), CGPoint(x: x, y: 12), bend: CGPoint(x: x + 5, y: 0)), stripe, 4) }
        c.fill(.circle(CGPoint(x: 9.5, y: -2.5), 3.1), with: .color(.white))
        c.fill(.circle(CGPoint(x: 10.3, y: -2.5), 1.7), with: .color(ink))
    }

    private static func bubbles(_ ctx: GraphicsContext, _ s: ArtScene) {
        let reach = ArtScene.radius + ArtView.margin
        for i in 0..<16 {
            let t = s.loop(7 + 6 * ArtScene.scatter(i, 3), phase: ArtScene.scatter(i, 4)), r = 2.5 + 5 * ArtScene.scatter(i, 5)
            let p = CGPoint(x: (ArtScene.scatter(i, 6) * 2 - 1) * 165 + 6 * s.wave(2.5, phase: ArtScene.scatter(i, 7)), y: reach * (1 - 2 * t))
            let c = ctx.faded(min(1, 5 * t, 5 * (1 - t)) * 0.85)
            c.fill(.circle(p, r), with: .color(foam.opacity(0.22)))
            c.stroke(.circle(p, r), with: .color(foam.opacity(0.9)), lineWidth: 1)
            c.fill(.circle(CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.35), r * 0.22), with: .color(.white))
        }
    }

    private static func weed(_ ctx: GraphicsContext, _ s: ArtScene, height: Double) {
        let blade = Path { p in
            for step in 0...12 {
                let t = Double(step) / 12, x = 7 * t * sin(t * 5 + s.time * 1.3 + height)
                if step == 0 { p.move(to: CGPoint(x: x, y: 0)) } else { p.addLine(to: CGPoint(x: x, y: -height * t)) }
            }
        }
        ctx.line(blade, ink, 9)
        ctx.line(blade, Color(hex: height > 65 ? "#47C07B" : "#2FA66A")!, 6.5)
    }

    private static func coralFan(_ ctx: GraphicsContext) {
        let branches = Path { p in
            for (x1, y1, x2, y2) in [(0.0, 16.0, 0.0, -24.0), (0, 4, -15, -14), (0, 0, 14, -17), (-9, -7, -9, -22), (8, -10, 21, -11), (-12, -11, -22, -10)] {
                p.move(to: CGPoint(x: x1, y: y1)); p.addLine(to: CGPoint(x: x2, y: y2))
            }
        }
        ctx.line(branches, ink, 10)
        ctx.line(branches, coral, 7)
        ctx.at(CGPoint(x: -1.4, y: -1.2)).line(branches, Color(hex: "#FFB3A3")!.opacity(0.8), 1.6)
    }

    private static func starfish(_ ctx: GraphicsContext) {
        let star = Path.star(5, outer: 17, inner: 8)
        ctx.stroke(star, with: .color(ink), style: StrokeStyle(lineWidth: 10, lineJoin: .round))
        ctx.stroke(star, with: .color(Color(hex: "#FFB43B")!), style: StrokeStyle(lineWidth: 7, lineJoin: .round))
        ctx.fill(star, with: .color(Color(hex: "#FFB43B")!))
        for i in 0..<5 { for r in [6.0, 12] { ctx.fill(.circle(ArtScene.point(Double(i) * 72, r), 1.4), with: .color(Color(hex: "#E07A1F")!)) } }
        for x in [-3.5, 3.5] { ctx.fill(.circle(CGPoint(x: x, y: 0), 1.7), with: .color(ink)) }
        ctx.line(.curve(CGPoint(x: -2.5, y: 4), CGPoint(x: 2.5, y: 4), bend: CGPoint(x: 0, y: 6.5)), ink, 1.2)
    }

    private static func shell(_ ctx: GraphicsContext) {
        let fan = Path { p in
            p.move(to: CGPoint(x: 0, y: 11))
            for i in 0...6 {
                let q = ArtScene.point(-66 + Double(i) * 22, 17)
                p.addQuadCurve(to: CGPoint(x: q.x, y: q.y + 6), control: CGPoint(x: q.x * 1.12 - 2, y: q.y + 2))
            }
            p.closeSubpath()
        }
        ctx.inked(fan, Color(hex: "#FFD9E6")!, ink: ink, width: 1.4)
        for i in 0..<5 { let q = ArtScene.point(-44 + Double(i) * 22, 14); ctx.line(.line(CGPoint(x: 0, y: 10), CGPoint(x: q.x, y: q.y + 6)), rose.opacity(0.6), 1.2) }
    }
}
