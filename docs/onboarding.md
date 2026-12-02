# Agent onboarding

Start here from any fresh checkout. Use commands from the repository root unless
the step says otherwise.

[Ticket](#1-establish-the-ticket) · [Setup](#2-set-up-the-tools) ·
[Development](#3-find-and-change-the-relevant-code) ·
[Validation](#4-validate-the-change) · [Windows build](#5-cook-a-windows-release-build) ·
[PR handoff](#6-hand-off-the-ticket)

## 1. Establish the ticket

1. Read [AGENTS.md](../AGENTS.md) for repository rules and [the design](design.md)
   for the alpha boundary. The alpha tests whether calling plays is fun.
2. Check the branch and working tree with `git status --short --branch`. Preserve
   existing work. Identify the scoped GitHub issue and agree on observable
   acceptance criteria before editing. Use one ticket branch and worktree, and
   reuse the assigned checkout if it already matches. The
   [agent ticket template](../.github/ISSUE_TEMPLATE/agent-ticket.md) gives the
   expected scope and verification fields.
3. Read the existing implementation and nearby GUT tests for the affected flow.
   Keep changes within the issue. If an essential prerequisite is unavailable,
   record the blocker and which checks it prevents.

## 2. Set up the tools

Install the standard Godot editor version pinned in the [README](../README.md),
Bash, and Python 3. Use Git Bash on Windows. Set `GODOT_BIN` if the editor is
outside PATH. On Windows, point it to the console executable. Set `PYTHON_BIN`
if your interpreter command differs from `python3`.

```bash
# Example overrides for Git Bash. Substitute your actual paths or commands.
# export GODOT_BIN="/c/Tools/Godot/Godot_v4.5.1-stable_win64_console.exe"
# export PYTHON_BIN=python
"${GODOT_BIN:-godot}" --version
"${PYTHON_BIN:-python3}" --version
"${GODOT_BIN:-godot}" --headless --path . --import
```

Compare the full Godot version string with the README. Open
[`project.godot`](../project.godot) in the matching editor or run
`"${GODOT_BIN:-godot}" --path .` to play. Close the running game before
starting another instance or running the commands below.

## 3. Find and change the relevant code

| Location | Start here for |
| --- | --- |
| [project.godot](../project.godot) and [scenes/home.tscn](../scenes/home.tscn) | Project settings and the startup scene |
| [scripts/](../scripts/) and [scenes/](../scenes/) | Game logic and scene wiring |
| [resources/](../resources/) | Game data and tuning |
| [tests/gut/](../tests/gut/) | Existing behavior and GUT regression coverage |
| [docs/](./) | Design details for match flow, replay, camera, and art |
| [ci/](../ci/) and [.github/workflows/](../.github/workflows/) | Local checks and GitHub Actions |

Keep pure game logic in `RefCounted` classes under `scripts/`. Use typed
GDScript where practical, tabs, `snake_case` for functions and variables, and
`PascalCase` for named classes. Use GUT for tests. Follow the art approval rules
in AGENTS.md. Include relevant `.uid` and resource `.import` files in the diff.
Keep generated `.godot/` and `build/` content out of Git.

## 4. Validate the change

Run these in order. The first command imports resources, runs GUT, verifies
that the JUnit report contains executed tests and no failures, and runs the
headless smoke check. Lint needs the import from the first command.

```bash
bash ci/run-tests.sh
bash ci/lint.sh
"${GODOT_BIN:-godot}" --headless --path . --quit-after 5
git diff --check
```

Review `build/ci/gut.xml` and the stderr logs in `build/ci/`. Run the issue's
verification steps too. For a change to the coaching flow, start at the home
scene, enter a match, call a play, and check the behavior named in the issue.
Record the commands, results, and any failed or blocked checks in the PR.

## 5. Cook a Windows release build

Install the export templates matching the pinned Godot version through
**Editor → Manage Export Templates**. The committed
[Windows Desktop preset](../export_presets.cfg) produces an x86-64 executable
with the game pack embedded.

```bash
mkdir -p build/windows
"${GODOT_BIN:-godot}" --headless --path . --import
"${GODOT_BIN:-godot}" --headless --path . --export-release "Windows Desktop" build/windows/basketball-playbook.exe
test -s build/windows/basketball-playbook.exe
```

Check the export command's exit status and output as well as the file size.
If a template is missing, install it for the same Godot installation used to
export. On Windows, run a packaged startup check.

```bash
./build/windows/basketball-playbook.exe --headless --quit-after 5
```

For visual verification, launch the executable normally and confirm it reaches
the home screen. Repeat the affected flow in the export if the issue involves
packaged behavior. GitHub Actions also publishes the
`basketball-playbook-windows` artifact on successful export.

## 6. Hand off the ticket

The implementer opens a PR with the issue link, a summary, an acceptance
checklist, and the verification log. A fresh verifier independently reruns
the checks and posts the results. Follow [AGENTS.md](../AGENTS.md) for fix rounds,
human merge, and post-merge integration checks.
