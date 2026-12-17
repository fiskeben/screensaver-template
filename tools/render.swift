import AppKit

/// Draws the scene to files, without a window, and checks what came out.
///   render frames <dir> <seconds>...     stills at each time, and in other screen shapes
///   render soak <dir>                    an hour of frames
///   render thumbnail <dir> <seconds>     the picture for System Settings
/// SEED in the environment picks another arrangement.
@main
@MainActor
struct Render {
    static let seed = ProcessInfo.processInfo.environment["SEED"].flatMap(UInt64.init) ?? 1
    static var failures = 0

    static func main() throws {
        let args = Array(CommandLine.arguments.dropFirst())
        setlinebuf(stdout)
        guard args.count >= 2 else { print("usage: render frames|soak|thumbnail <dir> [seconds...]"); exit(2) }
        let dir = URL(fileURLWithPath: args[1], isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let times = args.dropFirst(2).compactMap(Double.init)
        switch args[0] {
        case "frames": try frames(to: dir, at: times.isEmpty ? [1, 10, 30] : times.sorted())
        case "soak": try soak(to: dir)
        case "thumbnail": try thumbnail(to: dir, at: times.first ?? 10)
        default: print("no such command: \(args[0])"); exit(2)
        }
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: Commands

    static func frames(to dir: URL, at times: [Double]) throws {
        let hd = CGSize(width: 1920, height: 1080)
        let film = Film(size: hd), timed = Film(size: hd)     // timing moves its film on, so it has its own
        var stills: [Data] = []
        var slowest = (ms: 0.0, at: 0.0)
        for t in times {
            film.run(to: t)
            let still = film.still(scale: 1)
            stills.append(pixels(still))
            try save(still, dir, "screen-\(label(t))s")
            timed.run(to: t)
            let ms = timed.milliseconds(scale: 2, frames: 20)
            if ms > slowest.ms { slowest = (ms, t) }
        }
        if stills.contains(where: isFlat) { report(false, "a frame is one flat colour: nothing was drawn") }
        if stills.count > 1 { report(Set(stills).count == stills.count, "the picture changes over time") }

        let mid = times[times.count / 2]
        for (name, size, scale) in [("ultrawide", CGSize(width: 3440, height: 1440), 0.5),
                                    ("portrait", CGSize(width: 1080, height: 1920), 0.5),
                                    ("settings-preview", CGSize(width: 296, height: 184), 2)] {
            let other = Film(size: size)
            other.run(to: mid)
            try save(other.still(scale: scale), dir, "\(name)-\(label(mid))s")
        }

        let budget = 500 / Double(Scene.framesPerSecond)
        report(slowest.ms <= budget, String(format: "%.1f ms a frame at 4K (slowest, at %@ s), of %.1f allowed at %.0f frames a second",
                                            slowest.ms, label(slowest.at), budget, Scene.framesPerSecond))
    }

    static func soak(to dir: URL) throws {
        let film = Film(size: CGSize(width: 1920, height: 1080))
        film.run(to: 60)
        let early = film.milliseconds(scale: 0.25, frames: 600), memory = footprint()
        for minute in stride(from: 10, through: 60, by: 10) {
            film.run(to: Double(minute) * 60)
            print("      \(minute) of 60 minutes drawn")
        }
        let late = film.milliseconds(scale: 0.25, frames: 600), grown = footprint() - memory
        try save(film.still(scale: 1), dir, "after-an-hour")
        report(late < early * 1.5 + 0.2, String(format: "%.2f ms a frame after a minute, %.2f after an hour", early, late))
        report(grown < 50, String(format: "memory grew by %.0f MB in an hour", max(0, grown)))
    }

    static func thumbnail(to dir: URL, at time: Double) throws {
        let film = Film(size: CGSize(width: 720, height: 464))
        film.run(to: time)
        try save(film.still(scale: 0.25), dir, "thumbnail")
        try save(film.still(scale: 0.5), dir, "thumbnail@2x")
    }

    // MARK: Helpers

    static func report(_ ok: Bool, _ what: String) {
        print(ok ? "ok    \(what)" : "FAIL  \(what)")
        if !ok { failures += 1 }
    }

    static func label(_ t: Double) -> String { t == t.rounded() ? String(Int(t)) : String(t) }

    static func save(_ image: CGImage, _ dir: URL, _ name: String) throws {
        let url = dir.appendingPathComponent(name + ".png")
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
        print("      \(url.relativePath)")
    }

    static func pixels(_ image: CGImage) -> Data { (image.dataProvider?.data as Data?) ?? Data() }

    static func isFlat(_ d: Data) -> Bool {
        d.withUnsafeBytes { raw in
            let p = raw.bindMemory(to: UInt32.self)
            return p.allSatisfy { $0 == p.first }
        }
    }

    /// Memory in use, in MB, as Activity Monitor counts it.
    static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        _ = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return Double(info.phys_footprint) / 1_048_576
    }
}

/// One scene played from the start, every frame in order, so a scene that keeps
/// state is drawn just as the screensaver would draw it. The frames in between
/// are drawn in few pixels, which is what makes it quick.
@MainActor
final class Film {
    private let size: CGSize
    private let scene = Scene(seed: Render.seed)
    private let dt = 1 / Double(Scene.framesPerSecond)
    private var frame = 0           // the next one to draw
    private var contexts: [CGFloat: CGContext] = [:]

    init(size: CGSize) { self.size = size }

    func run(to time: Double) {
        while Double(frame) * dt < time { draw(scale: 0.05); frame += 1 }
    }

    func still(scale: CGFloat) -> CGImage {
        draw(scale: scale)
        return context(scale).makeImage()!
    }

    func milliseconds(scale: CGFloat, frames: Int) -> Double {
        let start = CACurrentMediaTime()
        for _ in 0..<frames { draw(scale: scale); frame += 1 }
        return (CACurrentMediaTime() - start) * 1000 / Double(frames)
    }

    private func draw(scale: CGFloat) {
        autoreleasepool { scene.render(in: context(scale), size: size, time: Double(frame) * dt) }
    }

    private func context(_ scale: CGFloat) -> CGContext {
        if let c = contexts[scale] { return c }
        let c = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                          bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.scaleBy(x: scale, y: scale)
        contexts[scale] = c
        return c
    }
}
