import AppKit

extension Scene {
    /// What the screensaver, the preview and the render tool all call: a black
    /// frame, with AppKit drawing (NSString, NSImage) set up to land in it too.
    func render(in ctx: CGContext, size: CGSize, time: Double) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        let outer = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.current = outer }
        draw(in: ctx, size: size, time: time)
    }
}

extension CGContext {
    /// A vertical gradient for large areas, as thin flat bands. At 4K it takes
    /// about a millisecond where `drawLinearGradient` takes nearly thirty.
    func fillGradient(in rect: CGRect, bottom: CGColor, top: CGColor) {
        let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let a = bottom.converted(to: srgb, intent: .defaultIntent, options: nil)?.components,
              let b = top.converted(to: srgb, intent: .defaultIntent, options: nil)?.components else { return }
        saveGState()
        defer { restoreGState() }
        setShouldAntialias(false)       // or the bands show seams where they meet between pixels
        let bands = 256
        let height = rect.height / CGFloat(bands)
        for i in 0..<bands {
            let t = CGFloat(i) / CGFloat(bands - 1)
            setFillColor(CGColor(srgbRed: a[0] + (b[0] - a[0]) * t, green: a[1] + (b[1] - a[1]) * t,
                                 blue: a[2] + (b[2] - a[2]) * t, alpha: 1))
            let y = (rect.minY + CGFloat(i) * height).rounded(.down)
            fill(CGRect(x: rect.minX, y: y, width: rect.width, height: min(height + 1, rect.maxY - y)))
        }
    }
}

/// A soft round light. Make one for each colour in `Scene.init`, and draw it as
/// often as you like: it is a small picture, two or three times as fast to draw
/// as a radial gradient or a smoothly scaled image. The colour's alpha is its
/// strength in the middle.
struct Glow {
    private let image: CGImage?

    init(_ color: CGColor) {
        let n = 512, srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        let middle = CGPoint(x: n / 2, y: n / 2)
        // falls off fast, then slowly, as light does
        let colors = [1, 0.45, 0.12, 0].compactMap { color.copy(alpha: color.alpha * $0) } as CFArray
        if let fade = CGGradient(colorsSpace: srgb, colors: colors, locations: [0, 0.3, 0.65, 1]) {
            ctx?.drawRadialGradient(fade, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(n) / 2, options: [])
        }
        image = ctx?.makeImage()
    }

    func draw(in ctx: CGContext, rect: CGRect) {
        guard let image else { return }
        ctx.saveGState()
        ctx.interpolationQuality = .none
        ctx.draw(image, in: rect)
        ctx.restoreGState()
    }
}

/// Files from the Resources folder.
enum Resources {
    private final class Here {}

    /// Looked up in the bundle this code was loaded from. `Bundle.main` is
    /// Apple's screensaver host once installed, and has none of our files.
    static func url(_ name: String) -> URL? {
        Bundle(for: Here.self).url(forResource: name, withExtension: nil)
    }
}

/// A small repeatable random number generator (SplitMix64).
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
