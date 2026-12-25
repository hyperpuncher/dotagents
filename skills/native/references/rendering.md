# drawing, icons, and artwork

## rounded geometry and masks

Clay emits corner radii, but `SDL_RenderTexture` does not clip corners and SDL's 2D renderer has no native rounded-rect primitive:

- **alpha-fringe `SDL_RenderGeometry`:** solid inner ring near `r - 0.5`, transparent outer ring near `r + 0.5`. works for fills, borders, and textured images.
- **SDF nine-grid mask (`spoti`):** analytical SDF coverage (`clamp(r - sqrt(dx^2 + dy^2) + 0.5, 0, 1)`) at final output size, cached in a small bounded table (e.g. 32 masks) and drawn with `SDL_RenderTexture9Grid`. for surface cover corners, use inner/outer squared-distance early-out and 4-way symmetry instead of brute-force SSAA.
- **inverse corner mask:** fast for solid-background banners, not a general alpha clip.

SDL renderer gotchas:

- `SDL_RenderGeometry` uses per-vertex color and ignores `SDL_SetTextureColorMod`/`AlphaMod`, while the texture's **blend mode still applies**.
- SDL's software `SDL_RenderGeometry` truncates float vertices to integer pixels (jagged small circles). on software overlays, pre-mask circular artwork with a sub-pixel SDF alpha mask on the `SDL_Surface` once and draw via `SDL_RenderTexture`.
- for edge-anchored animated bars, round `left/right/top/bottom` first, then subtract to get `w/h` so the bottom edge never wobbles.
- **gradients/fades:** Clay has no spatial gradient (`overlayColor` is a flat mix). generate a smoothstep alpha ramp with an 8px-wide Bayer dither to avoid 8-bit banding. use `SDL_RenderTextureTiled` only when texture height matches destination height (it tiles both axes); for variable-height fades, draw via `SDL_RenderTexture` with `.LINEAR`.

## SVG icons and artwork pipeline

- keep white SVG sources for tintable icons, rasterize once at exact output-pixel size via `IMG_LoadSizedSVG_IO`, upload to a texture, free the surface, and tint at draw time; re-rasterize on display scale change.
- transfer one owned `SDL_Surface` from worker to UI (pitch-aware upload), bound uploads per frame, and keep the last good cover visible while refreshing so arriving dimensions never shift layout.
- for large JPEGs on slower targets (`xenon`), TurboJPEG IDCT scaling (1/2, 1/4, 1/8) avoids full-size decode allocations.
- keep straight-alpha and premultiplied-alpha textures separate; never apply premultiplied clamps to straight-alpha images.
