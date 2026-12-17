# Going further

## It works in the preview but not when installed

- Look for errors from the host while the screensaver runs:
  `/usr/bin/log show --last 10m --predicate 'process == "legacyScreenSaver"'`.
  Log your own lines with `Logger` from `import os`, and filter on its subsystem.
- After `make install`, close and reopen System Settings if it shows the old one.
- A file that is missing only when installed was probably looked up in
  `Bundle.main`. Use `Resources.url`.
- macOS runs screensavers in a sandbox, where `~` and `NSHomeDirectory()` are the
  sandbox's own folder and not the person's home. Put the files you need in
  `Resources/`; for files that change, see "Live data" below.

## Settings

In `SaverView`, override `hasConfigureSheet` to return true and `configureSheet`
to return an `NSWindow`. macOS shows it under **Options…**; close it with
`window.sheetParent?.endSheet(window)`.

Store values in `ScreenSaverDefaults(forModuleWithName:)` with the `ID` from the
`Makefile`, and call `synchronize()` after writing. `UserDefaults.standard`
belongs to Apple's host. Pass the values to `Scene.init` so the scene itself
never reads settings, and give them defaults so the tools still compile.

## Live data: APIs, files and sensors

A screensaver has the permissions Apple gave its host process, and cannot add
its own. `codesign -d --entitlements - --xml` on
`/System/Library/Frameworks/ScreenSaver.framework/PlugIns/legacyScreenSaver.appex`
lists them. On macOS 27:

| Source | |
|---|---|
| Web APIs over HTTPS | Work, with `URLSession`. |
| Files | Permitted, read only. macOS may still guard folders such as Documents. |
| Devices on the local network | Permitted to connect, but untested: macOS may ask first or block it, and is likely to refuse plain `http://`. |
| Camera, microphone, Bluetooth, USB, serial ports, location | No permission. |

So let something else read a sensor, and pick up the result: from a web API it
publishes to, or from a file that a small background program on the Mac keeps up
to date. `/Users/Shared/<name>/` is a good place for that file, because its path
is the same inside the sandbox. Have the program write a new file and rename it
into place, so that the screensaver never reads half of one.

Whatever the source:

- Start the work from `SaverView`, in the background, and hand the result to the
  scene. `draw` only uses what is already there.
- Draw something good before the first value comes, and when none ever does.
- Keep the last value from the network in the caches folder, and fetch no more
  often than it changes. There is one view per screen, so share one fetch.
- Give the scene made-up values in `tools/render.swift`, so that stills are
  repeatable and stay off the network.
- Keep secret API keys out of a screensaver you share: anyone can read them in it.
- Test it with `make install`. The preview has none of the host's limits.

## Metal

Core Graphics draws on the CPU. For shaders, or thousands of moving things:

- Replace `SceneLayer` with a `CAMetalLayer` and draw into `nextDrawable()` from
  `tick`. Keep the start and stop code in `SaverView`.
- Keep the shaders as a text file in `Resources/` and compile them at start with
  `device.makeLibrary(source:options:)`. The command line tools have no offline
  Metal compiler, and the default library is looked up in Apple's host.
- Keep one frame in flight, and set `contentsScale` and `drawableSize` when the
  size changes.
- Change `tools/render.swift` to draw into a texture and read it back, so that
  `make frames` still shows what the screensaver shows.

## Sharing a built copy

Copies that arrive by download, mail or chat are blocked unless they are signed
with a Developer ID certificate and notarized, which takes a paid Apple
Developer account.

```sh
make build SIGN="Developer ID Application: Your Name (TEAMID)"
ditto -c -k --keepParent "build/<NAME>.saver" build/saver.zip
xcrun notarytool submit build/saver.zip --keychain-profile <profile> --wait
xcrun stapler staple "build/<NAME>.saver"
```

Notarization also needs the hardened runtime and a timestamp: add
`--options runtime --timestamp` to `codesign` in the `Makefile`. Zip it again
after stapling. `make build` builds for the kind of Mac it runs on; for both
Apple silicon and Intel, build each `-target` and join them with `lipo`.
