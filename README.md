# Screensaver template

A macOS screensaver in Swift that already works. Change one file to make it yours.

![Purple hills under a starry sky](Resources/thumbnail@2x.png)

## Get started

You need macOS 14 or later and Apple's command line tools
(`xcode-select --install`). Xcode itself is not needed.

1. Click **Use this template** on GitHub, or copy this folder.
2. Set `NAME` and `ID` at the top of the `Makefile`. The ID must be one no other
   screensaver uses, such as `com.yourname.aurora`.
3. Run `make preview` to watch it in a window.
4. Change `Saver/Scene.swift`, and preview again.
5. Run `make install`, then pick it in System Settings → Screen Saver.

`make` lists the other commands.

## With an AI assistant

Open the folder in Claude Code, Codex, Cursor or similar and say what you want
to see:

> Make this a screensaver of paper boats drifting down a river at night.

[AGENTS.md](AGENTS.md) tells it how the template works and how to look at its
own drawing. Run `make preview` yourself as well: it sees stills, and you can
see the movement.

## Good to know

- **The thumbnail:** `make thumbnail` draws it from your scene. macOS 26 and
  later show a generic picture for screensavers that don't come from Apple.
- **Giving it to someone else:** send them the source and let them run
  `make install`. macOS blocks a built copy from another Mac unless it is signed
  and notarized; see [docs/going-further.md](docs/going-further.md), which also
  covers settings, live data from APIs and sensors, and Metal.

MIT licence. Use it for whatever you like.
