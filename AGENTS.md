# Basketball Playbook agent guide

## Current game

Work directly on main for Playbook. Ordinary commits and pushes are authorized. Iterate on the custom engine in `engine/` and the coaching rules in `docs/coaching-rules.md`. Use a focused check of the affected behavior. Keep generated builds local. No ticket, branch, PR or merge sequence is required for this workflow.

## Historical Godot workflow

The following notes describe the previous Godot project and its ticket process. They do not govern custom engine work.

Start with [Agent onboarding](docs/onboarding.md) for the checkout, development,
validation, and Windows build steps. Use the rules below throughout the ticket.
Machine-specific tool paths, current blockers, and live repository state live in
[local environment notes](docs/local-environment.md), which `opencode.json` loads
into every session.

- Read `docs/design.md` for the game design and alpha boundary. The alpha tests whether calling plays is fun.
- Use the Godot version in `README.md`, which matches CI. Keep pure game logic in `RefCounted` classes under `scripts/` and use GUT as the only test framework.
- Write typed GDScript where practical. Use tabs, `snake_case` for functions and variables, and `PascalCase` for named classes.
- Run `bash ci/run-tests.sh` from the root. It checks the Godot version, imports resources, requires a nonempty GUT JUnit report, and runs a headless smoke check.
- Run `bash ci/lint.sh` after import. Run the game headlessly with `godot --headless --path . --quit-after 5`.
- Commit the vendored add-ons, export presets, resource `.import` metadata, and script `.uid` files. Keep the Godot cache and build outputs untracked.
- Work from one scoped GitHub Issue per branch and worktree. Agree on testable acceptance criteria before implementation. Stay within the ticket scope and avoid inventing features or assets. Keep parallel agent work to three to five agents at most. Run one game instance at a time.
- A fresh implementer session opens a PR with a summary, acceptance checklist, and test log. A fresh verifier session independently runs the required checks and posts its output. Report blocked or failed checks explicitly. Return unresolved work to the human after two to three fix rounds.
- The human merges PRs sequentially. After each merge, integration testing reruns the suite, smoke check, and affected headless flow. Every couple of merges, a fresh QA session plays the build and files prioritized findings.
- Keep art production human-gated. Code tickets consume approved production sprites from `assets/sprites/`; the placeholder ticket may use geometric player markers and jersey numbers.

## Polish workflow (default for polish tickets)

- The ticket carries its locked decisions (questionnaire answers) as comments; the implementer never guesses. For visual changes, show mockups and get human approval before building.
- One scoped issue per branch and worktree; PR with summary, acceptance checklist, and test log; Closes #NNN.
- Validation: GUT suite (`bash ci/run-tests.sh`), lint, headless `--quit-after 5`, `git diff --check`, plus an Xvfb playtest of the affected flow with screenshots.
- A fresh verifier independently test-merges onto latest main, re-runs the checks, playtests, and reports MERGE-READY with the exact head SHA (or NOT-READY with the blocker).
- Before merging, the human gets in-game snapshots and can tweak — feedback goes into the same PR branch, never a new PR and never direct to main.
- If the branch moves after verification, re-verify the new head before merging. The human merges sequentially.
