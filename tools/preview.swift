import AppKit

/// The real screensaver view in an ordinary window.   make preview
@main
@MainActor
final class PreviewApp: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    static func main() {
        let app = NSApplication.shared
        let delegate = PreviewApp()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        let menu = NSMenu(), item = NSMenuItem(), sub = NSMenu()
        sub.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = sub
        menu.addItem(item)
        app.mainMenu = menu
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        w.title = "Preview"
        w.isReleasedWhenClosed = false
        w.center()
        if let content = w.contentView, let saver = SaverView(frame: content.bounds, isPreview: false) {
            saver.autoresizingMask = [.width, .height]
            content.addSubview(saver)
            w.makeKeyAndOrderFront(nil)
            saver.startAnimation()
        }
        window = w
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
