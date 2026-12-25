# performance, frame pacing, and budgets

## profiling

- profile release code with `-o:speed -debug` so Odin symbols and source lines resolve (`-debug` alone drops to `-o:none`). on Linux with `perf_event_paranoid=2`, use `perf record --user-callchains -e cpu-clock:u -g`.

## event-driven idle loop

idle UI should block in `SDL_WaitEventTimeout` until input, a worker wake event, or the next real deadline.

- process pending worker results, smooth scroll/inertia/hold-drag, animations, toast/debounce/caret timers, and visible playback/subtitle transitions **before** computing the wait timeout (`-1` if none).
- separate **visual deadlines** (force redraw) from **poll deadlines** (check worker without redraw), and never treat an already-passed wall-clock deadline as due every frame (100% CPU spin).
- when `SDL_GetWindowFlags` reports `HIDDEN`, `MINIMIZED`, or `OCCLUDED`, skip steady redraws until `WINDOW_EXPOSED`; keep media/audio feeding on its own timestamp separate from last-layout time.
- avoid `time.sleep` loops in background workers (WebSocket, D-Bus/MPRIS, keep-alive): wait on `poll(2)` with the socket/bus fd (`CURLINFO_ACTIVESOCKET`, `sd_bus_get_fd`) plus a wake pipe/`eventfd`, or `sync.cond_wait` when disconnected.

## high-impact wins

- in Clay text rendering, skip per-frame `fit_text` / `TTF_GetStringSize` when text is not continued across lines and `command.boundingBox.width <= available` (Clay already measured it).
- when capping per-frame worker texture uploads, count only actual uploads (not stale/dropped replies) and re-push the wake event if items remain so uploads do not stall behind `SDL_WaitEventTimeout`.
- never serialize and write large app state/queues synchronously on the UI thread; snapshot into a `.Single_Thread` arena and flush on a coalescing background writer thread.
- use portable `core:simd` (`#simd[8]f32` with `simd.floor(v * scale + 0.5)`) for audio PCM float-to-i16 loops, and compact streaming decoder input buffers lazily instead of shifting on every chunk.
- for libmpv loops, prefer `mpv_observe_property` + `MPV_EVENT_PROPERTY_CHANGE` over polling `mpv_get_property`.
- invalidate caches by explicit revision/dirty flag (not item count), free evicted GPU textures only after `SDL_RenderPresent`, and track disk cache total bytes in memory behind a mutex after the initial scan so writes do not glob/stat the cache directory.
