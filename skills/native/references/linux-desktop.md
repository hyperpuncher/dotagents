# Linux desktop integration

use platform facilities before building custom services or receivers.

## clipboard and Wayland file transfers

copying files exchanges locations, not contents:

| MIME type                        | meaning                                                  |
| -------------------------------- | -------------------------------------------------------- |
| `text/uri-list`                  | CRLF-separated local `file://` URIs (no copy/cut intent) |
| `x-special/gnome-copied-files`   | action line + newline-separated URIs                     |
| `application/x-kde-cutselection` | separate copy/cut marker accompanying URI list           |

- inspect all supplied action markers and reject unsupported actions (for example cut when only copy is implemented) or contradictory offers.
- use SDL-supplied byte lengths (do not assume NUL termination). `SDL_SetClipboardData` invokes its cleanup callback on failure too, so do not double-free on error.
- Linux filenames can contain non-UTF-8 bytes: percent-encode raw bytes, require empty or `localhost` authority + absolute path, reject invalid escapes/NUL/remote schemes, and reject the entire list on invalid input.
- **receiving drops:** let SDL receive drops; adding a second Wayland receiver interferes with SDL's native drop receiver.
- **outgoing file drags:** SDL's public API does not start outgoing file drags. borrow Wayland display/surface via SDL properties, own only the added protocol objects, and dispatch source objects on their own Wayland event queue/worker so self-drop cannot deadlock the UI thread. transfer each send-pipe FD to one writer owner, handle `EINTR`/`EAGAIN`/`SIGPIPE` on the writer thread, and join writers before freeing payload bytes.

## file operations, undo, trash, and archives

- open directories with directory-only open so navigation never blocks on a FIFO; reject unsupported special files.
- **safe copy / archive output:** stage in a private directory on the destination filesystem -> check cancellation between chunks -> flush -> publish via atomic no-replace rename -> clean staging on failure/cancel. never follow symlinks as recursive copy targets.
- **undo history:** store device + inode identity to reject unrelated replacements at the same path; undo copy by moving to trash and redo by restoring that trash entry. route text undo before file undo when an input field has focus.
- **freedesktop trash:** same-filesystem move + valid `.trashinfo` under home, shared `.Trash/<uid>`, or private `.Trash-<uid>`. validate ownership and non-world-writable permissions (note FAT/exFAT may report `0755` after requesting `0700`). never silently permanently delete when trash is unavailable. for empty-trash, use descriptor-relative `fstatat` / no-follow `openat` / `unlinkat`.
- **libarchive:** probe disposable handles to enable only confirmed native filters (a call returning `ARCHIVE_WARN` can register an external subprocess fallback). avoid process-wide `chdir`/`umask`/`setlocale`; use thread-local UTF-8 locale and app-controlled file writes. reject path traversal (`..`, absolute paths, NUL), escaping symlinks, and unsupported encryption (e.g. encrypted 7z) honestly, and set output/depth/memory bounds.

## desktop services, volumes, and activation

- `inode/directory` opens a folder; `org.freedesktop.FileManager1` handles `ShowFolders` and `ShowItems`. install matching `.desktop` and D-Bus service files (with a distinct service filename to avoid package collisions).
- keep D-Bus I/O on a worker thread and wake the UI with owned requests. combine the bus FD and a stop FD in the worker wait.
- **arm64 `poll` caveat:** check native arm64 behavior; in pinned Odin arm64, `linux.poll(fds, -1)` passed an invalid timespec to `ppoll`, whereas `linux.ppoll(fds, nil, nil)` worked cleanly.
- compute free space via filesystem stats (`f_bavail * f_frsize` with overflow checks), not recursive scans. use udev/mount info + UDisks2 for desktop mount authorization.
- read desktop font size (points unless suffixed `px`) and text scale from portal settings with bounded startup queries.

## protocol testing

test clipboard, Wayland drag-and-drop, and D-Bus activation with real separate client processes inside a private headless compositor (`labwc`) and private `dbus-daemon`, never against the user's live desktop session.
