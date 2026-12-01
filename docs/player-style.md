# Player sprite style

The [living art style sheet](art-style.md) defines the live 32 × 36 player grid and shared palette. This historical 16 × 18 template documents the original code-drawn preview. The match camera is top-down. Read the head, shoulders, bent arms, shorts and planted shoes before individual facial features. The [player preview](../scenes/previews/player_style.tscn) shows the target next to court lines at the 1152 × 648 match viewport.

| Element | Source pixels and colors |
| --- | --- |
| Grid and scale | 16 × 18 pixels per transparent cell. Use nearest-neighbor sampling and 2× integer scale in the reference viewport. The 32 × 36 cell is comparable to the current match marker footprint. |
| Ground anchor | Plant the cell at (8, 15), using a zero-based top-left origin. Preserve the same registration across frames. Draw a separate translucent floor shadow behind the feet. |
| Facing and silhouette | Show the top of the head and both feet. Offset the leading arm and shoe for east and west; mirror the body for the opposite facing. Keep facing and body pose separate from the upright number overlay. |
| Outline and light | Use a one-pixel silhouette outline `#191D2A`, a flat midtone and at most one shade and one highlight per material. Light from screen upper-left. Use the highlight sparingly on shoulders and shoe tops. No gradients, antialiasing or semitransparent body pixels. |
| Home kit | Shade `#274068`, jersey `#4978B5`, trim `#7BB6E9`, shoes `#D4E5F3`. |
| Away kit | Shade `#6E2D38`, jersey `#AE4A49`, trim `#E67F6B`, shoes `#F2D9CB`. |
| Appearance | Share shape and jersey channels across teams. Configure team kit and jersey number independently of player identity and pose. Use a skin-tone ramp for head and hands and a separate hair swatch. Keep the source sheet in indexed color so the jersey shade, jersey base, trim and shoes can be remapped without recoloring skin. |
| Numbers | Overlay a 3 × 5 pixel glyph per decimal digit in `#FFF4DB`, with one pixel between digits. Center the 3- or 7-pixel string horizontally within the reserved chest zone (x 4–10, y 6–10). Display 0–99 without padding or mirrored digits. |
| Ball and possession | Use a separate 7 × 7 ball with fill `#FA9F49`, outline and seam `#46272A`, shade `#D16B36` and highlight `#FFCF82`. Place a two-piece ground bracket `#FFD674` only under the current carrier. A loose ball keeps its seams and shadow with no bracket. |

## Generation prompt

Paste the table above in place of `{STYLE_SPEC}` in every request. Keep the columns in the requested order when iterating.

```text
{STYLE_SPEC}
Create an original top-down basketball player sprite sheet on a transparent
background. Make one row with east ready and west ready, in that order,
one 16 × 18 cell per pose, with the planted foot anchor at (8, 15) in both.
Use the home kit swatches exactly and keep the chest clear for a 7 × 5
runtime number overlay. Show the head, shoulders, two arms, shorts and
two planted shoes. Give the leading arm and shoe a clear directional bias.
Use hard square pixels, a one-pixel outline and upper-left lighting.
Omit digits, ball, cast shadow, floor, logo, labels, lighting effects and gutters.
```

## Aseprite review

- Rebuild or clean the draft on a 16 × 18 grid in Aseprite. Snap outlines, remove stray and blended pixels, and replace off-palette colors. Separate body, kit, skin/hair and overlay layers while editing.
- Check both cells at 1× for clean pixel clusters and at 2× on a court for separated shoes and arms, visible facing, upright single- and double-digit overlays, and clear team and ball silhouettes. Confirm (8, 15) stays fixed when swapping frames; reject shifts, clipped silhouettes and stray border pixels.
- Export a transparent 32 × 18 PNG with no gutters, glow, baked digit, shadow or ball. The game supplies those overlays. Review the clean sheet and match-scale contact sheet with the human art reviewer before adding approved production assets under `assets/sprites/`.

Run the isolated code-drawn preview with `godot --path . res://scenes/previews/player_style.tscn`. It includes both teams, single- and double-digit numbers, and separate examples for held and loose balls.
