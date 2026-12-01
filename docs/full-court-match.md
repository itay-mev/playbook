# Full-court match

The live match can be launched directly with Godot 4.5.1 stable.

```bash
"$GODOT_BIN" --path . --resolution 1152x648 res://scenes/full_court_match.tscn
"$GODOT_BIN" --path . --resolution 960x540 res://scenes/full_court_match.tscn
```

The home team attacks the left hoop and the opponent attacks the right hoop. The camera trucks along the near sideline during the change of ends. Both hoops, the opening formation and the coaching HUD remain in frame at each stop. The authored play routes still use the original half-court coordinates. The match turns the routes and formations 180° for the opponent. Each player runs a staggered lane to the new formation so the two teams stay distinct as they cross midcourt. Ball height is projected separately so the same floor and camera place players' feet, shot trajectories and both rims.

The arena takes its lit maple, scarlet perimeter lines, and dark seating and apron from the [Moda Center court photos](https://www.nba.com/blazers/gallery/photos-look-2020-2021-season-court-design) and [Trail Blazers design notes](https://www.nba.com/blazers/trail-blazers-reveal-2020-21-season-court-design-smallest-park-world). The 94 × 50-foot footprint and markings follow the [NBA court diagram](https://official.nba.com/rule-no-1-court-dimensions-equipment/). The rim and ball are enlarged together for play readability. The midcourt emblem and apron identify Playbook.

## Live art and uniforms

The match uses Playbook's adopted code-drawn arena, 32 × 36 layered players, and separate ball renderer. Each player pose uses the same ground anchor at (16, 31). The jersey digits stay upright when the body turns. The [detailed-art comparison](../scenes/previews/detailed_match.tscn) still shares the player and ball renderers.

Edit `home_kit` or `away_kit` on the root of [FullCourtMatch](../scenes/full_court_match.tscn) in the Inspector. Assign a new `PlayerKit` or duplicate the default kit before editing. Code can assign either property before adding the scene to the tree. The default kit resources are [home blue](../resources/player_kits/home.tres) and [away scarlet](../resources/player_kits/away.tres). Each kit supplies the jersey shade, base, highlight, trim, and team footwear. Use a light trim color for the jersey and the Home or Away label on the scoreboard. Individual shoe choices take precedence over the kit on the shoe layer.

Set `starter_appearances` to a `StarterAppearances` instance before adding the scene to the tree to apply the user's Starting Five profiles. Edit a player's `jersey_number` (0–99) on the corresponding [court marker](../scenes/court.tscn). The player art, replay feedback, and HUD labels share that number.

Future raster art follows the [sprite cleanup and human review workflow](player-style.md#aseprite-review) before approved files enter `assets/sprites/`. The [Sideline/Overhead comparison](broadcast-camera.md) remains available as a development scene.

## Calling plays

During your possession, move the pointer onto the clipboard clamp or focus it with Tab and press Enter or Space. The clipboard slides over the floor and shows the calls you can afford and the players who can run each one. Move the pointer away to retract the hover preview, or click the clamp to hold it open. Select a diagram to see its description, cost, and make chance for a shot. Choose participants if the play has more than one eligible assignment, then select Call Play. Pass to PG appears here when available. End Possession is available even when there are no legal calls.

## Verification

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
"$GODOT_BIN" --headless --path . --quit-after 5 res://scenes/full_court_match.tscn

mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
./build/windows/basketball-playbook.exe --headless --quit-after 5
./build/windows/basketball-playbook.exe --headless --quit-after 5 res://scenes/full_court_match.tscn
./build/windows/basketball-playbook.exe --resolution 1152x648 res://scenes/full_court_match.tscn
./build/windows/basketball-playbook.exe --resolution 960x540 res://scenes/full_court_match.tscn
```

At both sizes, open the clipboard by hovering, clicking, and using the keyboard. Check diagram names, legal role choices, cost, and shot percentage. Call the opening Pick and Roll, choose the center as screener, and follow with Kick-Out Three. Watch the home three land at the left rim and the opponent attack the right rim. Check both teams' uniform colors and upright single- and double-digit numbers at tipoff. Follow the named player and ball through the pan. Check the coach controls while playback runs and the correct rebounder at the next missed shot. Play to the buzzer, confirm the final score and restart. Restart returns the camera to the left end and the home PG to the ball.
