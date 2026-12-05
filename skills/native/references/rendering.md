# drawing, icons, and artwork

## rounded geometry and masks

Clay emits corner radii, but `SDL_RenderTexture` does not clip corners and SDL's 2D renderer has no native rounded-rect primitive.

three tested approaches (pick one per need):

- **alpha-fringe `SDL_RenderGeometry`:** solid inner ring near `r - 0.5`, transparent outer ring near `r + 0.5`. works for fills, borders, and textured images.
- **SDF nine-grid mask (`spoti`):** compute analytical SDF coverage (`clamp(r - sqrt(dx^2 + dy^2) + 0.5, 0, 1)`) at final output size, retain a small bounded cache (e.g. 32 masks, trimming only past the cap on DPI changes), and draw with `SDL_RenderTexture9Grid`. for cover corners on surfaces, add inner/outer squared-distance early-out and 4-way corner symmetry instead of brute-force SSAA loops.
- **inverse corner mask:** fast for solid-background banners, not a general alpha clip over arbitrary content.

common geometry bugs:

- `SDL_RenderGeometry` takes explicit triangles/indices, not a triangle fan.
- include arc endpoints on every corner so horizontal/vertical edges do not slope.
- clamp radii to `min(w, h) / 2`.
- Clay colors are 0..255; `SDL_FColor` is 0..1.
- `SDL_RenderGeometry` uses per-vertex color and ignores `SDL_SetTextureColorMod` / `AlphaMod`, while the texture's **blend mode still applies** (enable alpha blending for textured fringes).
- for edge-anchored animated bars, round `left/right/top/bottom` first, then subtract to get `w/h` so the bottom edge never wobbles.
- SDL's software `SDL_RenderGeometry` truncates float vertices to integer pixels, making small circular textures jagged. on software overlay surfaces, pre-mask circular artwork with a sub-pixel SDF alpha mask on the `SDL_Surface` once and draw via `SDL_RenderTexture` instead of `SDL_RenderGeometry`.

## shadows and fades

- **popup shadows:** avoid banding from stacked low-alpha rects. cache a rounded-distance alpha texture or reuse a wide-fringe rounded helper, placed outside layout and pointer-passthrough.
- **gradients and fades:** Clay has no spatial gradient (`overlayColor` is a flat mix). for smooth dark fades without 8-bit banding, generate a smoothstep alpha ramp with an 8px-wide Bayer dither. use `SDL_RenderTextureTiled` only when texture height matches destination height (it tiles both axes); for variable-height fades (DPI-scaled strips or hero banners), draw via `SDL_RenderTexture` with `.LINEAR`.

## SVG icons

- use real SVG icon assets (e.g. Lucide optimized with SVGO) instead of Unicode symbols for UI controls.
- keep white SVG sources for tintable icons, rasterize once at exact output-pixel size via `IMG_LoadSizedSVG_IO` (when SDL_image SVG support is enabled on the target), upload to a texture, free the surface, and tint at draw time.
- re-rasterize size-dependent icons when display scale changes.

## artwork pipeline

```text
worker: fetch/read -> validate -> decode -> resize/convert -> SDL_Surface
UI:     accept current generation -> upload texture (bounded per frame) -> draw
```

- transfer one owned `SDL_Surface` instead of copying raw RGBA buffers. use pitch-aware upload APIs.
- bound uploads per frame so bursts of completed decodes do not stall interaction.
- prioritize selected and visible items; key caches by stable source identity + requested decode size.
- never let arriving image dimensions shift layout. keep the last good cover visible while refreshing or after a failed reload.
- for large JPEGs on slower targets (`xenon`), TurboJPEG IDCT scaling (1/2, 1/4, 1/8) avoids full-size decode allocations. bound max dimensions, total pixels, worker count, and pending surfaces before allocating.
- keep straight-alpha and premultiplied-alpha textures separate; never apply premultiplied clamps to straight-alpha images.
