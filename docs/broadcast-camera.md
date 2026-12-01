# Broadcast camera review

Open the standalone camera comparison from the repository root with Godot 4.5.1 stable.

```bash
"$GODOT_BIN" --path . --resolution 1152x648 res://scenes/previews/broadcast_camera.tscn
"$GODOT_BIN" --path . --resolution 960x540 res://scenes/previews/broadcast_camera.tscn
```

Use **Sideline** and **Overhead** during playback or at a paused beat. Both views share the same fixture, clock, score and ownership. **Play** starts or pauses continuous playback. **Advance beat** steps the action to its endpoint. **Restart** returns the replay to home #4 and 00–00 in the selected view. The replay shows a home pass and three at the right basket, then an away pass and miss at the left basket, followed by home #34's rebound.

The camera sits at midcourt on the near sideline and looks down at 42° from horizontal. This pitch keeps the baseline-to-baseline axis horizontal, shows separation between the near and far sideline, and leaves vertical room for shots. It is a Playbook framing choice inspired by the wide game view used for NBA coverage and FIBA's elevated midcourt placement guidance. [NBA game example](https://www.nba.com/watch/video/full-game-highlights-new-york-knicks-boston-celtics-14), [NBC Sports production overview](https://www.nbcuniversal.com/article/production-and-technology-powering-nba-nbc), [FIBA venue guide](https://www.venueguide.fiba.basketball/vanue-design).

The renderer uses a fixed 936 × 416 canvas with a 1450-unit camera distance and 0.94 center magnification. The existing replay frame fits and centers that canvas within the HUD. Player feet, markings, basket geometry and ball positions share one projection. Player sprites sort on ground depth and grow slightly nearer the camera. Equipment and the ball use camera depth at the displayed height. The rim sits 52 fixture units above the floor. The renderer adds hand and rim height to the existing ball flight sample so shots reach the hoop at the timeline's actual landing.

This preview uses code-drawn arena geometry and the replay's existing placeholder poses. After camera review, using the angle for the match is a separate decision. Review larger player sprites from #31 against the same court markings and ball visibility before adopting them together.

## Verification

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
"$GODOT_BIN" --headless --path . --quit-after 5 res://scenes/previews/broadcast_camera.tscn
```

At both window sizes, play through the change of ends, switch cameras before or during a shot, and step across the roll, both passes, both shot landings and the rebound. The roll takes home #34 from behind to in front of away #2. Check that the court clears the score and controls, and use Restart to confirm the original positions and ownership.

With the 4.5.1 stable Windows export template installed, verify the packaged match and the separately launchable preview.

```bash
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
./build/windows/basketball-playbook.exe --headless --quit-after 5
./build/windows/basketball-playbook.exe --headless --quit-after 5 res://scenes/previews/broadcast_camera.tscn
```
