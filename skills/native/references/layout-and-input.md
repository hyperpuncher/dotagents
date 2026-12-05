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
5. begin layout, declare hierarchy, end layout.
6. consume render commands in order.
7. present, then run end-of-frame cleanup (evicted textures, temp allocator reset).

keep strings, `imageData`, `userData`, and custom payloads alive until render commands finish. dynamic ID labels may also need to survive into the next frame. never pass stack-local pointers to Clay.

## clipping and the 100-container limit

pinned Clay (`e6cc3694...`) allocates a fixed 100-entry scroll/clip container table. raising `SetMaxElementCount` does not grow it. every clipped element uses a slot, including per-caption clips.

- clip at the grid, table, or panel boundary, not on every label.
- fit text to its actual width instead of clipping every caption.
- omit offscreen rows from layout.
- keep nested clips minimal.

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
- round `clip.childOffset` to whole pixels (`{math.round(offset.x), math.round(offset.y)}`) while keeping Clay's internal `scrollPosition` fractional for smooth easing, so stacked text lines never jitter by 1px.
- never call scroll updates without a matching layout pass; Clay can discard saved scroll state.
- pick one owner for scroll offsets: Clay scrolling or app-managed smooth scrolling. never let both integrate the same wheel event.
- smooth scroll, hold-drag, and inertia need frames without new input; step them before the idle wait.
- reveal a selected item only when selection or content changes, not every frame.
- clear mouse hover when switching to keyboard/remote navigation.
- restore selection by stable identity after reloads or sorts, not by old row index.

## IDs and hit testing

- avoid formatting ID strings every frame; use compound IDs or stable integer keys.
- check the pinned Odin binding: `clay.ID(label, index)` hashes `index` as a seed rather than storing it in `ElementId.offset`. do not decode row indices from `offset`.
- convert pointer coordinates with SDL and intersect hit bounds with the visible clip rect so offscreen rows cannot catch clicks.
- stop overlay/menu clicks from falling through to underlying cards. set decorative overlays and fades to pointer passthrough.
- constrain context menus to the viewport without breaking their anchor logic.
- floating menus with default pointer capture clear `clay.PointerOver` on the row underneath; store the target `clay.ElementId` (and stable URI/identity) on the menu to keep the clicked row highlighted while open.

## renderer clip stack

- on `ScissorStart`, intersect the new rect with the parent clip (honoring active clip axes). on `ScissorEnd`, restore the parent clip, not `nil`.
- round fractional clip bounds outward: `floor(left/top)`, `ceil(right/bottom)`, then derive `w/h` from those edges to avoid 1px gaps.
- keep push/pop balanced even when an intersection is empty.
