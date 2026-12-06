# TV targets and media playback

applies to media players and embedded/TV targets (`leantube`, `xenon`, `slate`).

## playback pipeline separation

```text
transport -> container reader -> encoded packet framing -> hardware decoder -> presentation
                                                        -> subtitle decoder/overlay
```

- keep transport, demuxing, framing, and presentation separate. never silently transcode or burn in subtitles when hardware decode + overlay is required.
- bound packet queues by both time and bytes; keep startup/rebuffer thresholds separate from max read-ahead.
- never move a live playback session while workers reference it; keep lock ordering fixed.
- on seek/stop, wake read-ahead waits and use cancellation generations to drop stale packets.
- keep optional subtitle queues non-blocking so they cannot stall audio/video or hang shutdown.

## HTTP ranges and FFmpeg framing

- reuse one curl handle per worker with strict TLS verification, timeouts, cancellation, and size bounds.
- validate HTTP `206` status and `Content-Range`, not only byte count. discard partial buffers before bounded retries; never retry cancellation.
- distro `libcurl` builds (e.g. Ubuntu/Debian `libcurl4t64`) may lack HTTP/3 so `curl_easy_setopt(.HTTP_VERSION, HTTP_VERSION_3)` returns `CURLE_UNSUPPORTED_PROTOCOL`; fall back to `HTTP_VERSION_1_1` when not in strict H3 mode. after selected HTTP/3 transport failures, retry once on a fresh TCP connection and keep that track on TCP. cache resolved 302 redirect edges across chunks until TTL expiry or error (falling back to the origin URL on stale-edge errors), and buffer bounded ranges in memory so sockets close promptly after each range. never log full signed media URLs.
- prefer FFmpeg bitstream filters/raw muxers for H.264/HEVC/AV1/AAC framing instead of hand-written container code.
- verify partial FFmpeg struct bindings with runtime version checks and real target ABI layout probes.

## playback truth, HDR, and subtitles

- use actual presentation timestamps (not requested seek targets or demuxed packet ends) for resume checkpoints and history.
- forward the decoder pipeline's complete video/HDR report (`mediaSei`, `mediaVui`) rather than guessing minimal `hdrType` payloads.
- keep original-language policy separate from codec compatibility; never silently switch an unsupported original audio track to a dub.
- keep authored ASS subtitle positioning/colors separate from player-control visibility. when seeking into the middle of an active caption, do a bounded subtitle-index lookback instead of rewinding video.

## webOS specifics (LG ARM32)

- LG TVs can have an aarch64 kernel with ARM32 softfp userspace; inspect ELF ABI/interpreter, not just `uname -m`.
- attach LG shell roles to SDL's custom roleless Wayland surface rather than replacing SDL's window backend.
- select compatibility paths by runtime capability (optional ACB vs `webos_foreign`, seat v1 on older compositors, avoid high-DPI `wl_surface.set_buffer_scale` where webOS 3.5 rejects it).
- use plain millisecond strings for native `Seek` on webOS 3.x+ (`strtoll` parser rejects JSON payloads), and coalesce rapid seeks to one latest pending target.
- keep C++ Starfish adapters thin (type conversion and forwarding only); keep all playback logic in Odin.
- record panel size, SDL buffer size, compositor capture, and graphics-plane size separately: a 4K SDL buffer can still be downscaled by a 1080p graphics plane.
- on old TV kernels where `statx` fails, fall back to libc/SDL directory APIs only where needed.

## Odroid / Linux ARM64 + libmpv + CEC

- cross-compile ARM64 against the synced target sysroot (see [alignment](alignment.md)).
- for desktop/Odroid playback, use `libmpv` (and attach separate audio streams via `audio-files` when needed; remember `audio-files` is a colon-separated path list, so escape scheme colons as `\\:`).
- FFmpeg's `http` protocol has no `http_chunk_size` option, so `libmpv` opens unbounded HTTP/1.1 GETs that CDNs like YouTube throttle after ~10 MiB. register a custom read-only protocol with `mpv_stream_cb_add_ro` (`read_fn`, `seek_fn`, `size_fn`, `cancel_fn`, `close_fn`) backed by bounded curl byte ranges (HTTP/3 with TCP retry) instead of passing raw CDN URLs to `mpv`.
- on desktop Wayland, prefer single-window embedded playback via `vo=libmpv` + `mpv_render_context_create` (`MPV_RENDER_API_TYPE_OPENGL`, `SDL_GL_GetProcAddress`, and `MPV_RENDER_PARAM_WL_DISPLAY` for zero-copy VAAPI/DMA-BUF) over spawning a second mpv window. wake `SDL_WaitEventTimeout` from `mpv_set_wakeup_callback` and `mpv_render_context_set_update_callback`, call `SDL_FlushRenderer` before and after `mpv_render_context_render` (it invalidates SDL3 GLES2 cached state), draw Clay directly over FBO `0` without clearing, present with VSync, call `mpv_render_context_report_swap`, and free `mpv_render_context` before `mpv_terminate_destroy`.
- keep remote/input handling (evdev, CEC in `slate`) decoupled from UI layout so the same 10-foot navigation works on Linux, webOS, and Android. in evdev, carry `ev.value == 2` (auto-repeat) separately from `ev.value == 1` (press) so pause/play/stop/OSD toggles ignore repeats while seek and speed keys still repeat.
- for KMS/DRM refresh-rate switching on TVs, keep 60 Hz for 30/60 fps SDR (skip unnecessary probes and mode switches), and hold AV briefly (~4.5 s) after an actual modeset so HDMI re-sync does not eat opening audio/video.
- if HDMI falls back to `1024x768` with 0-byte EDID and CEC `PA: f.f.f.f` on TV/AVR power-on (and `dw_hdmi_top_irq` stays frozen during a DRM master probe), add an `"unwedge"` pinctrl state (`GPIOH_0` `output-low` on Meson G12A/G12B) so `dw_hdmi_i2c_unwedge()` can pulse SDA and recover the DDC I2C master.

## Android TV (Media3 / ExoPlayer behind SDL3/Clay)

- **32-bit TV userspace and softfp ABI**: many Android TV boxes (Box R 4K Plus, Mi Box S, Xiaomi TVs) run 32-bit `armeabi-v7a` userspace on 64-bit SoCs, so ship both `arm64-v8a` and `armeabi-v7a`. Android `armeabi-v7a` uses softfp AAPCS (returning 8-byte float structs like `Clay_Dimensions` via hidden `sret` in `r0`), while stock Odin's `lbAbiArm32::is_hfa()` treats `linux_arm32` as hard-float even with `-subtarget:android`, shifting arguments and crashing in C callbacks like `measure_text`. compile `armeabi-v7a` with the softfp-patched Odin (`is_hfa() -> false`), and use `-o:minimal` on `armeabi-v7a` release (LLVM hits an `llvm::Align` assertion at `-o:speed`/`-o:size`).
- **translucent SDL3 overlay over hardware video**: subclass `SDLActivity` in plain Java (`getLibraries()` loads `SDL3`, `SDL3_ttf`, `SDL3_image`, `main`; Odin exports `SDL_main`). in `createSDLSurface()`, call `setZOrderMediaOverlay(true)` and `getHolder().setFormat(PixelFormat.TRANSLUCENT)`. set `SDL_GL_SetAttribute` (`CONTEXT_PROFILE_MASK = ES`, `2.0`, `RGBA = 8`) before `SDL_CreateWindow(..., {.OPENGL, .TRANSPARENT, .FULLSCREEN})` so `GLES2_CreateRenderer` does not reconfigure the window. insert a non-focusable `SurfaceView` (inside `AspectRatioFrameLayout`) at index `0` of `mLayout`, and add Media3 `SubtitleView` _after_ `mSurface` in `mLayout` (otherwise `SurfaceView.draw()` punches through the window canvas with `PorterDuff.Mode.CLEAR` and erases subtitles).
- **prevent stale frame flash between videos**: a regular `View` cover is punched through by `SurfaceView`. on stop, call `exoPlayer.clearVideoSurfaceView(videoSurface)` and `videoSurface.setVisibility(View.GONE)` to destroy the old SurfaceFlinger buffer immediately; set `VISIBLE` and reattach on the next load.
- **Media3 / ExoPlayer playback**: query real hardware ceilings via `MediaCodecList(REGULAR_CODECS)` (`!isSoftwareOnly()` + `areSizeAndRateSupported`). prefer `HttpEngineDataSource` (HTTP/3, gated on `SdkExtensions`) with `DefaultHttpDataSource` TCP fallback wrapped in a bounded memory-buffered `Range`-chunking `DataSource` (256 KiB initial probe chunk, 1 MiB steady chunks, cached 302 redirects, per-chunk deadline, reporting total length from `Content-Range`) so CDNs like YouTube do not throttle open-ended progressive streams. for RPC-backed custom `DataSource`s (like `libnfs`), Linux `nfsd` caps `rsize` at `1024 KiB`; `256 KiB` sync read-ahead is the LAN sweet spot (~78 MiB/s, lowest seek latency) while larger sync chunks hurt seek time without throughput gains (only pipelined `nfs_pread_async` at 1-2 MiB window raises throughput further). reuse the open handle across `close()`/`open()` seek cycles because `MatroskaExtractor` parses EBML headers in 1-4 byte `read()` calls. note Media3 `MatroskaExtractor` maps `FlagDefault`/`FlagForced` (not `FlagOriginal`), while `libmpv` exposes `track-list/N/{original,commentary,visual-impaired,hearing-impaired}` without a `dub` flag, so title matching is still needed across players. use `C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_ONLY_IF_SEAMLESS` on Android 11+ and a `WindowManager.LayoutParams.preferredDisplayModeId` fallback on Android 10 (restoring the original mode on stop).
- **hardware video overlay limits**: Odroid `drmprime-overlay`, Android `SurfaceView` under `SDLSurface`, and webOS Starfish all punch hardware video underneath a transparent UI surface, so UI shaders cannot sample video pixels for backdrop blur.
- **JNI, lifecycle, UI scale, and TV remote**:
    - call `android.redirect_stdio_to_logcat(...)` at `SDL_main` start (`SDLActivity` does not run `native_app_glue`, so stdout/stderr otherwise go to `/dev/null`).
    - use `core:sys/android`'s `jni_set_vm` + `jni_env()` on worker threads (attaches once per thread and auto-detaches via `pthread_key_t`), and `Call*MethodA` (`jvalue` array) to avoid ARM32/ARM64 varargs ABI issues.
    - post ExoPlayer calls to Android's main looper, snapshot state into `volatile` fields for lock-free polling, and push a registered SDL user event via `nativeWakeUI` on state changes.
    - Android TV reports `xhdpi` density `2.0` at 1080p; derive 1080p-designed UI scale from `height / 1080` instead of `SDL_GetWindowDisplayScale`.
    - reset global lifecycle flags (`running`, `browsing`, `dirty`) on `SDL_main` entry (Android can recreate an Activity in the same OS process), clear all SDL textures on `SDL_EVENT_RENDER_DEVICE_RESET`, set `SDL_HINT_ANDROID_TRAP_BACK_BUTTON=1`, pass through `KEYCODE_VOLUME_MUTE` in `dispatchKeyEvent` (`SDLActivity` only passes volume up/down), and set `android:allowBackup="false"` to keep auth tokens out of cloud backups.
    - on Android TV forms, call `sdl.StartTextInput` on Enter/click (not focus change) so the on-screen keyboard does not cover fields during D-pad navigation, and store user-editable release configs in `sdl.GetAndroidExternalStoragePath()` (writable by the app and reachable via `adb` on non-debuggable builds).
    - keep Android SDK/NDK and stripped CMake libs in `.cache/toolchain/`, build ABIs in parallel, and use `android:banner` with a 16:9 `320dp x 180dp` drawable. AGP 9.5+ / Gradle 9.9+ works on JDK 25/27 and targets API 37 (`platforms;android-37.0`, `build-tools;37.0.0`); invoke system `gradle` locally and `gradle/actions/setup-gradle` in CI instead of committing `gradlew`/`gradle-wrapper.jar`, and pass bounded `printf 'y\n'` instead of infinite `yes` to the `android` CLI (infinite `yes` can stall it). sign `minSdk >= 29` release APKs with ECDSA P-384 (`secp384r1`) or P-521 (`secp521r1`) PKCS12 and v2/v3 (`enableV1Signing = false`; `apksigner 37.0.0` rejects Ed25519/EdDSA and rejects `ML-DSA-65` when `minSdk < 37`, while v3 allows rotating to ML-DSA later).
