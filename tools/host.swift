// Loads the built .saver as macOS does, from a process that is not its own, and
// checks that it draws and stops when told to. Shows a window for a couple of
// seconds and saves what the screensaver drew, for someone to look at.
//   swift tools/host.swift <path to .saver> <out.png>
import AppKit
import ScreenSaver

func fail(_ why: String) -> Never {
    FileHandle.standardError.write(Data("FAIL  \(why)\n".utf8))
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 3 else { fail("usage: host.swift <path to .saver> <out.png>") }
guard let bundle = Bundle(path: args[1]), bundle.load() else { fail("could not load \(args[1])") }
guard let cls = bundle.principalClass as? ScreenSaverView.Type else { fail("NSPrincipalClass is not a ScreenSaverView") }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let frame = NSRect(x: 0, y: 0, width: 960, height: 540)
let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
guard let view = cls.init(frame: frame, isPreview: false) else { fail("the view could not be made") }
window.contentView!.addSubview(view)
window.center()
window.orderFrontRegardless()
view.startAnimation()

DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
    let frames = view.value(forKey: "framesDrawn") as? Int ?? 0
    if frames < 10 { fail("only \(frames) frames in 2 seconds") }
    if let ctx = CGContext(data: nil, width: 960, height: 540, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
        view.layer?.render(in: ctx)
        if let image = ctx.makeImage() {
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: args[2]))
        }
    }
    view.perform(Selector(("handleWillStop")))
    if view.value(forKey: "isDrawing") as? Bool != false { fail("still drawing after the screensaver was told to stop") }
    print("ok    loaded from another process, drew, and stopped when told to")
    print("      \(args[2])")
    exit(0)
}
app.run()
