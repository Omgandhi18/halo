import SwiftUI

/// The wheel is an old-time cartoon character. Its eyes follow the slice you point at.
enum ToonArt {
    private static let ink = Color(hex: "#1A1423")!, sun = Color(hex: "#FFC928")!, orange = Color(hex: "#FF8A1F")!
    private static let red = Color(hex: "#F0383E")!, glove = Color(hex: "#FFFDF6")!
    private static let line = 4.0

    static func draw(_ layer: Art.Layer, _ ctx: GraphicsContext, _ s: ArtScene) {
        switch layer {
        case .back:
            rays(ctx, s)
            leg(ctx, s, side: -1)
            leg(ctx, s, side: 1)
            arm(ctx, s, side: -1)
            arm(ctx, s, side: 1)
        case .disc: body(ctx, s)
        case .front: eyes(ctx, s)
        }
    }

    private static func rays(_ ctx: GraphicsContext, _ s: ArtScene) {
        let burst = Path.star(18, outer: 178, inner: 158)
        ctx.at(.zero, turn: s.loop(40) * 360).inked(burst, red, ink: ink, width: 3)
        ctx.at(.zero, turn: s.loop(40) * 360).fill(.star(18, outer: 170, inner: 152), with: .color(Color(hex: "#FF6A4D")!))
    }

    private static func body(_ ctx: GraphicsContext, _ s: ArtScene) {
        let R = ArtScene.radius, inner = ArtScene.inner, disc = ctx.clipped(to: .circle(R))
        disc.fill(.circle(R), with: .color(sun.opacity(0.9)))
        // Printed dots that swell towards the lower right, like shading in an old comic.
        let spacing = 9.0
        for row in -17...17 {
            for column in -17...17 {
                let p = CGPoint(x: (Double(column) + (row.isMultiple(of: 2) ? 0 : 0.5)) * spacing, y: Double(row) * spacing)
                let shade = (p.x * 0.6 + p.y * 0.8 + 20) / R
                if shade > 0 { disc.fill(.circle(p, min(4.6, 5.2 * shade)), with: .color(orange.opacity(0.85))) }
            }
        }
        disc.line(Path { $0.addArc(center: .zero, radius: R - 15, startAngle: .degrees(196), endAngle: .degrees(238), clockwise: false) }, .white.opacity(0.95), 8)
        disc.fill(.circle(ArtScene.point(334, R - 15), 4), with: .color(.white.opacity(0.95)))
        for angle in s.dividers { ctx.line(.line(ArtScene.point(angle, inner), ArtScene.point(angle, R)), ink, 2.6) }
        ctx.stroke(.circle(R - line / 2), with: .color(ink), lineWidth: line)
        ctx.fill(.circle(inner), with: .color(glove))
        ctx.stroke(.circle(inner), with: .color(ink), lineWidth: line)
    }

    private static func eyes(_ ctx: GraphicsContext, _ s: ArtScene) {
        let blinking = s.loop(4.2) > 0.965
        for side in [-1.0, 1] {
            let eye = ctx.at(CGPoint(x: side * 21, y: -166), turn: side * 5)
            let white = Path.ellipse(0, 0, 20, blinking ? 3 : 27)
            eye.inked(white, blinking ? sun : .white, ink: ink, width: 3.5)
            if !blinking {
                let inside = eye.clipped(to: white)
                let rest = CGVector(dx: -side * 4, dy: 6)  // slightly cross-eyed when nothing is picked
                let look = s.look == .zero ? rest : CGVector(dx: s.look.dx * 10, dy: s.look.dy * 15)
                inside.fill(.ellipse(look.dx, look.dy, 9, 13), with: .color(ink))
                // The wedge cut out of a pie-cut eye.
                inside.fill(Path { p in
                    p.move(to: CGPoint(x: look.dx, y: look.dy)); p.addLine(to: CGPoint(x: look.dx + 12, y: look.dy - 13)); p.addLine(to: CGPoint(x: look.dx + 13, y: look.dy - 3)); p.closeSubpath()
                }, with: .color(.white))
            }
            let lift = s.look.dy < -0.3 ? -4.0 : 0
            ctx.line(.curve(CGPoint(x: side * 10, y: -201 + lift), CGPoint(x: side * 34, y: -196 + lift), bend: CGPoint(x: side * 24, y: -209 + lift)), ink, 4.5)
        }
    }

    // MARK: - Limbs

    private static func arm(_ ctx: GraphicsContext, _ s: ArtScene, side: Double) {
        let wave = side > 0 ? 9 * s.wave(1.1) : 3 * s.wave(2.7)
        let hand = side > 0 ? CGPoint(x: 176 + wave * 0.4, y: -104) : CGPoint(x: -174, y: 90 + wave)
        let shoulder = side > 0 ? CGPoint(x: 142, y: -36) : CGPoint(x: -136, y: 50)
        ctx.line(.curve(shoulder, hand, bend: side > 0 ? CGPoint(x: 192, y: -48) : CGPoint(x: -180, y: 48)), ink, 9)
        var c = ctx.at(hand, turn: side > 0 ? 8 + wave : -152 + wave)
        c.scaleBy(x: side, y: 1)
        let fingers: [(x: Double, y: Double, turn: Double, length: Double)] = [(-10, -12, -24, 21), (0, -15, -2, 24), (10, -12, 20, 21), (-14, 2, -76, 17)]
        var shape = Path.ellipse(0, 0, 15, 14)
        for f in fingers {
            let finger = Path(roundedRect: CGRect(x: -5.5, y: -f.length, width: 11, height: f.length + 5), cornerRadius: 5.5)
            shape = shape.union(finger.applying(CGAffineTransform(translationX: f.x * 0.75, y: f.y * 0.55).rotated(by: f.turn * .pi / 180)))
        }
        c.inked(shape, glove, ink: ink, width: 3)
        for x in [-5.0, 0, 5] { c.line(.line(CGPoint(x: x, y: -4), CGPoint(x: x * 0.85, y: 4)), ink, 1.8) }
        c.inked(Path(roundedRect: CGRect(x: -12, y: 10, width: 24, height: 9), cornerRadius: 4.5), glove, ink: ink, width: 3)
    }

    private static func leg(_ ctx: GraphicsContext, _ s: ArtScene, side: Double) {
        let tap = side > 0 ? max(0, s.wave(0.9)) * 12 : 0
        let ankle = CGPoint(x: side * 60, y: 184)
        ctx.line(.curve(CGPoint(x: side * 48, y: 138), ankle, bend: CGPoint(x: side * 46, y: 166)), ink, 9)
        var c = ctx.at(ankle, turn: -side * tap)
        c.scaleBy(x: side, y: 1)
        let shoe = Path { p in
            p.move(to: CGPoint(x: -13, y: 18))
            p.addCurve(to: CGPoint(x: 6, y: -4), control1: CGPoint(x: -17, y: 0), control2: CGPoint(x: -10, y: -8))
            p.addCurve(to: CGPoint(x: 43, y: 18), control1: CGPoint(x: 18, y: -2), control2: CGPoint(x: 43, y: -10))
            p.closeSubpath()
        }
        c.inked(shoe, red, ink: ink, width: 3)
        c.inked(Path(roundedRect: CGRect(x: -14, y: 15, width: 58, height: 7), cornerRadius: 3.5), glove, ink: ink, width: 2.5)
        c.line(.curve(CGPoint(x: 21, y: 3), CGPoint(x: 34, y: 8), bend: CGPoint(x: 30, y: 2)), .white, 3.5)
    }
}
