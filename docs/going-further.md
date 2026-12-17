# Going further

## It works in the preview but not when installed

- Look for errors from the host while the screensaver runs:
  `/usr/bin/log show --last 10m --predicate 'process == "legacyScreenSaver"'`.
  Log your own lines with `Logger` from `import os`, and filter on its subsystem.
- After `make install`, close and reopen System Settings if it shows the old one.
- A file that is missing only when installed was probably looked up in
  `Bundle.main`. Use `Resources.url`.
- macOS runs screensavers in a sandbox, so files in the home folder are out of
  reach. Put what you need in `Resources/`.

## Settings

In `SaverView`, override `hasConfigureSheet` to return true and `configureSheet`
to return an `NSWindow`. macOS shows it under **Options…**; close it with
`window.sheetParent?.endSheet(window)`.

Store values in `ScreenSaverDefaults(forModuleWithName:)` with the `ID` from the
`Makefile`, and call `synchronize()` after writing. `UserDefaults.standard`
belongs to Apple's host. Pass the values to `Scene.init` so the scene itself
never reads settings, and give them defaults so the tools still compile.

## Network

Requests with `URLSession` work from inside the host. Start them from
`SaverView`, never from `draw`, and hand the result to the scene. Draw something
good before the answer comes and when it never does. Keep the last answer in the
caches folder, and fetch no more often than the data changes.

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
