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
- after selected HTTP/3 transport failures, retry once on a fresh TCP connection and keep that track on TCP. never log full signed media URLs.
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

- cross-compile ARM64 against a synced target sysroot (`~/.cache/arm64-sysroot`) using `odin build -target:linux_arm64 -use-single-module -build-mode:obj` + `clang --target=aarch64-unknown-linux-gnu -fuse-ld=lld --sysroot=...`.
- for desktop/Odroid playback, use `libmpv` (and attach separate audio streams via `audio-files` when needed, as in `leantube`).
- keep remote/input handling (evdev, CEC in `slate`) decoupled from UI layout so the same 10-foot navigation works on Linux, webOS, and future Android.

## Android (upcoming for `leantube` and `xenon`)

- keep app state, layout, and media logic decoupled from the desktop/webOS main loop so SDL3 Android lifecycle callbacks (`SDL_MAIN_USE_CALLBACKS`), surface pause/resume, and Android media/remote glue plug in cleanly.
- document concrete Android NDK/Odin/SDL3 rules here only after verifying the first real device build.
