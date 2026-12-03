# Local environment and agent notes

Machine-specific onboarding notes for this checkout. Loaded into every session
through `opencode.json` → `instructions`, alongside `AGENTS.md`.
Update this file when the environment or repository state changes. Keep
repository-wide rules in `AGENTS.md`; keep only machine facts and current
working state here.

Last verified: 2026-12-01 (initial onboarding session).

## Toolchain status

| Tool | Status | What to do |
| --- | --- | --- |
| Godot 4.5.1 stable | Present in the gitignored `.tools/godot/`, not on `PATH`; version verified as `4.5.1.stable.official.f62fdbde1` | `export GODOT_BIN=/d/Playbook/.tools/godot/Godot_v4.5.1-stable_win64_console.exe` |
| Bash | Git Bash at `C:\Program Files\Git\bin\bash.exe`, not on `PATH` | Call it by full path, or add `C:\Program Files\Git\bin` to `PATH` |
| Python | `python` → `C:\Python313\python.exe` works | Set `PYTHON_BIN=python` |
| `python3` | Resolves to the Windows Store alias and fails | Never rely on bare `python3` |
| `gh` CLI | `D:\Playbook\.tools\gh\bin\gh.exe` v2.106.0; authenticated as `itay-mev` (scopes: gist, read:org, repo, workflow) | Set `GH_CONFIG_DIR=D:\Playbook\.tools\gh-config` first, then use it for issues and PRs |

Do not reinstall Godot from winget or the release page: winget only offers 4.7.x,
and the checkout already keeps the pinned console build under `.tools/godot/`
(the whole `.tools/` directory is gitignored). Use that binary.

The binary is a **portable install**: `._sc_` and `editor_data/` sit beside it,
so config and export templates live in `.tools/godot/editor_data/` (including
`export_templates/4.5.1.stable/windows_release_x86_64.exe`), not in `%APPDATA%`.
Exports therefore work as-is; verified with a 97 MB `build/verify/playtest.exe`.

Windows quoting gotcha: `--export-release "Windows Desktop" <path>` passed through
`bash -lc` loses the preset's quotes and fails with
`Invalid export preset name: Windows`. Call the Godot exe directly from
PowerShell, or quote it inside the Bash script file.

Baseline verified on 2026-12-01 with this binary:

- `bash ci/run-tests.sh`: 19 scripts, 127 tests, 127 passing, 10293 asserts; JUnit
  report confirmed 127 executed tests; headless smoke check clean.
- `bash ci/lint.sh`: clean (trailing whitespace plus `--check-only` parse pass).
- Import emits one harmless warning: `Detected another project.godot at
  res://build/post-merge-64-67/source-65`, because old copied checkouts live
  under gitignored `build/`. Clean those copies if import time matters; never
  commit them.

## Git access

`git` refuses commands in `D:/Playbook` with "detected dubious ownership": the
checkout is owned by a different Windows account than the current user. Do not
commit a workaround to the repo. Use a per-command override:

```powershell
git -c safe.directory=D:/Playbook status --short --branch
```

The user has not been asked to run `git config --global --add safe.directory
D:/Playbook`; offer it rather than editing global config unasked.

## How to run validation

From the repository root, in Git Bash:

```bash
export GODOT_BIN=/d/Playbook/.tools/godot/Godot_v4.5.1-stable_win64_console.exe
export PYTHON_BIN=python
bash ci/run-tests.sh
bash ci/lint.sh
"$GODOT_BIN" --headless --path . --quit-after 5
git diff --check
```

`run-tests.sh` imports resources, runs GUT, validates `build/ci/gut.xml`, then
smoke-tests. `lint.sh` only checks trailing whitespace plus Godot script parse
checks, so it needs the import from the first command. `GODOT_BIN` must point at
the **console** executable on Windows to capture stderr.

## Repository state at onboarding

- Branch `main`, tracking `origin/main`.
- `main` is clean; the onboarding docs, Godot MCP tooling, and orchestrator skill
  landed in commit `2631ca8`.
- Validation is green on `main`; no ticket branch or worktree exists yet.
- `build/` holds prior CI output, Windows exports
  (`build/windows/basketball-playbook.exe`), packaged demo zips, and UI review
  screenshots. It is generated output: never commit it.
- No ticket branch or worktree is checked out for new work yet.

## Architecture map

| Area | Files | Notes |
| --- | --- | --- |
| Startup | `project.godot`, `scenes/home.tscn`, `scripts/home.gd` | Main scene is the home screen; settings and match entry live here |
| Rules engine | `scripts/game_state.gd` (~37 KB) | Pure logic: possessions, calls, resolution, RNG, events, opponent policy |
| Play data | `scripts/play.gd`, `scripts/player.gd`, `scripts/ability.gd`, `resources/plays/*.tres`, `resources/decks/*.tres` | Resources are the tuning surface |
| Abilities | `scripts/abilities/*.gd` | One Resource object per positional ability with an `on_play_through` hook |
| Presentation | `scripts/match_replay.gd`, `scripts/court_view.gd`, `scripts/full_court_arena.gd`, `scripts/presentation/*` | Replay timeline drives court markers, clipboard, and scoreboard |
| Live match | `scripts/full_court_match.gd` (extends `match_replay.gd`), `scenes/full_court_match.tscn` | Playable coaching flow; clipboard commits offers |
| Tests | `tests/gut/` | GUT 9.5.0 under `addons/gut`; heavy suites are `test_match_flow.gd`, `test_situational_plays.gd`, `test_full_court_match.gd` |
| Docs | `docs/possession-flow.md` | Authoritative detail for calls, events, and opponent playback; read before touching `game_state.gd` |

Quick rules reference (from `docs/possession-flow.md` and `docs/design.md`):
five plays drawn per possession, three Play Calls, four quarters with five
scheduled possessions per side per quarter, `GameState.resolve_call()` returns a
`CallOutcome` plus ordered `PossessionEvent`s, and preview and resolution share
the same legality checks. Keep new logic in `RefCounted` classes and write GUT
tests for every behavior change.

## Open issues (checked 2026-12-01)

| Issue | Title | Size | Dependency |
| --- | --- | --- | --- |
| #71 | Pause with Esc overlay and in-game Settings | not stated | Coordinate input routing with #75 |
| #80 | Campaign design: draft, 3 save slots, clipboard substitutions | L | Out of scope: stats/perks |
| #81 | 2K-style player stats (19 attributes) wired into resolution | L | None; good standalone candidate |
| #82 | Heat and exhaustion fixes plus on-court aura and bench indicator | M | Needs #83 for bench UI |
| #83 | Bench and substitutions (5 bench slots, 10-player rosters) | L | None; unblocks #82 and #84 |
| #84 | Quarter-break intermission with roster management | M | Needs #83 |

Recommended next picks if the user has no preference: #83 or #81 first, since
#83 unblocks #82 and #84. #81 should start by reading the current make-chance,
turnover, rebound, and contest math in `game_state.gd` and the ability hooks.

## Godot MCP

- Server: `mkdevkit-godot-mcp` at commit `328e15f`, unpacked to
  `.tools/godot-mcp-src/mkdevkit-godot-mcp-328e15f/` and built with
  `npm install && npm run build`. Entry point:
  `.tools/godot-mcp-src/.../server/build/index.js`. `node_modules` and the build
  output stay in `.tools/` (untracked).
- Config: `opencode.json` → `mcp.servers.godot`, `node` + entry point, port 6505.
  Tools appear under Code Mode as `tools.godot.<name>` (173 tools).
- Add-on: vendored at `addons/godot_mcp/` (MIT, 35 files) and enabled through
  `project.godot` `[editor_plugins]`; it registers three autoloads.
- **Local patch:** each bridge script gained a `_ready()` guard that calls
  `set_process(false)` unless `GODOT_MCP_AUTOLOADS` is set. Without it the game
  and exports would stat `user://` files every frame for tooling that is not
  listening. Keep this patch when updating the add-on.
- To use editor tools, open the project in Godot with the plugin enabled. For
  runtime tools (in-game scene tree, script execution, input, game screenshots),
  launch the editor with `GODOT_MCP_AUTOLOADS=1` in its environment.
- Without an editor running, tool calls return
  `Godot editor not connected` — that is expected, not a broken setup.
- `ci/run-tests.sh` stays green with the plugin enabled; the headless import
  logs `[Godot MCP] Plugin started/stopped` and may connect to the server.

## Orchestrator skill

`.opencode/skills/orchestrator/` defines the `orchestrator` skill: the user names
issues, it fans them out to `opencode/deepseek-v4.1-flash-free` `general`
subagents (3–5 max, one worktree per issue under `.tools/worktrees/`), has fresh
verifier sessions recheck each branch, merges verified branches into a local
playtest worktree, exports a Windows build, and reports with a watch list.
Supporting briefs and the report template live in its `references/` folder.

## Branches and stable releases

- `main` is the trunk. All ticket branches and merges land there.
- `stable` is the release pointer: a branch with no commits of its own, moved to
  a chosen `main` commit when a version is cut. It starts out level with `main`.
- `.github/workflows/sync-stable.yml` does the move. It is `workflow_dispatch`
  only, with two inputs: `source` (default `main`) and `force` (default `false`).
  It is fast-forward only, so a `stable` holding commits that `main` lacks fails
  loudly instead of losing them; `force=true` is the deliberate override. One
  GitHub limit applies: `GITHUB_TOKEN` may not rewrite workflow files, so a
  force push back onto an old commit whose workflow files differ from `main` is
  rejected. Force is for resetting a diverged `stable` onto a `main` commit, not
  for rolling releases backwards.
- Trigger and confirm it with `gh` (auth as in "Git access" above):

  ```powershell
  gh workflow run sync-stable.yml -f source=main
  gh run list --workflow "Sync stable" --limit 1
  gh run watch <run-id> --exit-status
  git -c safe.directory=D:/Playbook fetch origin
  git -c safe.directory=D:/Playbook rev-parse origin/stable origin/main
  ```

  The last two must match. A push made with `GITHUB_TOKEN` does not start other
  workflows, so the job does not rely on `ci.yml` running after the move: it
  waits up to ten minutes for the source commit's checks to be green and refuses
  to move otherwise. A sync that succeeds therefore points `stable` at a
  verified commit. Tagging and publishing the release is the human's call; the
  workflow does not tag.

## Workflow reminders

- One scoped issue per branch and worktree; agree on observable acceptance
  criteria before editing; stay inside the ticket's scope.
- Implementer opens a PR with summary, acceptance checklist, and real
  verification log; a fresh verifier reruns the checks.
- Run one game instance at a time.
- Art production stays human-gated; code tickets consume approved sprites from
  `assets/sprites/`.
