import QuartzCore
import ScreenSaver

/// The part macOS talks to: one per display, plus the thumbnail in System
/// Settings. It decides when to draw; Scene decides what.
///
/// Frames come from the display link of whichever screen the view is on. Since
/// Sonoma the host does not reliably call stopAnimation when the screensaver
/// ends, and keeps old views alive, so the view also listens for the system's
/// own "will stop" notification and lets go of everything then. Without that it
/// goes on drawing, and using power, after the Mac is unlocked.
final class SaverView: ScreenSaverView {
    private static let willStop = Notification.Name("com.apple.screensaver.willstop")

    private var sceneLayer: SceneLayer?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0

    // Read by tools/host.swift.
    @objc private(set) var framesDrawn = 0
    @objc var isDrawing: Bool { link != nil }

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        animationTimeInterval = 1       // the display link draws; the host's own timer only idles
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handleWillStop), name: Self.willStop, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    override func startAnimation() {
        super.startAnimation()
        guard link == nil else { return }
        if sceneLayer == nil {
            let l = SceneLayer(scene: Scene(seed: .random(in: .min ... .max)))
            layer?.addSublayer(l)
            sceneLayer = l
        }
        last = 0
        let l = displayLink(target: self, selector: #selector(tick(_:)))
        let fps = Scene.framesPerSecond
        l.preferredFrameRateRange = CAFrameRateRange(minimum: min(fps, 30), maximum: fps, preferred: fps)
        l.add(to: .main, forMode: .common)
        link = l
    }

    override func stopAnimation() {
        super.stopAnimation()
        link?.invalidate()
        link = nil
    }

    override func animateOneFrame() {}

    @objc func handleWillStop() {
        stopAnimation()
        sceneLayer?.removeFromSuperlayer()
        sceneLayer = nil                // startAnimation makes a new one if this view is used again
    }

    @objc private func tick(_ l: CADisplayLink) {
        // a pause (sleep, a stalled host) must not reach the scene as one huge step
        let dt = last == 0 ? 0 : min(l.timestamp - last, 0.1)
        last = l.timestamp
        sceneLayer?.advance(by: dt, bounds: bounds, backingScale: window?.backingScaleFactor ?? 2)
        framesDrawn += 1
    }
}

/// Draws the scene with Core Graphics, sharp up to 4K and scaled from there.
final class SceneLayer: CALayer {
    private static let maxPixels: CGFloat = 3840 * 2160

    private let scene: Scene?
    private var time: Double = 0

    init(scene: Scene) {
        self.scene = scene
        super.init()
        isOpaque = true
    }

    /// Core Animation copies layers with this one; the copies never draw.
    override init(layer: Any) {
        scene = nil
        super.init(layer: layer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    @MainActor
    func advance(by dt: Double, bounds: CGRect, backingScale: CGFloat) {
        time += dt
        guard bounds.width > 0, bounds.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        frame = bounds
        contentsScale = min(backingScale, (Self.maxPixels / (bounds.width * bounds.height)).squareRoot())
        setNeedsDisplay()
        displayIfNeeded()
        CATransaction.commit()
    }

    override func draw(in ctx: CGContext) {
        nonisolated(unsafe) let ctx = ctx
        nonisolated(unsafe) let me = self
        MainActor.assumeIsolated {
            me.scene?.render(in: ctx, size: me.bounds.size, time: me.time)
        }
    }
}
