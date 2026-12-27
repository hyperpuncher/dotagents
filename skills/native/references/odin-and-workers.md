# Odin memory, workers, and C boundaries

## arenas and ownership gotchas

- `virtual.arena_allocator(&owner.arena)` stores a pointer to `owner.arena`. heap-allocate a `.Single_Thread` `^virtual.Arena` (`arena.flags = {.Single_Thread}`) so moving the owning struct never invalidates dynamic-array allocators and avoids per-alloc atomics.
- when an arena owner is allocated on one thread and freed on another (e.g. a background state writer), allocate and free it with `runtime.default_context()` so `core:testing` tracking allocators never report cross-thread bad frees.
- for large temporary JSON payloads, pass a scratch `mem.Dynamic_Arena` to `json.parse(..., allocator = mem.dynamic_arena_allocator(&arena))` and destroy the arena instead of recursive `json.destroy_value`. `Dynamic_Arena` also avoids large virtual reservations on 32-bit targets.
- `slice.into_dynamic(s)` sets `len = 0` and `allocator = nil_allocator()` (fixed-buffer append, not ownership transfer). to wrap an allocator-owned `[]u8` as `[dynamic]u8` zero-copy, transmute `runtime.Raw_Dynamic_Array{data = raw_data(s), len = len(s), cap = len(s), allocator = context.allocator}`.
- reset `context.temp_allocator` only after all borrowers (including Clay render commands) finish. use `core:os` `user_config_dir`/`user_state_dir`/`user_cache_dir` rather than dumping into `~/.local/share`.

## worker queues and background task pools

- use monotonic request generations to drop stale results; reject overload instead of reordering a FIFO queue (reordering can place a dependent request ahead of an account/state change).
- `thread.destroy` already joins the thread (calling `thread.join` right before it is redundant), but it does not cancel blocked I/O. propagate cancellation into HTTP/decoder callbacks and wake full-queue waits on seek/stop.
- for `core:thread.Pool`: `pool_join` does not free application payloads. allow canceled tasks to run cleanup and track completion counts before freeing job arenas. keep each job owner at a stable address until all child tasks finish, pop and free `pool_pop_done` regularly, prioritize visible roots over subdividing one large tree, and use job-owned virtual arenas when large temporary maps would otherwise leave system heap RSS resident after free.
- for fast Linux directory scans, use `linux.getdents` + `fstatat` instead of allocating full absolute `File_Info` structs.

## C, curl, and stdlib gotchas

- `curl_global_init` / `curl_global_cleanup` are not thread-safe; guard with `sync.once_do` or a mutex-protected refcount. reuse one thread-confined easy handle per worker (including seek streams) to skip TCP+TLS handshakes, and set `CURLOPT_ACCEPT_ENCODING` to `""` on non-ranged requests for automatic `zstd`/`br`/`gzip`.
- outbound HTTP/HTTPS uses `vendor:curl` (`core:http` is server-only).
- **avoid `vendor:stb/image` when `vendor:sdl3` suffices:** prefer `sdl.ScaleSurface` / `vendor:sdl3/image` or `core:image/{png,jpeg}` so Linux CI does not need `build_stb.sh`.
- **avoid `core:encoding/entity` for small XML-only decoders:** `unescape_html` and `decode_xml` pull in Odin's 2,125-entry HTML5 named entity table (~140 KiB `.rodata` and ~2.5s release compile time). keep a tiny XML-only decoder when only the 5 XML entities + numeric references are needed.
- **tmpfs file loggers:** skip userspace RAM buffers and flush timers when log files already live in tmpfs (`/run/user/<uid>` or `/tmp`); direct mutex-guarded `os.write` with size rotation is simpler and preserves the last seconds on crash.
