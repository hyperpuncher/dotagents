# testing and verification

choose the cheapest real test that proves the claim:

| claim                        | verification                                                         |
| ---------------------------- | -------------------------------------------------------------------- |
| arena/response move safety   | move owner, then append until reallocation                           |
| clean worker shutdown        | blocked I/O or full queue + cancel + bounded exit                    |
| text fit, shaping, caret     | real backend + real font, edge widths, Unicode, bidi, scales         |
| glyph/rounded-corner visuals | real accelerated renderer, lossless PNG readback at 1x/fractional/2x |
| Clay layout bounds           | large dataset + large viewport, clip/element counts, hit tests       |
| HTTP range retries           | local HTTP server with partial bodies, redirects, cancel             |
| target ABI / syscalls        | real target binary run (cross `odin check` does not test syscalls)   |

## Odin test discipline

- use `@(test)` with `core:testing` and `-define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true`. investigate every leak/bad-free warning.
- serialize packages that touch process-global Clay or SDL state with `-define:ODIN_TEST_THREADS=1`.
- parallelize independent test suites (either `[parallel]` in `justfile` like `leantube`, or background per-package `odin test` subshells writing to `build/test-<pkg>.log` like `spoti`). gate OS-only test packages (where all tests use `#+build <os>`) to that OS, since `odin test` fails when a package has zero `@(test)` procs on the current target.
- place test binaries under `build/` so relative `../assets` paths resolve.
- keep benchmarks out of the default `just test` path (gate behind `-define:..._BENCH=true` + `-define:ODIN_TEST_NAMES=...`).
- inject network/external calls as defaulted procedure parameters (`fetch: type_of(api.fetch) = api.fetch`) so tests cover retry and failure policy without a live server.
- run ASan (`-sanitize:address`) on both Odin and any native C bridge when touching memory or C ABI boundaries.

## visual and device checks

- capture unscaled lossless PNGs from the real render target. test over white and gray backgrounds to expose alpha fringes, seams, and fade banding.
- record physical buffer size separately from logical layout and panel resolution.
- follow local-first order: `just fmt` -> `just check` -> `just test` -> headless UI/smoke -> target build -> short device check.
- expose launch parameters for direct media open/seek/state reporting so device tests do not drive remote menus manually.
- prefer testing real state transitions, cancellation, and regression edge cases over weak UI element-existence checks.
- verify processes and native media pipelines are gone on close.
