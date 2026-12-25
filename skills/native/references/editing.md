# text input and editing

## `core:text/edit` gotchas

- **stable address:** `edit.State.builder` points to the `strings.Builder`. initialize the builder at its final owner address and never store active editors in a relocating dynamic array.
- call `setup_once` at init, not `begin` every frame (`begin` resets selection and undo history).
- on `dev-2026-12a+`, `core:text/edit` skips undo when no undo allocator is set (simple fields without undo need no dummy allocator). when undo is enabled, cap snapshot counts and free evicted entries through the snapshot allocator.
- refresh borrowed string views after mutations (builder growth can relocate backing storage).
- check grapheme boundaries **after** every mutation: inserting a joiner or deleting a separator can merge neighboring emoji/flags and leave the caret inside a cluster.

## caret, selection, and IME

- derive caret X, click hit tests, and selection rectangles from the **same shaped line** used for drawing; do not sum independent prefix widths.
- draw selection by painting the full line once, then redrawing it through each selection clip rect in the selected color (preserves kerning, ligatures, and bidi).
- keep IME preedit outside the committed builder; display inline and do not submit while composing.
- convert SDL text-input area rectangles from drawable pixels to window coordinates using actual display scale and offsets.
- schedule only the next caret blink edge as a deadline; suppress blink timers during active drag, selection, or unfocused states.
