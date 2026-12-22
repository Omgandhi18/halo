import SwiftUI

/// Illustrations a theme can put on and around the wheel.
enum Art: String, Codable, CaseIterable {
    case sakura, haunted, pixel, toon, galaxy, ocean

    /// Where a drawing sits: behind the disc, printed on it, or on top of its rim (still under the icons).
    enum Layer { case back, disc, front }

    func draw(_ layer: Layer, _ ctx: GraphicsContext, _ scene: ArtScene) {
        switch self {
        case .sakura: SakuraArt.draw(layer, ctx, scene)
        case .haunted: HauntedArt.draw(layer, ctx, scene)
        case .pixel: PixelArt.draw(layer, ctx, scene)
        case .toon: ToonArt.draw(layer, ctx, scene)
        case .galaxy: GalaxyArt.draw(layer, ctx, scene)
        case .ocean: OceanArt.draw(layer, ctx, scene)
        }
    }

    /// Falls back to the system font if a Mac doesn't have it.
    func font(size: Double) -> Font {
        switch self {
        case .sakura: .custom("HiraMaruProN-W4", size: size)
        case .haunted: .custom("Chalkduster", size: size * 0.95)
        case .pixel: .custom("Krungthep", size: size)
        case .toon: .custom("ChalkboardSE-Bold", size: size * 1.05)
        case .galaxy: .custom("Futura-Medium", size: size)
        case .ocean: .system(size: size, weight: .semibold, design: .rounded)
        }
    }

    /// Pixel art moves in steps, like the machines it copies.
    var frameInterval: Double { self == .pixel ? 1.0 / 8 : 1.0 / 30 }

    /// The scheme for text in the centre, when the art paints something bright or dark there.
    var centerScheme: ColorScheme? { self == .haunted ? .light : nil }

    /// The outline of the disc. Sakura gets one petal per slice.
    func discShape(count: Int) -> AnyShape {
        switch self {
        case .sakura: AnyShape(Flower(petals: Flower.petals(for: count)))
        case .pixel: AnyShape(Pixelated(base: Circle()))
        default: AnyShape(Circle())
        }
    }

    func highlightShape(_ wedge: Wedge, count: Int) -> AnyShape {
        switch self {
        case .sakura:
            var petal = wedge
            petal.petals = Flower.petals(for: count)
            return AnyShape(petal)
        case .pixel: return AnyShape(Pixelated(base: wedge))
        default: return AnyShape(wedge)
        }
    }
}

/// What a drawing needs to know. All art is drawn for a wheel of radius 150 centred on (0, 0) and scaled to fit.
struct ArtScene {
    static let radius = 150.0
    static let inner = radius * Layout.innerRatio

    let count: Int
    /// Points at the highlighted slice, or zero when nothing is picked. Eyes follow it.
    let look: CGVector
    let time: Double

    /// Clockwise degrees from 12 o'clock.
    static func point(_ degrees: Double, _ r: Double) -> CGPoint {
        CGPoint(x: r * sin(degrees * .pi / 180), y: -r * cos(degrees * .pi / 180))
    }

    /// The angles between slices, where dividers go.
    var dividers: [Double] {
        count > 1 ? (0..<count).map { (Double($0) + 0.5) * 360 / Double(count) } : []
    }

    /// A slow swing between -1 and 1.
    func wave(_ seconds: Double, phase: Double = 0) -> Double { sin((time / seconds + phase) * 2 * .pi) }

    /// 0 to 1, starting again every `seconds`.
    func loop(_ seconds: Double, phase: Double = 0) -> Double {
        (time / seconds + phase).truncatingRemainder(dividingBy: 1)
    }

    /// The same "random" number between 0 and 1 for the same inputs, so scattered things stay put.
    static func scatter(_ i: Int, _ salt: Int) -> Double {
        let v = sin(Double(i) * 12.9898 + Double(salt) * 78.233) * 43758.5453
        return v - v.rounded(.down)
    }
}

/// One layer of a theme's art, animated while the wheel is showing.
struct ArtView: View {
    /// Room around the wheel for things that stick out, for a wheel of radius 150.
    nonisolated static let margin = 62.0
    /// A moment that looks good in stills.
    private static let stillTime = 2.6

    let art: Art
    let layer: Art.Layer
    let radius: Double
    let count: Int
    let highlighted: Int?
    let isAnimated: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func margin(radius: Double) -> Double { margin * radius / ArtScene.radius }

    var body: some View {
        let moves = isAnimated && !reduceMotion
        let scale = radius / ArtScene.radius
        TimelineView(.animation(minimumInterval: art.frameInterval, paused: !moves)) { timeline in
            Canvas { context, size in
                var ctx = context
                ctx.translateBy(x: size.width / 2, y: size.height / 2)
                ctx.scaleBy(x: scale, y: scale)
                art.draw(layer, ctx, ArtScene(count: count, look: look,
                                              time: moves ? timeline.date.timeIntervalSinceReferenceDate : Self.stillTime))
            }
        }
        .frame(width: (ArtScene.radius + Self.margin) * 2 * scale, height: (ArtScene.radius + Self.margin) * 2 * scale)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var look: CGVector {
        guard let highlighted else { return .zero }
        let a = WheelGeometry.angle(of: highlighted, count: count)
        return CGVector(dx: sin(a), dy: -cos(a))
    }
}

// MARK: - Shapes

/// A disc with a notched petal per slice, like a cherry blossom.
struct Flower: Shape {
    let petals: Int

    /// Few slices would make fat, odd petals, so those get two or more each. Petals stay centred on slices.
    static func petals(for count: Int) -> Int {
        let n = max(count, 1)
        return n >= 5 ? n : n * Int((5.0 / Double(n)).rounded(.up))
    }

    /// The rim at an angle, as a share of the full radius.
    static func rim(at angle: Double, petals: Int) -> Double {
        let phase = (angle * Double(petals) / (2 * .pi)).truncatingRemainder(dividingBy: 1)
        let u = abs(phase - phase.rounded()) * 2  // 0 at a petal's middle, 1 between petals
        return 1 - 0.13 * pow(u, 3) - 0.045 * exp(-pow(u / 0.13, 2))
    }

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        var path = Path()
        for degree in stride(from: 0.0, to: 360, by: 0.75) {
            let a = degree * .pi / 180, edge = r * Self.rim(at: a, petals: petals)
            let p = CGPoint(x: rect.midX + edge * sin(a), y: rect.midY - edge * cos(a))
            if degree == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

/// Any shape redrawn in square blocks.
struct Pixelated<Base: Shape>: Shape {
    static var blocksAcross: Int { 60 }  // a block is 5 points on a wheel of radius 150
    let base: Base

    func path(in rect: CGRect) -> Path {
        let source = base.path(in: rect)
        let block = min(rect.width, rect.height) / Double(Self.blocksAcross)
        var path = Path()
        for row in 0..<Self.blocksAcross {
            var start: Int?
            for column in 0...Self.blocksAcross {
                let center = CGPoint(x: rect.minX + (Double(column) + 0.5) * block, y: rect.minY + (Double(row) + 0.5) * block)
                let isInside = column < Self.blocksAcross && source.contains(center)
                if isInside, start == nil { start = column }
                if !isInside, let first = start {
                    path.addRect(CGRect(x: rect.minX + Double(first) * block, y: rect.minY + Double(row) * block,
                                        width: Double(column - first) * block, height: block))
                    start = nil
                }
            }
        }
        return path
    }
}

// MARK: - Drawing helpers

extension GraphicsContext {
    /// A copy that draws around `point`, turned clockwise and scaled.
    func at(_ point: CGPoint, turn degrees: Double = 0, scale: Double = 1) -> GraphicsContext {
        var copy = self
        copy.translateBy(x: point.x, y: point.y)
        copy.rotate(by: .degrees(degrees))
        copy.scaleBy(x: scale, y: scale)
        return copy
    }

    func faded(_ opacity: Double) -> GraphicsContext {
        var copy = self
        copy.opacity *= opacity
        return copy
    }

    func clipped(to path: Path) -> GraphicsContext {
        var copy = self
        copy.clip(to: path)
        return copy
    }

    /// Fill with an outline around the outside, as in a cartoon.
    func inked(_ path: Path, _ fill: Color, ink: Color, width: Double) {
        stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width * 2, lineCap: .round, lineJoin: .round))
        self.fill(path, with: .color(fill))
    }

    func line(_ path: Path, _ color: Color, _ width: Double) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// A soft round glow.
    func glow(_ center: CGPoint, _ radius: Double, _ color: Color) {
        fill(Path.circle(center, radius), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: center, startRadius: 0, endRadius: radius))
    }
}

extension Path {
    static func circle(_ r: Double) -> Path { circle(.zero, r) }

    static func circle(_ center: CGPoint, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    }

    static func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    static func curve(_ start: CGPoint, _ end: CGPoint, bend: CGPoint) -> Path {
        Path { $0.move(to: start); $0.addQuadCurve(to: end, control: bend) }
    }

    static func line(_ start: CGPoint, _ end: CGPoint) -> Path {
        Path { $0.move(to: start); $0.addLine(to: end) }
    }

    /// A star with `points` tips, first tip up.
    static func star(_ points: Int, outer: Double, inner: Double) -> Path {
        Path { path in
            for i in 0..<(points * 2) {
                let p = ArtScene.point(Double(i) * 180 / Double(points), i.isMultiple(of: 2) ? outer : inner)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
        }
    }
}
