import AppKit

/// The picture. This is the file to change.
///
/// One Scene is made per screen. `draw` is called for every frame and paints
/// the whole of it: the origin is bottom left, y goes up, and lengths are in
/// points. The example is a range of hills drifting past under the stars.
@MainActor
final class Scene {
    /// How often to draw. 30 is enough for slow movement and costs half as much as 60.
    static let framesPerSecond: Float = 30

    private struct Star { var x, y, size, phase: Double }
    private let stars: [Star]
    private let ridgePhases: [Double]

    /// Anything random comes from the seed, so the same seed gives the same picture.
    init(seed: UInt64) {
        var random = SeededRandom(seed: seed)
        stars = (0..<140).map { _ in
            Star(x: .random(in: 0...1, using: &random), y: .random(in: 0.35...1, using: &random),
                 size: .random(in: 0.0008...0.0026, using: &random), phase: .random(in: 0...(2 * .pi), using: &random))
        }
        ridgePhases = (0..<5).map { _ in .random(in: 0...100, using: &random) }
    }

    /// `time` is seconds since the screensaver started.
    func draw(in ctx: CGContext, size: CGSize, time: Double) {
        drawSky(in: ctx, size: size, time: time)
        drawStars(in: ctx, size: size, time: time)
        for i in ridgePhases.indices { drawRidge(i, in: ctx, size: size, time: time) }
    }

    private func drawSky(in ctx: CGContext, size: CGSize, time: Double) {
        let hue = 0.68 + 0.08 * sin(time / 40)      // the dusk slowly turns from blue to violet
        ctx.fillGradient(in: CGRect(origin: .zero, size: size),
                         bottom: color(hue + 0.12, 0.55, 0.60), top: color(hue, 0.70, 0.10))
    }

    private func drawStars(in ctx: CGContext, size: CGSize, time: Double) {
        for star in stars {
            let x = (star.x + time / 900).truncatingRemainder(dividingBy: 1) * size.width
            let d = max(1, star.size * 2 * size.height)
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.45 + 0.4 * sin(time * 0.9 + star.phase)))
            ctx.fillEllipse(in: CGRect(x: x, y: star.y * size.height, width: d, height: d))
        }
    }

    /// Ridge 0 is the farthest: palest, highest and slowest.
    private func drawRidge(_ i: Int, in ctx: CGContext, size: CGSize, time: Double) {
        let depth = Double(i) / Double(ridgePhases.count - 1)
        let offset = ridgePhases[i] + time * (0.01 + 0.05 * depth)
        let base = 0.40 - 0.32 * depth

        let path = CGMutablePath()
        path.move(to: .zero)
        let step = max(2, size.width / 300)
        for x in stride(from: 0, through: size.width + step, by: step) {
            let u = x / size.height * 2 + offset    // by height, so hills keep their shape on a wide screen
            let hill = sin(u * 1.3) * 0.5 + sin(u * 2.9 + 1) * 0.3 + sin(u * 6.7 + 2) * 0.1
            path.addLine(to: CGPoint(x: x, y: (base + hill * 0.10) * size.height))
        }
        path.addLine(to: CGPoint(x: size.width + step, y: 0))
        path.closeSubpath()

        ctx.addPath(path)
        ctx.setFillColor(color(0.72, 0.45 + 0.2 * depth, 0.42 - 0.36 * depth))
        ctx.fillPath()
    }

    private func color(_ hue: Double, _ saturation: Double, _ brightness: Double) -> CGColor {
        NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: brightness, alpha: 1).cgColor
    }
}
