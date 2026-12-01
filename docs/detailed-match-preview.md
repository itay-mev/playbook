# Detailed match art preview

Play a standard match with the proposed higher-detail renderers. Select **Original art** in the header between calls to compare the same players and possession with the regular court, circles and ball. Clearing it returns to the proposal. The comparison control is disabled during playback so the renderer can finish the current ball movement before switching scale.

```bash
"$GODOT_BIN" --path . --resolution 1152x648 res://scenes/previews/detailed_match.tscn
"$GODOT_BIN" --path . --resolution 960x540 res://scenes/previews/detailed_match.tscn
"$GODOT_BIN" --path . --resolution 1600x900 res://scenes/previews/detailed_match.tscn
```

## Scale and palette

| Element | Regular match | Detailed preview |
| --- | --- | --- |
| Player | 40 court units across, about 31 px at 1152 × 648 | Independently drawn 32 × 36 source cell, 2 court units per source pixel. The posed silhouettes reach about 47–50 px at the reference resolution. |
| Ground anchor | Center of the circle | Fixed foot registration at source (16, 31), offset 11 court units below the match coordinates. Shadow and possession brackets share the floor registration. |
| Rim | Roughly 20 court units across | 46 court units inside the orange ring, centered on the same shot target. |
| Ball | 20 court units in diameter | 24 court units, about 52% of the inside rim diameter. The resting hand point is to the right of the chest and the ball rises to the shooting hand. |

The 18-inch inside rim, the orange ring, the light board markings and the net take their cues from the [NBA's court and equipment rules](https://official.nba.com/rule-no-1-court-dimensions-equipment/). The preview tunes their apparent sizes for the fixed overhead view. Hardwood, key paint and linework follow the live court markings and retain its baseline and player coordinates.

The preview uses six channels from the [Starting Five catalog](player-variations.md). Home uses the five starter profiles in position order. Away uses the same palette and layers in a different profile order, with its own kit and jersey numbers. To try a different profile, edit its row in `resources/player_appearance_catalog.tres` or call `set_id` on the appropriate roster's `StarterAppearances` before the preview configures its renderers. The existing roster markers still supply team and number. The prototype uses movement to pick the moving pose and the resolved shot beat to pick the shot pose. The match controller remains the source of each cue, handler, destination and outcome.

The layers are code-native prototypes for human review. Follow the [production art workflow](player-style.md#aseprite-review) before introducing approved exported art into the regular match.

## Verification

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
"$GODOT_BIN" --headless --path . --quit-after 5 res://scenes/previews/detailed_match.tscn
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
./build/windows/basketball-playbook.exe --headless --quit-after 5
./build/windows/basketball-playbook.exe --headless --quit-after 5 res://scenes/previews/detailed_match.tscn
./build/windows/basketball-playbook.exe --resolution 1152x648 res://scenes/previews/detailed_match.tscn
./build/windows/basketball-playbook.exe --resolution 960x540 res://scenes/previews/detailed_match.tscn
./build/windows/basketball-playbook.exe --resolution 1600x900 res://scenes/previews/detailed_match.tscn
```

At tipoff, check both kits and jersey numbers, then compare the original art in the same frame. Call Pick and Roll and the ensuing Kick-Out Three. Watch who carries, passes, catches and shoots, and where the ball lands. End the possession and watch the opponent attack, then watch a missed shot and rebound. Finish the match and restart. The default entry point starts the regular match.
