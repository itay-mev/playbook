# Starting five appearance preview

Select one of your five starters on the court, use the roster buttons, or press **1–5**. The selected starter carries the ball and appears in the larger detail view. Both views use the home kit. Ready, Moving, and Shot apply to the full lineup. Reset starter restores the selected player's six defaults.

`resources/player_appearance_catalog.tres` defines the starter defaults and the available options. Its IDs are independent of display names, team, jersey number, position, pose, stats, and abilities. Keep existing IDs stable when changing a label or a swatch. Add entries under the corresponding field with a unique ID, display name, and layer data. Every option in a field can be combined with every option in the other fields. Shaved has an empty hair mask. Its hair color stays selected for when visible hair is restored. Team issue shoes follow the kit. The other shoe colorways keep their colors across teams.

| Starter | Skin | Hair | Hair color | Build | Socks | Shoes |
| --- | --- | --- | --- | --- | --- | --- |
| PG #4 | Umber | High fade | Ink | Lean | Crew | Mint |
| SG #12 | Peach | Curls | Copper | Lean | Ankle | Ivory |
| SF #21 | Golden | Close crop | Espresso | Balanced | Striped | Amber |
| PF #33 | Deep | Braids | Ink | Broad | Crew | Sky |
| C #45 | Alabaster | Shaved | Chestnut | Broad | No-show | Rose |
| Catalog fallback | Golden | Close crop | Ink | Balanced | Ankle | Team issue |

An unknown or empty selection falls back to the configured starter default, then to the catalog default. If both are unavailable, the first remaining entry in that field is used. Every supported field needs at least one entry. Standalone preview edits live in memory for the session. From Home, open **Settings → Starting Five** to save changes in the coach profile. **Play** uses those saved home appearances.

## Campaign setup handoff

On confirmation, read the resolved IDs with `get_id(starter, field)` from [the starter appearance model](../scripts/starter_appearances.gd). Read each catalog field for the five slots in PG, SG, SF, PF, C order. Pass those five home profiles as slot plus field-to-ID mappings to the first match. The match supplies the team kit and jersey number, and player stats and abilities come from the roster. [Campaign setup #55](https://github.com/itay-mev/playbook/issues/55)

The campaign generates its own read-only opponent profiles. [Opponent appearance generation #56](https://github.com/itay-mev/playbook/issues/56)

## Layers and palette

- Both views use the live player drawing from [the art style sheet](art-style.md). The player grid is 32 × 36 with a stable ground anchor at (16, 31) in ready, moving and shot poses. The floor uses 1.18 display pixels per source pixel and the detail view uses 2.25.
- Hair layers use a 12-pixel row aligned to the scalp. Use `.` for transparency, `O` for outline, `h` for base and `H` for a highlight. Shaved has no layer. The hair and body reflect together while the chest glyph stays upright.
- Socks use four-pixel rows that fit inside the leg outline immediately above the shoe collar. Use `c` and `k` for cloth and shade, and `b` for the stripe. No-show has no cloth rows. Shoes take a shade and base, or an empty ramp for team issue colors.
- Body-build data is seven row spans, specified by their first occupied column on a half-width grid. Skin uses shadow, base and highlight. The kit resources supply the jersey and shoe inks. The separate ball follows the selected pose's hand point.
- This is a code-native art prototype. See the [production workflow](art-style.md#review-and-updates) for human review of production art.

## Verification

Run from the repository root with the pinned Godot 4.5.1 executable.

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
"$GODOT_BIN" --headless --path . --quit-after 5 res://scenes/previews/player_style.tscn
"$GODOT_BIN" --headless --path . --quit-after 5 res://scenes/previews/player_variations.tscn
"$GODOT_BIN" --path . --resolution 1152x648 res://scenes/previews/player_variations.tscn
"$GODOT_BIN" --path . --resolution 960x540 res://scenes/previews/player_variations.tscn
"$GODOT_BIN" --path . --resolution 1152x648 --script res://scripts/previews/player_art_review.gd
"$GODOT_BIN" --path . --resolution 960x540 --script res://scripts/previews/player_art_review.gd
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
./build/windows/basketball-playbook.exe --headless --quit-after 5
```

At each resolution, select players with the mouse on the court and roster buttons and with the **1–5** shortcuts. Give each player a distinct shoe colorway using their menu, then revisit all five to confirm their choices remain independent. Change skin, hair, build, and socks on a double-digit starter and inspect Ready, Moving, and Shot. Check the home jersey colors, digits, ball, and selection marker across the floor and the inset. Reset one starter and confirm the other starters keep their edits.

The art review script writes the same contact sheet, Starting Five and broadcast captures at each window size under `build/art-review/`. The contact sheet shows each hair and sock style, both teams and facings, all three poses and both jersey digit widths. It opens the regular campaign entry screen and match for the other two captures.
