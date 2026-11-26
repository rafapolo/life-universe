# Life Universe

[![Life Universe](docs/og.png)](https://rafapolo.github.io/life-universe/)

Conway's Game of Life with infinite zoom. Every cell is an [OTCA metapixel](https://conwaylife.com/wiki/OTCA_metapixel), a 2048×2048 Game of Life pattern that itself behaves like a single Life cell. Zoom in or out and it never ends.

**Live demo:** https://rafapolo.github.io/life-universe/

Based on **[Life Universe](https://oimo.io/works/life/)** by [saharan](https://github.com/saharan) ([original source](https://github.com/saharan/works/tree/main/life), MIT license). This fork builds on its own, fixes a few issues, optimizes the render loop and removes the speed slider. The simulation runs at a fixed ×1 speed.

## Controls

- **Mouse wheel / pinch:** zoom
- **Drag:** pan

## Changes from the original

**Build**
- The original needs `../Pot`, `../Muun` and `../Std`, which are not in its repository (they are git-ignored). Here they are a git submodule ([saharan/haxelibs](https://github.com/saharan/haxelibs)), so the project builds without them.
- The compiled `main.js` is committed to `docs/` and served by GitHub Pages.

**Fixes**
- If a data PNG failed to load, the page stayed on "Loading..." forever because the error was swallowed. It now shows an error message, and the same happens when WebGL 2 is not available.
- HTTP failures (404 etc.) when fetching the PNGs are now detected.
- Removed a reference to a non-existent `#text` element and added `<!doctype html>`.

**Removed**
- The speed slider and its on-screen label.

**Optimizations**
- **Cached prerender of the top-level tiles.** The original redrew a texture of up to `16·512 × 16·512` px on the GPU every frame. The fork redraws it only when the visible tile indices or the grid size change.
- **Allocation-free animation data.** The original made 4 `restoreFrame` calls per frame (about 65k items in new arrays) and uploaded 256 KB. The fork writes straight into the `Uint32Array`, uploads only the quarter of the texture the shader reads, and skips the work when the animation frame hasn't changed.
- **No traces in the build** (`-D no-traces`). Several traces called `Level.toString()`, which walks the whole level chain, and that chain grows every time you zoom.
- **Graph texture** built directly in a `Uint32Array` instead of ~8 million `push` calls on a JS array.

Measured in Chromium on an Apple M4 at 1280×800 @2x, with a GPU sync after each frame. The figures are averages of 3 alternating runs; the starting world is random, so they vary:

| per frame | original | this fork |
|---|---|---|
| `update` (CPU) | ~0.37 ms | ~0.01 ms |
| `draw` (CPU+GPU) while zooming | ~9.5 ms | ~6.2 ms |
| `draw` (CPU+GPU) idle | ~8.4 ms | ~6.4 ms |
| tile prerender passes while zooming | every frame | ~22% of frames |

Most of the remaining `draw` time is the main full-screen fragment shader.

## How it works: B3/S23

Life's rule is **B3/S23**. A dead cell with exactly 3 live neighbours is born, and a live cell with 2 or 3 live neighbours survives. Every other cell dies or stays dead. A cell and its 8 neighbours give 2⁹ = 512 possible neighbourhoods. Each one has a fixed outcome: 140 of them produce a live cell and 372 a dead one. The metapixel encodes the same 512-entry rule in its 2048×2048 structure. The renderer looks it up with a 10-bit pattern: the 9 neighbourhood bits plus the cell's previous state, which drives the on/off transition animation.

## Build

Requires [Haxe](https://haxe.org) 4.3+.

```sh
git clone --recurse-submodules https://github.com/rafapolo/life-universe.git
cd life-universe
haxelib install format
haxelib git hgsl https://github.com/saharan/HGSL.git
haxe build.hxml            # writes docs/main.js
cd docs && python3 -m http.server 8765
```

Open http://localhost:8765. The page has to be served over HTTP; opening `index.html` as a file won't work because the data is loaded with `fetch`.

`build generator.hxml` and `build compress.hxml` are the original tools that generate the data PNGs (`graph.png`, `anim.png`, `loc.png`). You don't need to run them.

## License

MIT. Copyright (c) 2023 saharan, see [LICENSE](LICENSE).
