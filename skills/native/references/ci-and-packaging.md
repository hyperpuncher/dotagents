# native CI, packaging, and releases

keep build/test, package verification, and publication separate.

## runner matrices and native checks

- cross-target `odin check` validates types and syntax, **not** syscalls, dynamic linking, fonts, or runtime packaging. run native Linux, macOS, and Windows check/test/build/bundle jobs on PRs and `main` pushes (gate only `upload-artifact` to tags/dispatch), pass `-define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true` on every runner, and ensure arch-specific `foreign import` archives (e.g. `linux-arm64/clay.a`, `arm64-qr`) are built by test/check prerequisites.
- split checks cleanly:
    1. source/type/vet check;
    2. linked build against target libraries;
    3. native headless unit/UI tests (plus private `labwc`/`dbus-daemon` protocol tests where needed);
    4. installed package smoke test;
    5. permissioned visible/device check.
- scope GitHub Actions permissions per job: build/PR checks must run without publish secrets. separate build and release concurrency groups so a new push never cancels a live release publish.
- optimize measured CI cost: run independent packaging jobs in parallel with the test matrix, pin `release:` in `setup-odin` (keep `cache: false` default), cache custom toolchains/sysroots keyed by source pins + patches + arch, and never cache root-owned system dirs like `/var/cache/apt/archives`.

## platform packaging notes

- **Linux / AUR / Debian:** validate shell scripts with `shellcheck`, `.desktop` files with `desktop-file-validate`, and workflows with `actionlint`. build AUR `PKGBUILD`s as a non-root user before tagging (include tools invoked by top-level `justfile` backticks such as `jq` in `makedepends` and `aur-check`; if Arch's packaged `odin` lags `makedepends`, install pinned Odin into `/opt/odin` in `aur-check` and pass `--nodeps` in local/CI `makepkg` only when `! pacman -T 'odin>=...'`). `aur.archlinux.org` supports post-quantum hybrid `ssh-mldsa44-ed25519` keys and `mlkem768x25519-sha256` KEX on OpenSSH 10.6+. for `.deb`, reuse `install.sh`, place licenses in `/usr/share/doc/<pkg>` (with `copyright`), set `umask 022` and `chmod 0755` on staging root and `DEBIAN`, validate Debian version syntax, build with `dpkg-deb --root-owner-group -Zxz`, and smoke-test `apt-get install -y --no-install-recommends ./pkg.deb` in CI. remember `actions/upload-artifact@v7` with `archive: false` uploads one file per step (named by its filename), and `actions/download-artifact@v8` needs `skip-decompress: true` when downloading `archive: false` ZIP-based artifacts like `.apk` so they are not extracted. keep real runtime deps (`xdg-utils`, font providers, UDisks2) even when ELF scanners omit them.
- **Windows:** load MSVC + Windows SDK once, run shared scripts under Git Bash with `MSYS_NO_PATHCONV=1`, use relative paths under `build/` for native curl (not `/tmp`), select Windows `tar.exe` explicitly for ZIP bundles, and bundle dynamically loaded codecs alongside `SDL3_image.dll` (such as `libwebp`, `libavif`, `libpng`, `libtiff` DLLs).
- **macOS:** choose either bundled dylibs or declared Homebrew dependencies consistently, and pass `-minimum-os-version:<ver>` to Odin plus `-mmacosx-version-min=<ver>` to C bridges to match `LSMinimumSystemVersion` in `Info.plist` (avoids LaunchServices `-10825` when built on a newer SDK). for Liquid Glass icons, compile `.icon` bundles with `xcrun actool` (needs full Xcode, not standalone CLT) into `Assets.car` + `AppIcon.icns`, set `CFBundleIconName`, skip `SDL_SetWindowIcon` inside `.app` bundles (Cocoa overrides the Dock icon via `setApplicationIconImage`), and use a transparent 1024x1024 PNG layer when SVG `<filter>`/`<mask>` shading is needed. ad-hoc signed apps change CDHash per release, re-triggering legacy Keychain prompts (`kSecUseDataProtectionKeychain` requires Developer ID + entitlement); keep a `0600` state-dir fallback if Keychain is denied. if the app or a child process uses Bonjour/mDNS, declare `NSLocalNetworkUsageDescription` and `NSBonjourServices` in `Info.plist` for macOS 15+ Local Network Privacy.
- **Android:** build on x64 Ubuntu (`linux-x86_64` NDK prebuilts) with `actions/setup-java@v6` (Java 25), `gradle/actions/setup-gradle@v6` (handles Gradle install and caching without committing `gradlew`/`gradle-wrapper.jar`), and `android-actions/setup-android@v4`, cache only the runtime toolchain outputs (`odin`, `android-platform`, `android-sdk`, `src/SDL/android-project`) rather than the entire `.cache/toolchain` tree (avoids multi-GiB restores of downloads/CMake build dirs), support both `android` CLI and `sdkmanager` (bounded `printf 'y\n'` stdin), derive numeric `versionCode` from `major*10000 + minor*100 + patch`, and sign tag releases with an ECDSA P-384/P-521 PKCS12 keystore from CI secrets (`enableV1Signing = false`, v2/v3 enabled; `apksigner 37.0.0` rejects `ML-DSA-65` for `minSdk < 37`; fail on tags if signing secret is missing, fall back to debug signing on PRs).

## release and feed ordering

1. verify tag/version match and required asset set from tested CI artifacts (never re-wrap already compressed archives).
2. create a draft release and upload verified assets first.
3. read uploaded asset names, sizes, and SHA256 digests from the GitHub API/CLI (hashes must match the **uploaded** asset, not a local rebuild).
4. generate any release feed using final version-tag URLs and upload it before publishing the release.
5. publish the release, then update external channels via `hyperpuncher/actions` reusable workflows (`publish-aur.yml@v1`, `publish-homebrew.yml@v1`, `publish-winget.yml@v1`) and `hyperpuncher/actions/release-notes@v1` (plus `aur-check.yml@v1` for Arch container verification). use `@VERSION@`, `@RELEASE_DATE@`, and `@SHA256_*@` placeholders in templates.
