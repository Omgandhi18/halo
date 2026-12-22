import SwiftUI

/// Deep space: a nebula on the disc, a ringed planet, an astronaut, and a rocket circling the rim.
enum GalaxyArt {
    private static let violet = Color(hex: "#7B3FE4")!, magenta = Color(hex: "#F03FA5")!, teal = Color(hex: "#29C8E8")!
    private static let ink = Color(hex: "#0B0A1F")!, gold = Color(hex: "#FFD27A")!
    private static let orbit = 172.0

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back:
            ctx.stroke(.circle(orbit), with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 1, dash: [2, 7], dashPhase: -s.time * 4))
            ctx.stroke(.circle(ArtScene.radius + 2), with: .color(violet.opacity(0.55)), lineWidth: 5)
        case .disc: nebula(ctx, s)
        case .front:
            rocket(ctx, s)
            planet(ctx.at(ArtScene.point(48, 188), turn: -18), s)
            moon(ctx.at(ArtScene.point(131, 178)))
            astronaut(ctx.at(CGPoint(x: -134 + 4 * s.wave(7), y: 132 + 6 * s.wave(5)), turn: -14 + 8 * s.wave(9)), s)
        }
    }

    private static func nebula(_ ctx: GraphicsContext, _ s: ArtScene) {
        let R = ArtScene.radius, inner = ArtScene.inner, disc = ctx.clipped(to: .circle(R))
        for (angle, r, size, color, alpha) in [(300.0, 90.0, 120.0, violet, 0.75), (50, 85, 105, magenta, 0.5), (170, 95, 115, teal, 0.4), (230, 105, 80, magenta, 0.35), (110, 60, 90, violet, 0.6)] {
            disc.glow(ArtScene.point(angle + 5 * s.wave(20), r), size, color.opacity(alpha))
        }
        for i in 0..<110 {
            let a = ArtScene.scatter(i, 1) * 360, r = inner + (R - inner) * ArtScene.scatter(i, 2).squareRoot()
            let size = 0.5 + 1.1 * pow(ArtScene.scatter(i, 3), 3), twinkle = 0.55 + 0.45 * s.wave(2 + 3 * ArtScene.scatter(i, 4), phase: ArtScene.scatter(i, 5))
            disc.fill(.circle(ArtScene.point(a, r), size), with: .color((i % 7 == 0 ? gold : .white).opacity(twinkle)))
        }
        for i in 0..<5 {
            let a = [22.0, 101, 158, 252, 338][i], c = disc.at(ArtScene.point(a, [138.0, 134, 140, 136, 70][i]), scale: 0.8 + 0.3 * s.wave(3, phase: Double(i) * 0.2))
            c.glow(.zero, 9, .white.opacity(0.35))
            c.fill(.star(4, outer: 7, inner: 1.3), with: .color(.white))
        }
        let t = s.loop(6)
        if t < 0.14 {  // a shooting star now and then
            let head = CGPoint(x: -150 + 300 * t / 0.14, y: -110 + 90 * t / 0.14)
            disc.stroke(.line(head, CGPoint(x: head.x - 46, y: head.y - 14)), with: .linearGradient(Gradient(colors: [.white, .white.opacity(0)]), startPoint: head, endPoint: CGPoint(x: head.x - 46, y: head.y - 14)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        for angle in s.dividers {
            disc.stroke(.line(ArtScene.point(angle, inner + 14), ArtScene.point(angle, R - 8)), with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: 1, dash: [1, 5]))
        }
        ctx.glow(.zero, inner + 24, Color(hex: "#FF9D5C")!.opacity(0.75))
        ctx.at(.zero, turn: s.loop(24) * 360).stroke(.circle(inner + 3), with: .conicGradient(Gradient(colors: [gold, magenta, violet, teal, gold]), center: .zero), lineWidth: 6)
        ctx.fill(.circle(inner), with: .color(ink))
    }

    private static func planet(_ ctx: GraphicsContext, _ s: ArtScene) {
        let globe = Path.circle(25), ring = Path.ellipse(0, 0, 45, 12)
        let colors = Gradient(colors: [Color(hex: "#FFE9B8")!, Color(hex: "#F6A3C6")!, Color(hex: "#B07CF7")!])
        ctx.stroke(ring, with: .linearGradient(colors, startPoint: CGPoint(x: -45, y: 0), endPoint: CGPoint(x: 45, y: 0)), lineWidth: 6)
        ctx.fill(globe, with: .radialGradient(Gradient(colors: [Color(hex: "#FFD9A0")!, Color(hex: "#F58A5B")!, Color(hex: "#8E3B7A")!]), center: CGPoint(x: -9, y: -10), startRadius: 2, endRadius: 40))
        let surface = ctx.clipped(to: globe)
        for (y, h, a) in [(-12.0, 4.0, 0.35), (-2, 6, 0.28), (11, 4, 0.3)] {
            surface.fill(Path(ellipseIn: CGRect(x: -34, y: y, width: 68, height: h)), with: .color(Color(hex: "#FFF0D0")!.opacity(a)))
        }
        // The near half of the ring passes in front.
        let front = ctx.clipped(to: Path(CGRect(x: -60, y: 0, width: 120, height: 40)))
        front.stroke(ring, with: .linearGradient(colors, startPoint: CGPoint(x: -45, y: 0), endPoint: CGPoint(x: 45, y: 0)), lineWidth: 6)
        front.stroke(.ellipse(0, 0, 39, 9.5), with: .color(ink.opacity(0.35)), lineWidth: 1)
    }

    private static func moon(_ ctx: GraphicsContext) {
        ctx.fill(.circle(15), with: .radialGradient(Gradient(colors: [Color(hex: "#F4F5FF")!, Color(hex: "#9AA0C9")!]), center: CGPoint(x: -5, y: -6), startRadius: 1, endRadius: 24))
        for (x, y, r) in [(-5.0, -3.0, 3.2), (5, 4, 4), (3, -8, 2), (-6, 7, 2.2)] { ctx.fill(.circle(CGPoint(x: x, y: y), r), with: .color(Color(hex: "#8389B5")!.opacity(0.6))) }
    }

    private static func rocket(_ ctx: GraphicsContext, _ s: ArtScene) {
        let angle = s.loop(18, phase: 0.65) * 360
        for i in 1...16 {
            let p = ArtScene.point(angle - 7 - Double(i) * 1.9, orbit + 2 * s.wave(0.5, phase: Double(i) * 0.13))
            ctx.glow(p, 6.5 - Double(i) * 0.3, (i < 5 ? gold : magenta).opacity(0.75 * (1 - Double(i) / 17)))
        }
        let c = ctx.at(ArtScene.point(angle, orbit), turn: angle + 90)
        let flame = 13 + 4 * s.wave(0.16)
        c.fill(Path { $0.move(to: CGPoint(x: -5, y: 13)); $0.addQuadCurve(to: CGPoint(x: 5, y: 13), control: CGPoint(x: 0, y: 13 + flame * 2)) }, with: .color(Color(hex: "#FF9A3D")!))
        c.fill(Path { $0.move(to: CGPoint(x: -2.5, y: 13)); $0.addQuadCurve(to: CGPoint(x: 2.5, y: 13), control: CGPoint(x: 0, y: 13 + flame)) }, with: .color(Color(hex: "#FFF3B0")!))
        for x in [-1.0, 1] {
            c.inked(Path { $0.move(to: CGPoint(x: x * 6, y: 2)); $0.addQuadCurve(to: CGPoint(x: x * 14, y: 16), control: CGPoint(x: x * 14, y: 5)); $0.addLine(to: CGPoint(x: x * 5, y: 12)); $0.closeSubpath() }, magenta, ink: ink, width: 1.3)
        }
        let hull = Path { p in
            p.move(to: CGPoint(x: 0, y: -22))
            p.addCurve(to: CGPoint(x: 6, y: 13), control1: CGPoint(x: 11, y: -12), control2: CGPoint(x: 10, y: 4))
            p.addLine(to: CGPoint(x: -6, y: 13))
            p.addCurve(to: CGPoint(x: 0, y: -22), control1: CGPoint(x: -10, y: 4), control2: CGPoint(x: -11, y: -12))
        }
        c.inked(hull, Color(hex: "#F5F6FF")!, ink: ink, width: 1.3)
        c.clipped(to: hull).fill(Path(CGRect(x: -12, y: -24, width: 24, height: 11)), with: .color(magenta))
        c.inked(.circle(CGPoint(x: 0, y: -4), 3.6), teal, ink: ink, width: 1.3)
    }

    private static func astronaut(_ ctx: GraphicsContext, _ s: ArtScene) {
        let suit = Color(hex: "#F2F3FB")!, shade = Color(hex: "#C5C9E3")!
        ctx.line(.curve(CGPoint(x: 6, y: 8), CGPoint(x: 42, y: -20), bend: CGPoint(x: 38, y: 24)), .white.opacity(0.75), 1.6)  // tether to the wheel
        ctx.inked(Path(roundedRect: CGRect(x: -15, y: -3, width: 30, height: 25), cornerRadius: 6), shade, ink: ink, width: 1.5)
        for x in [-1.0, 1] {
            let kick = 8 * s.wave(3, phase: x * 0.2)
            ctx.at(CGPoint(x: x * 6, y: 18), turn: -x * 14 + kick).inked(Path(roundedRect: CGRect(x: -5, y: 0, width: 10, height: 18), cornerRadius: 4.5), suit, ink: ink, width: 1.5)
            let raise = x > 0 ? -128 + 18 * s.wave(1.4) : 48
            ctx.at(CGPoint(x: x * 10, y: 3), turn: raise).inked(Path(roundedRect: CGRect(x: -4, y: 0, width: 8, height: 18), cornerRadius: 4), suit, ink: ink, width: 1.5)
        }
        ctx.inked(Path(roundedRect: CGRect(x: -11, y: -4, width: 22, height: 26), cornerRadius: 8), suit, ink: ink, width: 1.5)
        for (x, color) in [(-4.0, magenta), (0, gold), (4, teal)] { ctx.fill(.circle(CGPoint(x: x, y: 10), 1.6), with: .color(color)) }
        ctx.inked(.circle(CGPoint(x: 0, y: -15), 16), suit, ink: ink, width: 1.5)
        let visor = Path(roundedRect: CGRect(x: -11.5, y: -24, width: 23, height: 17), cornerRadius: 8)
        ctx.inked(visor, Color(hex: "#23204F")!, ink: ink, width: 1)
        let glass = ctx.clipped(to: visor)
        glass.glow(CGPoint(x: 8 + s.look.dx * 4, y: -10 + s.look.dy * 4), 15, magenta.opacity(0.8))
        glass.line(.curve(CGPoint(x: -8, y: -14), CGPoint(x: -1, y: -21), bend: CGPoint(x: -7, y: -20)), .white.opacity(0.9), 2.4)
    }
}
