---
name: native
description: Build, optimize, test, package, and debug native Odin applications with Clay and SDL3 across Linux, macOS, Windows, WASM, Odroid/ARM64, webOS, and Android. Covers UI layout, rendering, text, editing, worker ownership, justfiles, Linux desktop integration, TV/media playback, and native CI/releases.
---

# native Odin + Clay + SDL3

## references

resolve paths relative to this skill directory. read only the relevant references in full.

| topic                                                                  | reference                                          |
| ---------------------------------------------------------------------- | -------------------------------------------------- |
| project layout, `justfile` contract, text-backend choice, repo map     | [alignment](references/alignment.md)               |
| Odin arenas, worker pools, C/curl boundaries, `dev-2026-12a+` stdlib   | [odin and workers](references/odin-and-workers.md) |
| Clay lifecycle, 100-clip limit, virtualization, scrolling, hit testing | [layout and input](references/layout-and-input.md) |
| rounded shapes, masks, fades, SVG icons, artwork decode/upload         | [rendering](references/rendering.md)               |
| `SDL_ttf`, native text (Pango/CoreText/DWrite), `stb_truetype`         | [text](references/text.md)                         |
| `core:text/edit` footguns, graphemes, selection, IME, caret geometry   | [editing](references/editing.md)                   |
| profiling, event-driven idle loop, deadlines, cache budgets            | [performance](references/performance.md)           |
| parallel test runner, visual checks, local-first verification          | [testing](references/testing.md)                   |
| clipboard, Wayland DnD, FileManager1, UDisks2, trash, libarchive       | [linux desktop](references/linux-desktop.md)       |
| webOS, Odroid/ARM64, libmpv, Starfish, FFmpeg, subtitles, CEC, Android | [tv and media](references/tv-and-media.md)         |
| GitHub Actions matrices, native packaging, AUR/bundles, releases       | [ci and packaging](references/ci-and-packaging.md) |

## invariants

- keep SDL window, renderer, and texture calls on the renderer thread; workers own network, I/O, and decoding.
- Clay borrows text, `imageData`, and `userData`; keep backing data alive through render-command consumption.
- check target ABI, loaded native library versions, and actual SDL renderer; bindings and runtime libraries can differ.
