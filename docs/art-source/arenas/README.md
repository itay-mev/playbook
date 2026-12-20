# Make a new arena in LibreSprite

Start with **Save As** on [arena_template.aseprite](arena_template.aseprite).
This is a working copy of the PODA Center ground, with the apron, wood and
markings stacked in game order. Toggle layers with the eye icons. Start with
`center-emblem`, `lane-paint`, `led-board` and `sponsor-marks`. Keep the
five seats on each side, scorer’s table and coach box aligned. Leave the bottom
strip clear in the preview. The hidden `gloss-overlay` is sampled separately
in the game.

Use an original team symbol at center court or a league emblem for a neutral
venue. Put fictional sponsors on the perimeter. Keep the wood clear of ads.
The game adds players, ball, hoops, effects and UI. Check that jerseys, ball
and yellow highlights stand out at 1152 × 648 and 960 × 540.

## Choose what to replace

The five [production sheets](../../../assets/sprites/court/) double as individual
LibreSprite templates. Start with a copy of just the sheets you want to change.
For a design made on the combined canvas, save a separate copy for each changed
sheet, delete the other layers and follow the dimensions below. Keep one frame,
RGBA transparency, original coordinates and 1× scale.

| Sheet | Canvas | Layers to keep |
| --- | --- | --- |
| apron | 1152 × 544 | `apron-base`, `led-board`, `bench-zone`, `sponsor-marks`. Crop the combined canvas at the top left, removing only the bottom 80 rows. |
| floor | 1152 × 624 | `planks`, `lane-paint`, `center-emblem`, `gloss-overlay`. Turn the gloss layer back on. Its last 80 rows draw over the court at y = 210. |
| markings | 1152 × 544 | `court-lines`, `lane-details`. Share these by default so every venue matches the same shot geometry. |
| stands | 622 × 1245 | Separate file. Keep `crowd-base`, `crowd-reaction`, `ribbon-boards`, `light-wash`. Update the ribbon sponsors for a new identity. Check all six cheering strips and the bottom bracket tier. |
| hoops | 288 × 432 | Separate file. Share by default. Recolor `stanchion` if desired. Keep `backboard`, `rim-net` and `shot-clock` registered in all six 144 × 144 cells. |

Sharing works by **whole sheet**. For instance, an apron copy can have new
signage and keep its bench layer unchanged. Later edits to the original bench
will need to be copied to any custom aprons.

## Add the approved venue

1. Put only the changed layered sources in a new directory such as
   `assets/sprites/court/river_hall/`. Use names such as `floor.aseprite`.
   Keep the working composite outside the runtime sprite tree.
2. Follow the [export steps](../../art-pipeline.md#batch-export-and-verification)
   with `ASEPRITE_BIN` pointing to LibreSprite. Run `python ci/sprite_exports.py export`,
   import in Godot 4.5.1, then run `python ci/sprite_exports.py check`. Include
   each PNG, source, PNG import file and the updated manifest.
3. In Godot open [arena_pool.tres](../../../resources/arenas/arena_pool.tres).
   Append a new ArenaVenue to Venues. Give it a unique ID such as `river_hall`.
   Set Floor to `res://assets/sprites/court/river_hall/floor.png` and fill in
   any other changed sheets. Empty fields inherit the shared PODA sheet.
   Leave Bracket Backdrop blank to use the match arena on the bracket.
4. Check both attack directions and the bracket. Approve the in-game captures
   before merging.

The first release has just PODA Center. A campaign uses the run seed and
one stop each for the easy game, hard game and tournament. All rounds through
the final share that tournament stop. The next act starts a new stop.
Reloading uses the same selection with the same pool. Changing pool order or
membership can change the venue on an existing run. It never advances match
RNG. Menus, travel and event scenes keep their own artwork.
