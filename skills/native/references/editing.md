# text input and editing

use `core:text/edit` for mutation, selection, movement, and undo. keep SDL events, validation, layout geometry, preedit, focus, and drawing in the app.

## `core:text/edit` lifecycle

1. initialize the `strings.Builder` in its final owner address.
2. initialize `edit.State` with explicit snapshot allocators and call `setup_once` with `&builder`.
3. enable `translate_by_grapheme` for Unicode fields.
4. call `update_time` on edits and dispatch through `perform_command`.
5. refresh borrowed string views after mutations (builder growth can relocate backing storage).
6. destroy snapshots before destroying the builder, including on partial init failure.

**stable address:** moving an initialized `edit.State` leaves `State.builder` dangling. never store active editors in a relocating dynamic array.

call `setup_once` at initialization, not `begin` every frame (`begin` resets selection and undo history).

## input, Unicode, and undo

- committed UTF-8 comes from SDL text-input events; shortcuts come from logical keycodes.
- consume editor shortcuts (Escape, Ctrl+Z, Backspace) before global navigation, file undo, or playback shortcuts.
- check grapheme boundaries **after** every mutation: inserting a joiner or deleting a separator can merge neighboring emoji/flags and leave the caret inside a cluster.
- choose a single-line policy explicitly (normalize or reject CR/LF/NUL) without silently stripping valid spaces.
- cap undo/redo snapshot counts and free evicted entries through the snapshot allocator. reset history when replacing logical field content, not on every keystroke.
- for password fields, block copy/cut and never log contents.

## caret, selection, and IME

- derive caret X, click hit tests, and selection rectangles from the **same shaped line** used for drawing. do not sum independent prefix widths.
- draw selection by painting the full line once, then redrawing that same full line through each selection clip rect in the selected text color (preserves kerning, ligatures, and bidi).
- keep IME preedit text outside the committed builder; display it inline and do not submit while composing.
- convert SDL text-input area rectangles from drawable pixels to window coordinates using actual display scale and offsets.
- reset caret blink on edits/movement and schedule only the next blink edge as a deadline; suppress blink timers during active drag, selection, or unfocused states.
