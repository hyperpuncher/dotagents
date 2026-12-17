# project alignment and justfile contract

keep apps independent. align build interfaces, Clay vendoring, and test habits without forcing a shared framework.

## standard `justfile` contract

separate daily tasks from setup, device deploys, and publishing:

- `default`: print `@just --list`. never launch a GUI, device action, or network command by default.
- `fmt`: run `odinfmt` (and `shfmt` if the repo has shell scripts).
- `check`: run `odin check` with `-vet` across every entry point and target (`-target:linux_arm32`, `-target:wasi_wasm32`, `-define:...` build variants), plus `shellcheck` / `desktop-file-validate` where applicable.
- `test`: run local headless tests with no device or network access. place test binaries under `build/` and follow [testing](testing.md) flags.
- `build profile="dev"` (single-target repos) or `build platform="linux" profile="dev"` (multi-target repos): compile `dev` or `release` with `[arg('profile', pattern='dev|release')]`. no network or device access.
- `dev`: run the local `dev` binary (or preview mode).
- `bundle`: build `release` and create the distributable archive in `build/release/`.
- `check-packaging`: validate shell scripts, `PKGBUILD`s, and `.desktop` files locally.
- `install platform profile="dev" device=""`: install an existing artifact to a device without rebuilding or launching it.
- `clay`: explicit task to rebuild the vendored Clay static archive when `clay.h` changes. ordinary `build`, `check`, and `test` must reuse the committed archive instead of invoking C compilation.
- `setup`: explicit pinned toolchain/dependency provisioning.

### recommended build flags

- **dev:** `-debug` (emits DWARF/PDB debug info, sets `ODIN_DEBUG = true`, and defaults to `-o:none`; plain `odin build` uses `-o:minimal` with no debug info), plus optional app debug defines (for example `-define:APP_DEBUG=true`).
- **release:** `-o:speed -source-code-locations:filename -no-rpath -extra-linker-flags:"-s"`. keep runtime bounds/safety checks enabled; do not add `-no-bounds-check` without measured need.
- **vet:** `-vet` minimum; prefer `-vet -vet-cast -vet-style -vet-semicolon -vet-tabs` (or `-vet -strict-style`) scoped to project packages with `-vet-packages:<list>`.

### shell hygiene and builtins in `just`

- set `set shell := ["bash", "-euo", "pipefail", "-c"]` and `set script-interpreter := ["bash", "-euo", "pipefail"]` (when using `[script]`). add `set windows-shell := ["bash", "-euc"]` + `export MSYS_NO_PATHCONV := "1"` for Windows Git Bash repos. match CI runner `just` versions: `ubuntu-26.04` ships `1.45.0` (no 1.47+ `set lazy`), and `ubuntu-24.04`/`ubuntu-slim` ship `1.21.0` (use `if ... else { error(...) }` and `#!/usr/bin/env bash` instead of `[arg]`/`[script]`).
- use `just` builtins over shell commands: `os()`, `arch()`, `error(...)`, `env(key, default)` (not deprecated `env_var*`), and `cache_directory()`.
- validate recipe arguments with `[arg('profile', pattern='dev|release')]` instead of bash `case ... *) exit 2` blocks.
- use `[script]` recipes instead of repeated `#!/usr/bin/env bash` + `set -euo pipefail` headers when shell variables or loops must persist across lines.
- use `[group('...')]` on large justfiles to organize `just --list`, and `[parallel]` on independent test suites.
- express prerequisites as recipe dependencies, not nested `just` calls.
- quote variables with `{{quote(var)}}`.
- use Odin OS/arch file suffixes (`_linux.odin`, `_darwin.odin`, `_windows.odin`, `_linux_arm32.odin`) instead of extra `#config` mode flags.

## Clay vendoring

- pin one `vendor/clay/clay.h` and match `vendor/clay/clay.odin` to it.
- standardize prebuilt archive paths across repos: `vendor/clay/linux/clay.a` (matches upstream Clay), `vendor/clay/linux-arm64/clay.a`, `vendor/clay/macos/clay.a`, `vendor/clay/macos-arm64/clay.a`, `vendor/clay/windows/clay.lib`, `vendor/clay/wasm/clay.o`.
- on x86_64 Linux, compile `clay.a` with `-march=x86-64 -mtune=generic -fPIC -O3` so release binaries stay portable.

## choosing a text backend

pick the simplest text backend that meets the app's real requirements:

| backend                                     | best for                                                                     | trade-offs                                                                          | example                      |
| ------------------------------------------- | ---------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- | ---------------------------- |
| `vendor:stb/truetype`                       | minimal single-font UI, small launchers, zero extra libs                     | no complex shaping, fallback chains, or color emoji                                 | `slate`                      |
| `vendor:sdl3/ttf`                           | cross-target apps (Linux, WASM, webOS, Android) needing shaping and fallback | manual fallback management, atlas placement sensitivity                             | `stuff`, `leantube`, `xenon` |
| native (Pango/Cairo, CoreText, DirectWrite) | desktop apps needing native font fallback, color emoji, and rich editing     | 3 platform C bridges, higher startup/RSS; impractical where Pango is absent (webOS) | `spoti`                      |

## target notes

- **WASM (`stuff`):** compile `clay.h` with `clang -c -DCLAY_IMPLEMENTATION --target=wasm32 -nostdlib -std=c99 -O3 -mbulk-memory -o vendor/clay/wasm/clay.o`, build Odin with `-target:wasi_wasm32 -define:SDL3_WASM_LIB=sdl3 -define:SDL3_TTF_WASM_LIB=sdl3`, and keep platform code split from shared UI code.
- **Linux ARM64 cross-builds (`slate`, `xenon`, `leantube`):** use a shared sysroot (`~/.cache/arm64-sysroot`), build Odin with `-target:linux_arm64 -use-single-module -build-mode:obj`, and link with `clang --target=aarch64-unknown-linux-gnu -fuse-ld=lld --sysroot=...`.
- **Android (`leantube`, `xenon`):** build with `-subtarget:android` (API 29+) for `arm64-v8a` and `armeabi-v7a` (softfp-patched Odin for `armeabi-v7a`), export `SDL_main` behind an `SDLActivity` subclass, and isolate Android-only code in `#+build linux:android` files. see [tv and media](tv-and-media.md).

## reference implementations in local repos

- **desktop + native text + parallel tests + Windows/macOS:** `spoti` (`ui/`, `justfile`)
- **desktop + WASM + Wayland DnD + Linux services + archives:** `stuff`
- **webOS + Odroid + HTTP/3 playback + `[parallel]` justfile:** `leantube`
- **webOS + Odroid + NFS + GLES OSD + ASS subtitles:** `xenon`
- **minimal ARM64 launcher + `stb_truetype` + CEC + sysroot cross-build:** `slate`
