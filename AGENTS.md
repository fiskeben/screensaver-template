# Making a screensaver from this template

A macOS screensaver. `Saver/Scene.swift` is the picture, and normally the only
code to change. The hills and stars in it are an example: replace them.

## Steps

1. **Name it.** Set `NAME` and `ID` at the top of the `Makefile`; ask the person
   for the ID's prefix if you can't tell it. Rewrite `README.md` to be about this
   screensaver: what it shows, how to preview and install it, and how to share
   it. Done when `com.example` and "template" are gone from both.
2. **Draw it** in `Saver/Scene.swift`, keeping to the contract below.
3. **Look at it.** Run `make frames` and open every PNG in `build/frames`: the
   picture at several moments, then ultrawide, portrait and the small preview in
   System Settings. `make frames T="2 60 300"` picks the seconds; choose times
   that show each thing the scene does, and times a fraction apart
   (`T="10 10.1 10.2"`) to follow a movement. `SEED=2` shows another arrangement;
   look at two or three. Done when no line says `FAIL`, and you have looked at
   every image after your last change and each is what the person asked for.
4. **Redraw the thumbnail** with `make thumbnail T=<a good moment>`, and look at it.
5. **Check it.** Run `make check` and look at `build/frames/installed.png`, which is
   the built screensaver drawing with a random seed. If the scene stores anything
   that changes, run `make soak` too, in the background: it can take minutes.
   Done when no line says `FAIL`.
6. **Hand over.** You have seen stills, so ask the person to judge the movement
   with `make preview`. It stays open until they close the window. `make install`
   changes their Mac: offer it, and run it when they say yes.

## The Scene contract

`Scene(seed:)` is called once per screen, then `draw(in:size:time:)` for every
frame, on the main thread.

**Coordinates.** Origin bottom left, y up, in points. `size` ranges from about
296×184 to ultrawide and portrait screens, and can change while running. Express
positions and lengths as fractions of `size`, and handle any shape.

**Every frame starts black.** Paint the whole picture each time. Core Graphics
calls on `ctx` and AppKit drawing (`NSString.draw`, `NSImage.draw`) both work.

**Time** is seconds since the start, advances by at most 0.1 per frame, and runs
for hours. Prefer computing the picture from `time` alone: it cannot drift or
leak. When you need state, such as particles or a simulation, store it in
`Scene`, step it by the change in `time`, and keep collections at a fixed size.

**Randomness** comes from `SeededRandom(seed:)`, created in `init`. Stills are
then repeatable, and two screens differ because their seeds do.

**Files** go in `Resources/`. Load them in `init` with `Resources.url("boat.png")`.
Fonts need `CTFontManagerRegisterFontsForURL(url, .process, nil)` first. Check
that you have the right to use and publish each file.

**Failure.** This runs inside Apple's process, where a crash is a black screen
with no message. Unwrap with `guard let`, and draw without whatever is missing.

**Movement.** Keep every bright or high-contrast thing moving, so nothing burns
into the screen. Avoid rapid flashing. When something wraps round from one edge to
the other, turn it round only once all of it is out of sight, glow and reflection
included; stills rarely catch it popping in.

## Speed

`make frames` times the scene at 4K at each `T`, reports the slowest, and allows
half the time available at `Scene.framesPerSecond`. Include the busiest moment.

Drawing costs in two ways. Timings are from an M2 Pro.

**Soft things cost by the pixel they cover.** A full-screen `drawLinearGradient`
takes 28 ms, and one image 600 points across 11 to 18 ms. Several medium ones add
up the same way.

- For large vertical gradients use `ctx.fillGradient(in:bottom:top:)`.
- For lights and halos use `Glow`, and keep them small and few. A 600 point one
  still takes about 6 ms. Put the strength in its colour: `setAlpha` and blend
  modes such as `.plusLighter` make images markedly slower.
- Draw other blurs, shadows and fixed detail once into an image in `init`.

**Shapes cost by their pieces:** every shape, line and curve in a path, whatever
its size on screen. If the time hardly changes when you halve the drawing size,
pieces are the cost.

- Each shape costs about 1.5 µs, so thousands of dots or particles take
  milliseconds. Fill straight-sided ones, such as octagons for dots, and use
  fewer, larger ones: line tone, a few dozen thin bars, draws haze in a fraction of
  the time of a dot tone.
- Fill a few dozen shapes per path, never thousands. One path of thousands of
  shapes slows Core Graphics to a crawl.
- Build complex outlines once in `init`, and only fill them in `draw`. Merge
  overlapping pieces into one outline with `normalized()`: normalize each piece,
  then the combined path. A stroked outline is expensive to draw, so make it once
  with `copy(strokingWithWidth:…)` and fill that.
- Keep detail in proportion to size. A tree of a hundred leaves costs as much far
  off as close up: simplify it, or leave its outline out once it is small.

When it says `FAIL`, find the cost first: leave out one `draw…` call at a time and
run `make frames` again. Lowering `Scene.framesPerSecond` raises the allowance;
24 is enough for slow movement. For thousands of moving things or per-pixel effects, use
Metal (`docs/going-further.md`).

## The rest of the code

`Saver/SaverView.swift` starts and stops the drawing. Its odd-looking parts work
around macOS bugs and are explained there. Leave it as it is unless the task is
about settings, live data, Metal or the lifecycle itself; run `make check` after
any change.

Read `docs/going-further.md` before adding a settings sheet, live data (an API, a
file, a sensor) or Metal, sharing a built copy, or investigating a screensaver
that works in `make preview` but not once installed.
