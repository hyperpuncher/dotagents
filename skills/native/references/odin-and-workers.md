# Odin ownership, workers, and foreign interfaces

## use standard Odin first

check installed `core:` and `vendor:` packages before writing helpers. prefer `core:encoding/endian` and native endian types (`u128be`), `core:math/bits.rotate_left32`, `core:slice` (`contains`, `linear_search`), `core:strings` (`partition`, `split_iterator`, `trim_prefix` for zero-alloc parsing), `sync.guard`, SDL3 combined modifier masks (`sdl.KMOD_CTRL`, `KMOD_SHIFT`, `KMOD_ALT`, `KMOD_GUI`), enum-indexed arrays, `defer`, `core:sync/chan`, and `core:container/queue`. avoid `#+feature using-stmt`; use explicit receiver prefixes.

- use `or_return` only when callee and caller failure contracts match.
- with `#shared_nil` error unions, verify the zero representation of every member so a zero enum value is never treated as success.
- keep long-lived state separate from frame scratch. do not introduce an arena or `App` wrapper just for uniformity.
- `core:os` `os.process_start` already searches `PATH` (no need to reimplement `PATH` scanning), but is not thread-safe (alters handle inheritance) and must be serialized with a mutex across threads.
- prefer `core:os` builtins (`user_config_dir`, `user_state_dir`, `user_cache_dir`, `get_pid`, `split_path`, `write_entire_file`, `make_directory_all`) over `core:sys/posix` or `SDL_GetPrefPath`. separate user config from ephemeral state and rebuildable caches, and isolate SDL-only Android paths in `#+build linux:android`.
- on Odin `dev-2026-12`, `os.make_directory_all` can still return `.Exist` for an existing directory; fall back to `os.is_dir(dir)` instead of ignoring `.Exist` blindly. for secret files, open temp files with `os.open(tmp, {.Write, .Create, .Excl}, {.Read_User, .Write_User})` + `os.chmod` + atomic `os.rename` (avoid `os.create_temp_file`, which uses `0666`) and zero secret buffers with `crypto.zero_explicit`.
- prefer `Maybe(T)` over paired `active: bool` + `value: T` fields to prevent state drift, use `unreachable()` after exhaustive returning `switch` blocks, and use parametric `$T: typeid` helpers for JSON load/save wrappers. Odin does not index `::` constant arrays with runtime variables.

## strings, slices, and maps

Odin strings and slices are views. assigning them or inserting them as map keys does not copy backing bytes.

- clone escaping views through the destination owner's allocator.
- never store `context.temp_allocator` strings as persistent map keys, state, or worker payloads. prefer numeric `clay.ElementId` keys over formatted strings.
- reset `context.temp_allocator` only after all borrowers (including Clay render commands) finish.
- document owned vs borrowed strings, C pointers, and SDL handles at every boundary.
- independently replaced long-lived strings need delete-on-replace; a never-reset arena leaks old values until exit.
- `slice.into_dynamic(s)` sets `len = 0` and `allocator = nil_allocator()` (for fixed-buffer appends, not ownership transfer). to wrap an allocator-owned `[]u8` as `[dynamic]u8` zero-copy, build `runtime.Raw_Dynamic_Array{data = raw_data(s), len = len(s), cap = len(s), allocator = context.allocator}` and transmute.

## response arenas and moves

`core:mem/virtual` arenas fit page/response objects whose fields share one lifetime.

**critical:** `virtual.arena_allocator(&owner.arena)` stores a pointer to `owner.arena`. prefer heap-allocating a `.Single_Thread` `^virtual.Arena` (`arena.flags = {.Single_Thread}`) so moving the owning struct never invalidates dynamic-array allocators and avoids per-alloc atomics.

- when an arena owner is allocated on one thread and destroyed on another (for example a background state writer), allocate and free it with `runtime.default_context()` so test tracking allocators never mismatch across threads.
- clear moved-from ownership so only the destination destroys the arena.
- test a move followed by enough appends to trigger reallocation.
- for large temporary JSON payloads (such as API responses), pass a scratch `mem.Dynamic_Arena` to `json.parse(..., allocator = mem.dynamic_arena_allocator(&arena))` and free the whole AST with `mem.dynamic_arena_destroy(&arena)` instead of recursive `json.destroy_value`. `Dynamic_Arena` also avoids large virtual reservations on 32-bit targets.

## worker handoff contract

define one ownership rule per transition before writing queue code:

| event                 | owner / cleanup                                                 |
| --------------------- | --------------------------------------------------------------- |
| submit accepted       | queue/worker owns payload                                       |
| submit rejected       | documented single owner frees it (either caller or submit proc) |
| worker builds result  | result owns retained request and response data                  |
| result send rejected  | sender frees result                                             |
| stale result received | UI frees it without applying                                    |
| result adopted        | destination takes only explicitly transferred fields            |
| shutdown              | stop producers, drain queues, free remaining items              |

- use monotonic request generations or serials to drop stale responses.
- reject overload instead of reordering a FIFO queue (reordering can put a dependent request ahead of an account/state change).
- validate item counts before filling fixed arrays and free partial allocations on error.

## thread lifecycle and cancellation

in Odin, `thread.destroy` already joins the thread and frees it; calling `thread.join` right before `thread.destroy` is redundant. `destroy` does not cancel a blocked worker.

shutdown order (also use for partial startup failure):

1. set stop/cancellation flag.
2. interrupt or bound blocking I/O.
3. close/signal queues and condition variables.
4. wait for owned workers to exit.
5. drain and free remaining queue items and sync primitives.
6. release shared libraries or global network state last.

- never wait for a worker while holding a lock it needs to exit.
- wake full-queue waits on seek/stop and propagate cancellation into HTTP/decoder callbacks.
- use `core:thread` defaults unless a custom `init_context` is required. never share the UI frame temp allocator with workers.

## adaptive background task pools

when one large job (like a recursive folder scan) can starve small visible jobs:

- remove unnecessary per-entry work first (for example `linux.getdents` + `fstatat` instead of building full absolute `File_Info` structs).
- keep each job owner at a stable address until all child tasks finish.
- prioritize visible/requested roots over subdividing one large tree.
- bound both waiting and completed tasks; pop and free `pool_pop_done` regularly.
- `pool_join` does not free application payloads. allow canceled tasks to run cleanup and track completion counts before freeing job arenas.
- lower background CPU priority (`setpriority`) if needed, without touching the UI thread.
- use job-owned virtual-memory arenas when large temporary maps would otherwise leave system heap RSS resident after free.
- publish coalesced value snapshots from workers; never let the UI read live mutable worker counters.

## C and C++ boundaries

- C callbacks do not carry Odin's `context`. restore `context = runtime.default_context()` (or recover from `user_data`) before calling context-dependent Odin code.
- C callbacks may run on foreign threads: publish a bounded event and wake the UI; do not touch SDL renderer state there.
- use `core:c` types (`c.int` != Odin `int`) and `struct #raw_union` for C unions.
- declare dynamically loaded C function pointers as `proc "c"`, not only callbacks.
- use `fmt.caprintf` / `fmt.ctprintf` cleanly; only use `context.temp_allocator` on threads that call `free_all(context.temp_allocator)` each iteration.
- for C++ libraries (classes, `std::string`, RAII), write a thin C adapter and keep application logic in Odin.
- `curl_global_init` and `curl_global_cleanup` are not thread-safe. guard them with `sync.once_do` or a mutex-protected refcount, reuse one thread-confined easy handle per worker (including seek streams, not just background downloaders) so sequential probes skip TCP+TLS handshakes, and set `CURLOPT_ACCEPT_ENCODING` to `""` on non-ranged requests so libcurl negotiates `zstd`/`br`/`gzip` automatically.
