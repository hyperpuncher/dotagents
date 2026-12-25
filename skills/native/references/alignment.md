# project alignment and justfile contract

## standard `justfile` contract

- `default`: `@just --list`. never launch a GUI, device action, or network command.
- `fmt`: `odinfmt` (plus `shfmt` when shell scripts exist).
- `check`: `odin check` with `-vet` across every entry point and target (`-target:linux_arm32`, `-target:wasi_wasm32`, `-define:...`), plus `shellcheck` / `desktop-file-validate` where applicable.
- `test`: local headless tests, no device or network access, binaries under `build/`.
- `build profile="dev"` or `build platform="linux" profile="dev"`: `[arg('profile', pattern='dev|release')]`, no network or device access.
- `dev`: run the local `dev` binary.
- `bundle`: build `release` and create the archive in `build/release/`.
- `check-packaging`: validate shell scripts, `PKGBUILD`s, and `.desktop` files locally.
- `install platform profile="dev" device=""`: install an existing artifact to a device without rebuilding or launching.
- `clay`: explicit task to rebuild vendored `clay.a` when `clay.h` changes; ordinary `build`/`check`/`test` reuse the committed archive.
- `setup`: explicit pinned toolchain/dependency provisioning.

### build flags and `just` hygiene

- **dev:** `-debug` (sets `ODIN_DEBUG = true`, defaults to `-o:none`; plain `odin build` uses `-o:minimal` with no debug info).
- **release:** `-o:speed -source-code-locations:filename -no-rpath -extra-linker-flags:"-s"`. keep bounds/safety checks unless measured otherwise.
- **vet:** `-vet -vet-cast -vet-style -vet-semicolon -vet-tabs -vet-atomic-access` (or `-vet -strict-style`) scoped with `-vet-packages:<list>`.
- set `set shell := ["bash", "-euo", "pipefail", "-c"]` and `set script-interpreter := ["bash", "-euo", "pipefail"]` (for `[script]`). add `set windows-shell := ["bash", "-euc"]` + `export MSYS_NO_PATHCONV := "1"` for Windows Git Bash repos.
- match CI runner `just` versions: `ubuntu-26.04` ships `1.45.0` (no 1.47+ `set lazy`); `ubuntu-24.04`/`ubuntu-slim` ship `1.21.0` (no `[arg]`/`[script]`).
- prefer `just` builtins (`os()`, `arch()`, `error(...)`, `env(key, default)`, `cache_directory()`, `{{quote(var)}}`), `[group('...')]`, `[parallel]`, and recipe dependencies over nested `just` calls.

## Clay vendoring

- pin one `vendor/clay/clay.h` and matching `vendor/clay/clay.odin`.
- archive paths: `vendor/clay/linux/clay.a`, `linux-arm64/clay.a`, `macos/clay.a`, `macos-arm64/clay.a`, `windows/clay.lib`, `wasm/clay.o`.
- on x86_64 Linux, compile `clay.a` with `-march=x86-64 -mtune=generic -fPIC -O3` for portability.

## text backend choice

| backend                                     | best for                                                                     | trade-offs                                                                          | example                      |
| ------------------------------------------- | ---------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- | ---------------------------- |
| `vendor:stb/truetype`                       | minimal single-font UI, small launchers, zero extra libs                     | no complex shaping, fallback chains, or color emoji                                 | `slate`                      |
| `vendor:sdl3/ttf`                           | cross-target apps (Linux, WASM, webOS, Android) needing shaping and fallback | manual fallback management, atlas placement sensitivity                             | `stuff`, `leantube`, `xenon` |
| native (Pango/Cairo, CoreText, DirectWrite) | desktop apps needing native font fallback, color emoji, and rich editing     | 3 platform C bridges, higher startup/RSS; impractical where Pango is absent (webOS) | `spoti`                      |

## target build notes

- **WASM (`stuff`, `qr`, `yoink`):** compile `clay.h` with `clang -c -DCLAY_IMPLEMENTATION --target=wasm32 -nostdlib -std=c99 -O3 -mbulk-memory -o vendor/clay/wasm/clay.o`; build Odin with `-target:wasi_wasm32 -define:SDL3_WASM_LIB=sdl3 -define:SDL3_TTF_WASM_LIB=sdl3`. on `dev-2026-12a+`, `core:math` and `base:runtime` float math are pure Odin on WASM/freestanding (no JS `odin_env` math imports).
- **Linux ARM64 (`slate`, `xenon`, `leantube`):** use `~/.cache/arm64-sysroot`, compile Odin with `-target:linux_arm64 -use-single-module -build-mode:obj`, link with `clang --target=aarch64-unknown-linux-gnu -fuse-ld=lld --sysroot=...`.
- **Android (`leantube`, `xenon`):** `-subtarget:android` (API 29+) for `arm64-v8a` and `armeabi-v7a` (softfp-patched Odin for `armeabi-v7a`; AAPCS vs Odin `is_hfa` breaks Clay `measure_text` otherwise), export `SDL_main` behind an `SDLActivity` subclass, isolate in `#+build linux:android`.

## repo map

- **desktop + native text + parallel tests + Windows/macOS:** `spoti`
- **desktop + WASM + Wayland DnD + Linux services + archives:** `stuff`
- **webOS + Odroid + Android + HTTP/3 playback + `[parallel]` justfile:** `leantube`
- **webOS + Odroid + Android + NFS + GLES OSD + ASS subtitles:** `xenon`
- **minimal ARM64 launcher + `stb_truetype` + CEC + sysroot cross-build:** `slate`
