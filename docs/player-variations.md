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

- Use the [player style guide](player-style.md) and the 16 × 18 source grid. The ground anchor stays at (8, 15) in ready, moving, and shot poses in both facings. The prototype composes masks at 2× on court and at 4× in the detail view in the reference viewport.
- Draw shadow and the optional carrier cue on the floor. Draw legs and shoes, socks, posed arms, the kit body, head, hair, and finally the upright digit overlay. The separate 7 × 7 ball follows the selected pose's hand point. Face and body mirror together. The digit string continues to occupy the same chest zone.
- Skin uses shadow, base, and highlight. Hair uses the shared outline plus base and highlight. Hair masks are up to five rows of five pixels using `.` for transparency and `O`, `h`, `H` for outline, base, and highlight. Body-build data is seven row spans, specified by their first occupied column. Socks use one-column masks with transparency, kit light, and optional trim. Shoes take a shade and base, or an empty ramp for team issue colors. Jersey masks continue to take the style guide's team trim, base, and shade.
- The layered preview is a code-native art prototype. Before #31 consumes production art, review the cleaned indexed source layers and match-scale contact sheet with the human art reviewer, per [the production workflow](player-style.md#aseprite-review).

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
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
```

At each resolution, select players with the mouse on the court and roster buttons and with the **1–5** shortcuts. Give each player a distinct shoe colorway using their menu, then revisit all five to confirm their choices remain independent. Change skin, hair, build, and socks on a double-digit starter and inspect Ready, Moving, and Shot. Check the home jersey colors, digits, ball, and selection marker across the floor and the inset. Reset one starter and confirm the other starters keep their edits.
