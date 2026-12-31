# text rendering, metrics, and caching

keep the working text engine unless measured requirements justify switching. see [alignment](alignment.md) for choosing between `stb_truetype`, `SDL_ttf`, and native platform text.

## pixel alignment and DPI

- **fractional placement distorts glyphs** in accelerated `SDL_ttf` renderer atlases (for example `y = 148.5`). round the final **physical-pixel** draw position, not individual glyph advances:
    ```odin
    ttf.DrawRendererText(text, math.round(phys_x), math.round(phys_y))
    ```
- if SDL logical presentation is active, `round(logical_x)` may not land on a physical pixel. account for scale, viewport, and letterbox offset, or disable logical presentation during the text pass.
- track separately: window size, drawable/output pixel size, pixel density, user display scale, and logical presentation.
- reset Clay's text-measurement cache and re-rasterize cached text whenever font size or display scale changes.

## four distinct measurements

- **advance:** where the next glyph starts.
- **line box:** line height and baseline spacing.
- **visible ink bounds:** pixels actually painted by glyphs.
- **layout box:** rectangle assigned by Clay.

large bold titles can have a larger left bearing than small captions even when layout boxes align. measure ink bounds instead of guessing padding constants. use visible ink bounds for optically centered badges/digits, and use the font's `tnum` (tabular digits) feature when digit widths must stay stable.

Clay's `textAlignment` aligns wrapped lines; use the parent's `childAlignment` to align a single text child.

## `SDL_ttf` rules

- always use pointer + byte-length APIs for Clay slices (they are not NUL-terminated).
- `TTF_AddFallbackFont` appends without deduplicating. attach each primary/fallback pair once, at matching size/style, and clear bookkeeping when destroying fonts.
- `TTF_Text` already owns its string bytes; avoid mirroring a second owned string.
- for text editing, set `TTF_SetTextWrapWhitespaceVisible(text, true)` in both measurement and drawing so trailing spaces move the caret.
- for fitting: use `TTF_MeasureString` (returns bytes; snap to grapheme boundaries), measure the ellipsis too, handle widths narrower than the ellipsis, and clearly report whether the result is borrowed or allocated. for multi-line clamping in fixed-height Clay boxes, read `text.num_lines` and `TTF_GetTextSubStringForLine`, emit explicit `\n` line breaks, and pass `wrapMode = .Newlines` to Clay so Clay's word wrapper never disagrees with `SDL_ttf`'s line count.
- for middle ellipsis on filenames, snap both cuts to grapheme boundaries and preserve the file extension when it fits.

## native platform text (`Pango/Cairo`, `CoreText`, `DirectWrite`)

use one native layout object as the authority for size, ink bounds, baseline, fitting, hit testing, and selection ranges.

- prefer direct Odin bindings (`foreign import` for Pango/Cairo and CoreText/CoreGraphics, `proc "com"` for DirectWrite/Direct2D) behind an opaque per-platform struct so builds need zero C/C++ compilation.
- map UTF-8 byte offsets <-> UTF-16 indices (Windows/macOS) without splitting surrogate pairs, then snap to grapheme boundaries.
- premultiplied ARGB32 output requires `SDL_BLENDMODE_BLEND_PREMULTIPLIED`.
- **monochrome vs color emoji:** render monochrome text (pure ASCII, or non-ASCII with all `R == G == B` pixels on first raster) once in white `(255, 255, 255)` and tint on the GPU via `SDL_SetTextureColorMod(r*a/255, g*a/255, b*a/255)` + `SDL_SetTextureAlphaMod(a)` under `SDL_BLENDMODE_BLEND_PREMULTIPLIED`. this avoids CPU re-rasterization and texture churn on hover, active highlights, and theme switches. bake foreground RGB only when colored pixels (emoji) are present.
- in Pango, cache `PangoFontDescription` and ellipsis width per `(size, weight)` on the engine. for single-line LTR fitting, use `pango_layout_line_x_to_index` + `pango_layout_get_cursor_pos` directly on the already-shaped layout instead of `pango_layout_copy` + `PANGO_ELLIPSIZE_END` (fall back to `pango_layout_copy` only for multiline or RTL runs).
- bound raster width, height, stride, and total bytes before allocating. space-only strings have valid metrics even with no texture.
- do not bundle Pango/Cairo onto platforms without it (like webOS) unless a real feature gap justifies the extra ~9 MiB of libraries and startup/RSS cost.

## `stb_truetype` (`slate`)

good for minimal single-font launchers with zero extra native libraries: bake/rasterize glyphs into a content-keyed texture cache, rebuild on scale change, and keep the API identical at the Clay measurement boundary.

## caching and lifetime

- avoid call-order text slots for scrolling lists: scrolling shifts strings between slots and forces repeated rasterization. use a content-keyed LRU cache (`core:container/lru`) keyed by text + font/weight + size + scale + wrap width.
- keep separate limits for layout count and texture bytes (evicting a texture does not require destroying its layout).
- defer destroying evicted textures until after `SDL_RenderPresent` so commands already queued for the current frame stay valid.
