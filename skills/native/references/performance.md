# performance, frame pacing, and budgets

remove unnecessary work first, then measure.

## profiling and measurement

- build with `-o:speed -debug` when profiling release code so Odin symbols and source lines resolve (`-debug` alone switches to `-o:none`). on Linux with `perf_event_paranoid=2`, use `perf record --user-callchains -e cpu-clock:u -g`.
- time each stage separately: events, worker apply, layout/text, image decode, texture upload, draw, present/vsync, and media/network.
- redraws per second is not a speed metric (25 input events/sec naturally triggers 25 redraws/sec), and present time often includes vsync wait.
- keep window size, scale, build flags (`-o:speed`), cache warmth, and visible content identical across before/after comparisons.

## event-driven idle loop

idle UI should block in `SDL_WaitEventTimeout` until input, a worker wake event, or the next real deadline. never poll continuously at a fixed rate when idle.

before computing the wait timeout, process:

- pending worker results;
- smooth scroll, inertia, hold-drag, and animations;
- toast expiry, debounce timers, and caret blink;
- visible playback progress or subtitle transitions.

deadline rules:

- push an SDL user event from workers after enqueuing results.
- compute wait time from the nearest future deadline (`-1` if none).
- separate **visual deadlines** (force a redraw when due) from **poll deadlines** (check a worker without forcing a redraw).
- never treat an already-passed wall-clock deadline as due on every frame (causes a 100% CPU spin).
- stepped animations (like an 8-phase spinner) only need one frame per step, not display refresh rate.
- when `SDL_GetWindowFlags` reports `HIDDEN`, `MINIMIZED`, or `OCCLUDED`, skip steady redraws until `WINDOW_EXPOSED`. keep media/audio feeding on its own timestamp separate from last-layout time so the loop does not spin.
- avoid `time.sleep` polling loops in background workers (WebSocket, D-Bus/MPRIS, keep-alive). wait on `poll(2)` with the socket/bus fd (`CURLINFO_ACTIVESOCKET`, `sd_bus_get_fd`) plus a wake pipe or `eventfd` (set timeout to the next protocol deadline), or `sync.cond_wait` when disconnected.

## remove repeated work before caching

- virtualize long lists/tables, share one rounded geometry model ([layout and input](layout-and-input.md)), and restrict hit testing and artwork retention to visible rows + overscan.
- cache fitted labels by content revision + width + scale.
- in Clay text rendering, skip per-frame `fit_text` / `TTF_GetStringSize` calls when the text is not continued across lines and `command.boundingBox.width <= available` (Clay already measured it).
- when capping per-frame worker texture uploads, count only actual uploads (not stale/dropped or non-image replies) and re-push the worker wake event if the queue still has items so remaining uploads do not stall behind `SDL_WaitEventTimeout`.
- never serialize and write large app state/queues synchronously on the UI thread; snapshot into a `.Single_Thread` arena and flush on a coalescing background writer thread.
- use portable `core:simd` (`#simd[8]f32` with `simd.floor(v * scale + 0.5)`) for audio PCM float-to-i16 loops, and compact streaming decoder input buffers lazily instead of shifting on every chunk.
- for libmpv playback loops, prefer `mpv_observe_property` + `MPV_EVENT_PROPERTY_CHANGE` over polling `mpv_get_property` on every wait tick.
- invalidate by explicit revision or dirty flag, not by item count (a reloaded list with the same length can have different order or items).
- log structured, sanitized network requests and group by endpoint shape to catch retry loops or unnecessary polling. rotate/bound log files.

## cache and startup budgets

- **texture caches:** estimate bytes from `w * h * bpp`, protect visible/active artwork, collect and sort eviction candidates once when trimming, and free textures only after `SDL_RenderPresent`.
- **disk caches:** keep freshness TTL separate from size/age eviction, validate payloads before reuse, replace important state atomically, never let pacing delay cache hits, and track total bytes in memory behind a mutex after the initial scan so downloads do not glob and stat the whole cache directory on every write.
- **startup snapshots (`xenon`):** show a persisted catalog/prepared-pixel snapshot immediately, validate in the background, and keep the last good snapshot if refresh fails. key derived pixels by source version, dimensions, and format version.
