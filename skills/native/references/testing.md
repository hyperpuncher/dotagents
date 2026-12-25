# testing and verification

- run `odin test` with `-define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true`, binaries under `build/` (so relative `../assets` paths resolve), and `-define:ODIN_TEST_THREADS=1` for packages touching process-global Clay or SDL state.
- parallelize independent test suites (`[parallel]` in `justfile` like `leantube`, or background per-package `odin test` subshells like `spoti`). gate OS-only test packages to that OS (`odin test` fails if a package has zero `@(test)` procs on the current target).
- keep benchmarks out of default `just test` (gate behind `-define:..._BENCH=true` + `-define:ODIN_TEST_NAMES=...`).
- inject external/network calls as defaulted procedure parameters (`fetch: type_of(api.fetch) = api.fetch`) for offline retry/failure tests.
- run ASan (`-sanitize:address`, LLVM 21 use-after-scope checks on `dev-2026-12a+`) on both Odin and native C bridges when touching memory or C ABI boundaries; `odin test` runs `@(fini)` and exits through libc `exit` when linked with CRT.
- for visual checks, capture unscaled lossless PNGs from the real accelerated render target over white and gray backgrounds to expose alpha fringes, seams, and fade banding; record physical buffer size separately from logical layout and panel resolution.
- expose launch parameters for direct media open/seek/state reporting on TV/device builds so device tests do not drive remote menus manually.
