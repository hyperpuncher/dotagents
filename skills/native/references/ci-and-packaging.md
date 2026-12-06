# native CI, packaging, and releases

keep build/test, package verification, and publication separate.

## runner matrices and native checks

- cross-target `odin check` validates types and syntax, **not** syscalls, dynamic linking, fonts, or runtime packaging. run real native x64/arm64/macOS/Windows runners for supported targets.
- split checks cleanly:
    1. source/type/vet check;
    2. linked build against target libraries;
    3. native headless unit/UI tests (plus private `labwc`/`dbus-daemon` protocol tests where needed);
    4. installed package smoke test;
    5. permissioned visible/device check.
- scope GitHub Actions permissions per job: build/PR checks must run without publish secrets. separate build and release concurrency groups so a new push never cancels a live release publish.
- optimize measured CI cost: run independent packaging jobs in parallel with the test matrix, pin `release:` in `setup-odin` (keep `cache: false` default), cache custom toolchains/sysroots keyed by source pins + patches + arch, and never cache root-owned system dirs like `/var/cache/apt/archives`.

## platform packaging notes

- **Linux / AUR / Debian:** validate shell scripts with `shellcheck`, `.desktop` files with `desktop-file-validate`, and workflows with `actionlint`. build AUR `PKGBUILD`s as a non-root user before tagging (if Arch's packaged `odin` lags `makedepends`, install pinned Odin into `/opt/odin` in `aur-check` and pass `--nodeps` in local/CI `makepkg` only when `! pacman -T 'odin>=...'`). for `.deb`, reuse `install.sh`, place licenses in `/usr/share/doc/<pkg>` (with `copyright`), set `umask 022` and `chmod 0755` on staging root and `DEBIAN`, validate Debian version syntax, build with `dpkg-deb --root-owner-group -Zxz`, and smoke-test `apt-get install -y --no-install-recommends ./pkg.deb` in CI. remember `actions/upload-artifact@v7` with `archive: false` uploads one file per step (named by its filename), and `actions/download-artifact@v8` needs `skip-decompress: true` when downloading `archive: false` ZIP-based artifacts like `.apk` so they are not extracted. keep real runtime deps (`xdg-utils`, font providers, UDisks2) even when ELF scanners omit them.
- **Windows:** load MSVC + Windows SDK once, run shared scripts under Git Bash with `MSYS_NO_PATHCONV=1`, use relative paths under `build/` for native curl (not `/tmp`), select Windows `tar.exe` explicitly for ZIP bundles, and bundle dynamically loaded codecs alongside `SDL3_image.dll` (such as `libwebp`, `libavif`, `libpng`, `libtiff` DLLs).
- **macOS:** choose either bundled dylibs or declared Homebrew dependencies consistently. distinguish missing dylibs from Gatekeeper rejections via terminal/crash logs.
- **Android:** build on x64 Ubuntu (`linux-x86_64` NDK prebuilts) with `actions/setup-java@v6` (Java 25), `gradle/actions/setup-gradle@v6` (handles Gradle install and caching without committing `gradlew`/`gradle-wrapper.jar`), and `android-actions/setup-android@v4`, cache `.cache/toolchain`, support both `android` CLI and `sdkmanager` (bounded `printf 'y\n'` stdin), derive numeric `versionCode` from `major*10000 + minor*100 + patch`, and sign tag releases with an ECDSA P-384 PKCS12 keystore from CI secrets (`enableV1Signing = false`, v2/v3 enabled; fail on tags if signing secret is missing, fall back to debug signing on PRs).

## release and feed ordering

1. verify tag/version match and required asset set from tested CI artifacts (never re-wrap already compressed archives).
2. create a draft release and upload verified assets first.
3. read uploaded asset names, sizes, and SHA256 digests from the GitHub API/CLI (hashes must match the **uploaded** asset, not a local rebuild).
4. generate any release feed using final version-tag URLs and upload it before publishing the release.
5. publish the release, then update external channels (AUR/Homebrew) in a retryable workflow that accepts an existing tag without retagging.
