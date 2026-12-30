# Basketball Playbook

**Play on Windows** with [Playbook.cmd](Playbook.cmd) from a checkout. It builds the new desktop game at `build/sprint/desktop/Playbook.exe`. The first build uses Node.js 22.12 or newer and the .NET 9 SDK. The published EXE runs on Windows x64 with the Microsoft WebView2 runtime. No server or browser tab is needed. See the [engine notes](engine/README.md) for the offline HTML option and controls.

Select a profile at the top left. Choose **Start** for a campaign or Quick Game. A new profile starts with Ike Joel. Win games and tournaments to qualify for coaches, cards, player archetypes and alternate decks. Visit **Compendium** to see your collection and career records.

Click cards to inspect them, drag to play, and use Roster to make substitutions. Enter begins the opening jump or continues a timeout. T calls a timeout, Space pauses manually, and F11 toggles fullscreen in the desktop app.

## Custom engine checks

From `engine/`, run `npm ci` and `npm test` for campaign, tactical, opponent and movement checks. On Windows with Microsoft Edge installed, `npm run test:ui` builds the offline game and checks it in a temporary browser profile. Screenshots go to `build/sprint/`. GitHub Actions also verifies that the Windows executable publishes.

## Legacy Godot game

A solo basketball roguelike deckbuilder. Your deck is your playbook, and you coach persistent players through a game decided on the scoreboard. The [design](docs/design.md) describes the alpha and later milestones.

### Legacy debug cheats

Cheats are enabled by default, including in release exports. During a full-court
match, wait until you can call a play, then use the top-row number keys.
**Campaign results save normally.** Use a separate slot for testing.

| Shortcut | Effect |
| --- | --- |
| Ctrl + Shift + 1 | Win immediately. Continue through the usual rewards or tournament results. |
| Ctrl + Shift + 2 | Lose immediately. Test the loss or elimination flow. |
| Ctrl + Shift + 3 | End the current period at the current score. At the final buzzer, a tie starts overtime. |
| Ctrl + Shift + 4 | Tie the score and jump to the break before overtime. In overtime, advance to another overtime. |

Win and loss preserve an existing lead for the chosen winner or put that team
one point ahead. Skipped plays add no individual scoring stats.

To disable shortcuts for a build, set `playbook/cheats_enabled=false` under
`[debug]` in [project.godot](project.godot) before exporting. Set it back to
`true` to enable them again. Restart the game after changing the setting.

### Legacy development

Start with [Agent onboarding](docs/onboarding.md) for the repository map,
ticket workflow, local setup, validation, and Windows build instructions.

Use **Godot 4.5.1 stable**, standard edition, verified as `4.5.1.stable.official.f62fdbde1`. The project vendors [GUT 9.5.0](https://github.com/bitwes/Gut/releases/tag/v9.5.0) under `addons/gut`.

Install [the matching Godot editor](https://godotengine.org/download/archive/4.5.1-stable/), Bash, and Python 3. Open `project.godot` in the editor, or run the checks from the repository root.

To use the GUT editor panel, enable the GUT plugin under Project Settings → Plugins.

```bash
bash ci/run-tests.sh
bash ci/lint.sh
```

On Windows, run the commands from Git Bash. If needed, set `GODOT_BIN` to the absolute path of the Godot console executable and `PYTHON_BIN=python`. The runner writes the JUnit report and Godot stderr logs under `build/ci/`.

```bash
godot --headless --path . --quit-after 5
```

To export locally, install the 4.5.1 stable export templates and use the committed Windows Desktop preset.

```bash
mkdir -p build/windows
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
```
