# Basketball Playbook

A solo basketball roguelike deckbuilder. Your deck is your playbook, and you coach persistent players through a game decided on the scoreboard. The [design](docs/design.md) describes the alpha and later milestones.

## Development

Start with [Agent onboarding](docs/onboarding.md) for the repository map,
ticket workflow, local setup, validation, and Windows build instructions.

Use **Godot 4.5.1 stable**, standard edition, verified as `4.5.1.stable.official.f62fdbde1`. CI uses `barichello/godot-ci:4.5.1`. The project vendors [GUT 9.5.0](https://github.com/bitwes/Gut/releases/tag/v9.5.0) under `addons/gut`.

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
