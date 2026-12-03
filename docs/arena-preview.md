# Arena and match HUD preview

Open `res://scenes/previews/arena.tscn` to see a frozen player possession with ten player prototypes, a score and possession strip, and representative coaching controls. The controls are visual samples. The preview uses its own fixture and has no dependency on gameplay events or imported art. The playable match continues to use the live court and placeholders while production artwork goes through human review.

See the [living art style sheet](art-style.md) for the current arena and player conventions. The fixture here preserves the original half-court study colors and grid.

## Coordinates and layers

The live half-court remains in court-local space from `(40, 40)` (near basket baseline, left corner) to `(740, 580)` (midcourt, right sideline). The prototype maps it with `preview = (98, 134) + (live - (40, 40)) * 0.84`, snapping both axes to the nearest two-pixel step at the 1152 × 648 design size. The rim at `(390, 95)` maps to `(392, 180)`, and the half-court center at `(390, 580)` maps to `(392, 588)`. The live starting coordinates place the player's planted-foot anchor, including the home point guard at `(392, 512)` in the preview. The illustrated seats and HUD have no court coordinates or collision.

| Layer, back to front | Visual rule |
| --- | --- |
| Stands and perimeter | Low-light blue-gray seating with muted crowd pixels. Warm aisle lamps are confined to the edge of the hardwood. |
| Hardwood and key | Staggered maple seams and a deeper key give the floor consistent texture. Stepped side-light bands sit under the linework. |
| Court markings | Pale boundaries, key and arcs stay continuous across the wood. The cream backboard and dark coral rim are drawn above the marks. |
| Players and shadows | Figures use two display pixels per native pixel on a 16 × 18 cell. The cell's planted-foot anchor is `(8, 15)`. Ink outlines and cream numbers separate blue home kits and red away kits from both floor shades. |
| Ball and possession | A dark seam and outline separate the orange ball from the warm floor. Gold foot brackets belong to the holder. The scoreboard pairs a gold indicator with the explicit team in possession. |
| Broadcast HUD | Score and possession sit above the court, and the hand, costs, roles and actions sit outside the player area. The selected play uses a blue border and side marker. |

## Review and Windows export

From the repository root in Git Bash, point `GODOT_BIN` to the pinned Godot 4.5.1 console executable and `PYTHON_BIN` to Python 3. Use the matching Windows export template.

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
"$GODOT_BIN" --path . res://scenes/previews/arena.tscn
"$GODOT_BIN" --path . res://scenes/previews/arena.tscn --resolution 960x540
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
./build/windows/basketball-playbook.exe --headless --quit-after 5
```

Close each preview before opening the next one. At each size, check that the score and possession are readable, both teams' jersey numbers and the orange ball can be found at a glance, and the court boundary, key and arcs stay visible. Confirm that all five card labels and costs, both roles, and the two actions fit the coaching rail. At 960 × 540 the project scales the design by 5/6, so the smallest edges soften relative to the 2× grid at native size.
