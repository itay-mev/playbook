# Aseprite art pipeline

The shipped game and the [Playbook art style](art-style.md) are the visual
references for migrations. Keep the current silhouette, colors, scale, and
registration unless the migration ticket carries approved changes. Review an
in-game preview and obtain human approval before landing new production art.

## File layout

- Put runtime art under `assets/sprites/<surface>/`. Use one folder per surface
  and snake_case filenames. Match the consuming script's name where practical.
- Commit the layered `<name>.aseprite` source beside its Godot-ready `<name>.png`.
  New sources use `.aseprite`. The four existing player and referee `.ase`
  sources remain in place and use the legacy sheet export steps below.
- One PNG represents the entire source canvas at 1×. Lay out any poses, states,
  or atlas cells on that canvas. Document the cell size, order, and registration
  where the game loads the asset. Leave reference layers hidden when saving.
- Keep editable mockups in [docs/art-source/](art-source/) until promoted to
  runtime art. Commit the PNG's Godot-generated `.import` file. The `.godot/`
  cache and `build/` output stay local.

## Shared palette

Load [playbook.gpl](../assets/sprites/playbook.gpl) through Aseprite's palette
menu using **Load Palette**. The named swatches use the hex colors in
[PlaybookTheme](../scripts/theme.gd) and the [art style](art-style.md).
Deep Ember `#D9481C` is the primary action color and cream paper `#EAD7AD`
is the paper surface. Heat `#F0A052` and exhaustion `#9BC8E0` retain their
signal roles, including amber exhaustion warning `#FFBB70`. Preserve exact
material RGB values in palette-swapped player sheets. Review palette changes
against both references.

## Export on Windows

1. Open the layered source in Aseprite. Check the frame layout and layer
   visibility against the consuming script. Keep transparent backgrounds and
   use the original canvas dimensions.
2. Use **File → Save As** and choose PNG beside the source, with the same base
   name. If the canvas contains transparency, keep its alpha channel. Export at
   100% in RGB/RGBA with the whole canvas, no trimming or resampling.
3. For the equivalent batch export from the repository root in PowerShell,
   point `$aseprite` at your installation and run the following. The referee's
   legacy source stores three 32 × 36 animation frames. Export them as a
   96 × 36 horizontal sheet ordered ready, moving, foul. In the GUI use
   **File → Export Sprite Sheet**, choose a horizontal layout, and leave
   trimming and padding off.

   ```powershell
   $aseprite = 'C:\Program Files\Aseprite\Aseprite.exe'
   & $aseprite -b assets/sprites/referee/referee.ase --sheet-type horizontal --sheet assets/sprites/referee/referee.png
   ```

   For a single-canvas source, use `--save-as` followed by the destination PNG
   in place of the sheet options.

   The legacy player sources use five 32 × 36 animation frames. Preserve the
   existing 160 × 216 runtime layout with five pose columns and six separate
   rows (skin, socks, shoes, jersey, close crop, foreground hand). Leave the
   ball reference out of that PNG. The regular full-canvas and referee commands
   do not assemble this player-specific atlas.

4. Open the repository in Godot 4.5.1 or run an editor import. In the PNG's
   **Import** tab, use **Texture2D**, **Compression → Mode → Lossless**,
   and **Mipmaps → Generate → Off**. Disable automatic 3D import changes for
   these 2D assets. Choose **Filter → Nearest** on the consuming CanvasItem or
   set `CanvasItem.TEXTURE_FILTER_NEAREST` in the drawing code. Nearest is a
   CanvasItem setting in Godot 4.5.1. Reimport and commit the generated metadata.
5. Compare source size and in-game size, including any state or pose variants.
   For an unchanged re-export, compare decoded RGBA pixels to the previous PNG.
   Keep both files together in the review.

## Batch export and verification

With Aseprite and Python 3 installed on Windows, run this from the repository
root in PowerShell. Update the executable path for your installation. Omit the
first line if `aseprite` already resolves on PATH.

```powershell
$env:ASEPRITE_BIN = 'C:\Program Files\Aseprite\Aseprite.exe'
python ci/sprite_exports.py export
```

The batch exports every runtime `.aseprite` under `assets/sprites/` beside its
source. It excludes review mockups and the legacy player and referee `.ase`
files. Keep using their existing sheet export settings. Each new source should
have one frame, with every pose or state already arranged on its canvas.

Open the project in Godot to import new PNGs and apply the settings above.
Godot's project default under **Rendering → Textures → Canvas Textures →
Default Texture Filter** is **Nearest**. Leave sprite nodes on that inherited
setting or explicitly use **Nearest**. Commit each edited source, its PNG,
its Godot-generated `.png.import` metadata, and the generated
[`exports.json`](../assets/sprites/exports.json). Refresh the manifest through
the batch command whenever either file in a pair changes or a pair is moved
or removed.

Run `python ci/sprite_exports.py check` to verify the exports and imports.
The checker uses SHA-256 of both files in each pair so the result survives a
fresh checkout. It also checks the nearest default and confirms mipmaps are
off in every runtime PNG's import metadata, including legacy sprites.
GitHub Actions runs this check before Godot imports resources. Export stays
local because the hosted workflow has no licensed Aseprite installation.
The [Aseprite FAQ](https://www.aseprite.org/faq/) describes its compiled binary
distribution terms.

## Missing exports

An independently missing art PNG must leave startup and the affected surface
usable. Load optional sprite textures at runtime and validate the layout before
drawing. Keep the current drawing or a clear placeholder for absent or
unimported art. Player placeholders preserve the team color and jersey number.
The referee placeholder preserves its location and role. Test from a fresh
import with the PNG absent and enter the affected flow, then restore the export
and reimport it before committing.

## Surface inventory

| Surface | Current implementation | Migration ticket |
| --- | --- | --- |
| Player body sheets | Three paired sources and PNGs, palette-swapped by `approved_player_sheet.gd` | Existing production art and missing-export coverage [#290](https://github.com/itay-mev/playbook/issues/290) |
| Referee | Paired three-pose source and PNG rendered by `court_referee.gd` | Re-export proof and missing-export coverage [#290](https://github.com/itay-mev/playbook/issues/290) |
| Play Calls indicator | Paired Aseprite source and ball PNG. The usage wedge, count, and fallback are drawn by `play_call_indicator.gd`. | [#291](https://github.com/itay-mev/playbook/issues/291) |
| Court, hoops, crowd and fixtures | In `court/`, apron, floor and markings share a neutral 1152 × 544 projection. The final 80 floor rows hold the gloss overlay. See the [LibreSprite arena template](art-source/arenas/README.md) for layers and venue setup. Hoops use 144 × 144 cells, left and right columns, left/neutral/right views down the sheet. Stands have 8 px of bleed per side, a 458 px bowl, six 122 px cheering strips and a 55 px extra deck. [Match comparisons](art-source/reviews/292/) | [#292](https://github.com/itay-mev/playbook/issues/292) |
| Clipboard and play cards | In `clipboard/`, `board` layers wood, paper and the separately centered clip. The `cards` atlas holds normal, hover, selected, heat and transparent chain cells (174 × 142 each), then a 10 × 10 make pip. Row two repeats the four face states with an ember focus border replacing ink. Costs downsample the shared Play Calls ball once per drawer. Routes and symbols in `play_diagram.gd` stay data-driven. | [#293](https://github.com/itay-mev/playbook/issues/293) |
| Menu, act itinerary and bracket backdrops | In `backdrops/`, the home arena, shared arena and bracket use 1152 × 648 canvases. The 525 × 527 menu board has a (2, 2) paper origin, with room for the outline and shadow. Menu play paths animate from code. | [#294](https://github.com/itay-mev/playbook/issues/294) |
| Skills, HUD pips, whistle and roster icon | Glyphs in `player_skill.gd`; procedural HUD and roster marks | [#295](https://github.com/itay-mev/playbook/issues/295) |
| Scoreboard and LED digits | Code-drawn scoreboard and segment numerals | [#296](https://github.com/itay-mev/playbook/issues/296) |
| Ball, carrier cue, heat, recovery and chain effects | In `effects/`, the 24 × 24 classic ball and 12 × 12 broadcast ball center on the same position used for hand, flight and rim. The broadcast cel draws at 2× before the existing projection and grip transforms. The 80 × 80 court heat aura centers 18 px above the player anchor and stretches 1.18× vertically. Both 56 × 56 recovery marks center on the portrait. The chain-live ember edge uses the transparent clipboard atlas cell. The gold `#FFE084` carrier cue remains the code-drawn overlay in `player_sprite.gd`. | [#297](https://github.com/itay-mev/playbook/issues/297) |
| Portrait and draft/coach card frames | Shared code-drawn headshots and frame treatments with live profile data | [#298](https://github.com/itay-mev/playbook/issues/298) |
| Modal and event mockups | Approved design references in `docs/art-source/`. The event shell uses a 40 × 40 nine-slice tile in `portraits/`, with the mockups’ dark fill and warm outline. The same folder holds the player portrait backings plus the 56 × 56 draft and coach tiles. The draft candidate atlas orders normal, hover, pressed and focus left to right. Coach portraits can be added as `portraits/coaches/<coach_id>.png`. | Event card treatments [#298](https://github.com/itay-mev/playbook/issues/298). Other modal shells have no scheduled migration. |
| Bus travel exteriors | In `travel/`, the four 384 × 218 sheets keep the camera frame in rows 0–215 and a repeating lane-mark tile in columns 0–59 of rows 216–217. The scene renders at 3× in the design viewport alongside the separately registered bus and coach. Edit the active pool in `resources/travel/road_scenes.tres`. | [#316](https://github.com/itay-mev/playbook/issues/316) |
| Export tooling and freshness checks | Local Windows batch export, a SHA-256 manifest and CI freshness and Godot import checks | [#299](https://github.com/itay-mev/playbook/issues/299) |
