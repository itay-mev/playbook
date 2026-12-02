# Basketball Playbook agent guide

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
