---
name: native
description: Build, optimize, test, package, and debug native Odin applications with Clay and SDL3 across Linux, macOS, Windows, WASM, Odroid/ARM64, webOS, and Android. Covers UI layout, rendering, text, editing, worker ownership, justfiles, Linux desktop integration, TV/media playback, and native CI/releases.
---

# native Odin + Clay + SDL3

use this guide for native Odin apps without forcing one app's product choices onto another.

## start here

1. read project instructions, `justfile`, and the current diff. preserve unrelated work.
2. check target ABI, native library versions, and SDL renderer. bindings and loaded libraries can differ.
3. read relevant local docs (`~/docs/`) and installed source in full.
4. reproduce with the real font, scale, input, and renderer. separate measured facts from hypotheses.
5. remove repeated or wrong work before adding machinery. verify with the cheapest real test and state what was not tested.

## references

resolve paths relative to this skill directory. read only the relevant references, in full.

| topic                                                                   | reference                                          |
| ----------------------------------------------------------------------- | -------------------------------------------------- |
| project layout, `justfile` contract, text-backend choice, repo map      | [alignment](references/alignment.md)               |
| Odin ownership, arenas, worker queues, C ABI, background pools          | [odin and workers](references/odin-and-workers.md) |
| Clay lifecycle, clip limits, virtualization, scrolling, hit testing     | [layout and input](references/layout-and-input.md) |
| rounded shapes, masks, fades, SVG icons, artwork decode/upload          | [rendering](references/rendering.md)               |
| `SDL_ttf`, native text (Pango/CoreText/DWrite), `stb_truetype`, fitting | [text](references/text.md)                         |
| `core:text/edit`, graphemes, selection, undo, IME, caret geometry       | [editing](references/editing.md)                   |
| profiling, event-driven idle loop, deadlines, cache budgets             | [performance](references/performance.md)           |
| parallel test runner, visual checks, local-first verification           | [testing](references/testing.md)                   |
| clipboard, Wayland DnD, FileManager1, UDisks2, trash, libarchive        | [linux desktop](references/linux-desktop.md)       |
| webOS, Odroid/ARM64, libmpv, Starfish, FFmpeg, subtitles, CEC           | [tv and media](references/tv-and-media.md)         |
| GitHub Actions matrices, native packaging, AUR/bundles, releases        | [ci and packaging](references/ci-and-packaging.md) |

## first checks for recurring failures

| symptom                                   | check first                                                             |
| ----------------------------------------- | ----------------------------------------------------------------------- |
| glyph edges distort at some positions     | final physical-pixel text position; round after scaling                 |
| stacked text lines jitter 1px on scroll   | round `childOffset` to whole pixels; keep fractional `scrollPosition`   |
| row highlight vanishes on right click     | floating menu captures pointer; track target `ElementId` + URI          |
| text looks soft on a large display        | actual render-buffer size and font raster size, not panel resolution    |
| bold title looks indented                 | glyph left bearing vs advance width                                     |
| caret stops on trailing spaces            | shared shaped layout and `TTF_SetTextWrapWhitespaceVisible`             |
| scrolling re-rasterizes unchanged labels  | content-keyed LRU cache instead of call-order slots                     |
| animated bars wobble at the bottom        | round both edges, then subtract to get size                             |
| Clay array overflow while scrolling       | per-caption clips (100-container table), offscreen rows, stable IDs     |
| selection jumps when idle                 | scroll update without a matching layout                                 |
| offscreen rows catch clicks               | clip-aware hit testing and SDL coordinate conversion                    |
| idle CPU or frozen hold-drag              | deadline processing before `SDL_WaitEventTimeout`                       |
| UI work continues while hidden            | `SDL_GetWindowFlags`; skip redraws, keep media tick separate            |
| image arrivals stall frames               | decode on worker; bound texture uploads per frame                       |
| image/label mismatch after sorting        | stable source index, not display order                                  |
| crash on next page append                 | heap-allocate `.Single_Thread` arena so moves never shift pointers      |
| sigsegv freeing arena on worker thread    | allocate and free cross-thread arenas with `runtime.default_context()`  |
| close hangs after playback failure        | cancellation reaches I/O, decoder callbacks, and queue waits            |
| 4K capture still looks like 1080p         | downstream compositor and graphics plane, not only SDL buffer           |
| Android ARM32 crash in Clay measure_text  | softfp AAPCS vs Odin `is_hfa`; use softfp-patched Odin for armeabi-v7a  |
| Android TV UI 2x large or stale frame     | `height / 1080` scale (not xhdpi 2.0); set `SurfaceView` `GONE` on stop |
| long Clay text pushes badges off-row      | `SizingGrow()` + `wrapMode = .None` won't shrink; use `SizingFixed(w)`  |
| config/cache dumped into `~/.local/share` | use `core:os` `user_config_dir`/`user_state_dir`/`user_cache_dir`       |
| button fires on press or squishes wrong target | track `press_point: Maybe(sdl.FPoint)`; fire on mouse-up over same box |
| macOS Dock shows flat PNG over bundle icon | skip `SDL_SetWindowIcon` in `.app` (Cocoa overrides Dock icon)        |
| macOS LaunchServices `-10825` on launch   | match `-minimum-os-version` + `-mmacosx-version-min` to `Info.plist` |

## rules across all topics

- keep SDL window, renderer, and texture calls on the renderer thread. workers own network, I/O, and decoding.
- Clay borrows text and payloads. keep backing data alive through command consumption.
- never log credentials, signed URLs, or full private requests.
- ask before changing system firmware, services, or remote bindings.
