# Clay layout, clipping, and input

## initialization and lifecycle

- set max element count and text-cache capacity before calling `MinMemorySize`.
- keep the arena alive for the entire lifetime of the Clay context.
- clear the current Clay context before freeing its arena.
- do not share process-global Clay state across concurrent threads; serialize tests with `-define:ODIN_TEST_THREADS=1`.

## frame order

1. apply completed worker results and update authoritative state.
2. update layout dimensions.
3. convert pointer coordinates via SDL and set pointer state.
4. update scroll containers for the layout about to be built.
5. begin layout, declare hierarchy, end layout (`clay.EndLayout(delta_time)`).
6. consume render commands in order.
7. present, then run end-of-frame cleanup (evicted textures, temp allocator reset).

keep strings, `imageData`, `userData`, and custom payloads alive until render commands finish. dynamic ID labels may also need to survive into the next frame. never pass stack-local pointers to Clay.

## clipping and the 100-container limit

Clay allocates a fixed 100-entry scroll/clip container table. raising `SetMaxElementCount` does not grow it. every clipped element uses a slot, including per-caption clips.

- clip at the grid, table, or panel boundary, not on every label.
- fit text to its actual width instead of clipping every caption.
- `clay.SizingGrow()` around non-wrapping text (`wrapMode = .None`) inherits the text's minimum width, and `clip = {horizontal = true}` on the row skips child compression (while clipping every row's text wrapper burns the 100-clip table). compute exact `SizingFixed(remaining_w)` from the row width minus sibling widths instead. avoid inserting an empty `SizingGrow` spacer between two items in a container with `childGap` (Clay adds `(children - 1) * childGap`, doubling the gap); make the primary item `SizingGrow` instead.
- if a custom Clay SDL renderer omits `Border` commands, build focus rings with a `2px` outer rounded container (`padding = PaddingAll(2)`).
- for content-fit floating menus, measure across all items (not only the visible scroll window) and cache the clamped width per open/scale so scrolling never jitters width or re-measures text per frame.
- omit offscreen rows from layout; keep nested clips minimal.

## virtualize layout, not only drawing

Clay culls offscreen render commands, but still lays out every declared element.

for long grids and tables:

1. compute the visible row range plus small overscan.
2. emit leading and trailing spacers for omitted rows.
3. include gaps, padding, section headers, and partial rows in total height.
4. skip sections completely above or below the viewport (do not clamp negative local offsets to 0 and emit a full viewport of cards).
5. keep stable source indices on items for clicks, sorting, and artwork.

use the exact same rounded gaps, padding, and heights in height calculations and Clay declarations. keep sticky headers outside the scrolling body.

## scrolling and navigation

- prefer Clay's polymorphic `clay.UI(clay.ID(...))` over `clay.UI_WithId`, and `clay.SizingGrow()` / `clay.SizingFit()` (default `{}`). use `sdl.GetWindowPixelDensity` for scale and `sdl.PointInRectFloat` for box hit tests.
- round `clip.childOffset` to whole pixels (`{math.round(offset.x), math.round(offset.y)}`) while keeping Clay's internal `scrollPosition` fractional for smooth easing, so stacked text lines never jitter by 1px. call `clay.GetScrollOffset()` (or a wrapper around it) inside the `clay.UI(id)(config)` argument, never before `clay.UI(id)`, because it reads the currently open element on Clay's stack.
- never call scroll updates without a matching layout pass; Clay can discard saved scroll state.
- pick one owner for scroll offsets: Clay scrolling or app-managed smooth scrolling. never let both integrate the same wheel event.
- smooth scroll, hold-drag, and inertia need frames without new input; step them before the idle wait.
- reveal a selected item only when selection or content changes, not every frame. for interruptible smooth scroll reveals, evaluate target bounds against the current scroll position (not the previous animation target) so reversing direction mid-transition stops or turns around immediately.
- clear mouse hover when switching to keyboard/remote navigation.
- restore selection by stable identity after reloads or sorts, not by old row index.

## IDs and hit testing

- avoid formatting ID strings every frame; use compound IDs or stable integer keys.
- in Clay's Odin binding, `clay.ID(label, index)` calls `_HashString` with `index` as seed (leaving `offset = 0`; only `ID_LOCAL` and `GetElementIdWithIndex` set `offset`). do not decode row indices from `offset`.
- convert pointer coordinates with SDL and intersect hit bounds with the visible clip rect so offscreen rows cannot catch clicks.
- split mouse down from mouse up: handle direct manipulation (scrollbars, sliders, resize handles, text caret/selection, drag-arm) and outside-popup dismissal on `MOUSE_BUTTON_DOWN` (consuming the press so controls behind popups do not fire). activate buttons, cards, links, chips, toggles, and menu items on `MOUSE_BUTTON_UP` only when press and release land inside the same box.
- store `press_point: Maybe(sdl.FPoint)`, test both press and release against one `clay.GetElementData` lookup per target, and hoist scroll-clip checks out of visible item loops. scope press-down animations to `press_point` so dragging off one button onto another does not squish the second button.
- clear `press_point` on wheel scroll, non-left button down, `Escape`, display scale/density change, and window focus-loss/hide/minimize/resize events; clear at end of frame only when `.LEFT not_in frame.buttons` so same-frame `DOWN+UP+DOWN` stays intact. SDL3 auto-captures the mouse while a button is held (no manual `SDL_CaptureMouse` needed).
- set decorative overlays and fades to pointer passthrough, constrain context menus to the viewport, and store the target `clay.ElementId` (plus stable identity) on floating menus to keep the right-clicked row highlighted while open.

## renderer clip stack

- on `ScissorStart`, intersect the new rect with the parent clip (honoring active clip axes). on `ScissorEnd`, restore the parent clip, not `nil`.
- round fractional clip bounds outward: `floor(left/top)`, `ceil(right/bottom)`, then derive `w/h` from those edges to avoid 1px gaps.
- keep push/pop balanced even when an intersection is empty.
