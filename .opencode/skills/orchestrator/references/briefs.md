# Subagent briefs

Copy, fill the `<...>` slots, and send as the subagent prompt. Include every
section. Do not summarize the issue second-hand; quote its acceptance criteria.

## Implementer brief

```text
You are implementing GitHub issue #<n> in the Playbook repo (Godot 4.5.1,
GDScript, GUT). Work only in your own worktree and branch. Do not touch main,
do not merge, do not create other branches.

Worktree: D:\Playbook\.tools\worktrees\issue-<n>-<slug>
Branch:   codex/issue-<n>-<slug>

Environment (set before any command):
  export GODOT_BIN=/d/Playbook/.tools/godot/Godot_v4.5.1-stable_win64_console.exe
  export PYTHON_BIN=python
  export GH_CONFIG_DIR='D:\Playbook\.tools\gh-config'
  export PATH="/d/Playbook/.tools/gh/bin:$PATH"
Bash is at C:\Program Files\Git\bin\bash.exe. Git needs
  -c safe.directory=<path> for the repo and worktree.

Before editing:
1. Read AGENTS.md, docs/design.md, and the docs named in the issue.
2. Read the existing implementation and nearby GUT tests for the flow.
3. Post a 3-5 line plan: files, new tests, and anything you believe is out of
   scope. Then implement.

Scope contract:
- In scope: <files/systems from the issue>.
- Out of scope: <explicit exclusions>.
- Keep pure game logic in RefCounted classes, typed GDScript, tabs, snake_case,
  PascalCase class names, GUT tests only.
- Every behavior change needs a test that fails without it.

Acceptance criteria (verbatim from the issue):
<bullet list>

Validation, run in this order and paste the real output:
  bash ci/run-tests.sh
  bash ci/lint.sh
  "$GODOT_BIN" --headless --path . --quit-after 5
  git diff --check

Then:
- Commit with a message that names the behavior, not the files.
- Push the branch and open a PR that links the issue, lists the acceptance
  checklist, and includes the verification log:
  gh pr create --title "<title>" --body-file <path> --head "<owner>:<branch>"
- Report back: PR URL, commit SHA, files changed, test counts, anything you
  deliberately did not do, and any risk the verifier should probe.
```

## Verifier brief

```text
You are the independent verifier for GitHub issue #<n>. You did not write this
code. Verify it from scratch; do not trust the implementer's summary.

PR: <url>   Branch: <branch>   Worktree: <path>

Environment: same exports as the implementer brief (GODOT_BIN, PYTHON_BIN,
GH_CONFIG_DIR, PATH, Bash path, git safe.directory override).

Steps:
1. Check out the PR head in a clean worktree.
2. Read the issue and the diff. Confirm the diff stays inside the issue scope
   and that tests actually exercise the new behavior.
3. Run and capture exact output:
   bash ci/run-tests.sh
   bash ci/lint.sh
   "$GODOT_BIN" --headless --path . --quit-after 5
   git diff --check
4. Run every issue-specific acceptance step. For UI/gameplay tickets this means
   a real rendered run, not only headless tests. One game instance at a time.
5. Post a review on the PR: APPROVE only if all checks pass and each acceptance
   criterion is demonstrably met; otherwise REQUEST_CHANGES naming the failing
   criterion and the command output.

Report back: verdict, evidence per acceptance criterion, failures with logs,
and any behavior that looks correct per tests but wrong when played.
```

## Team-mode addendum

When several agents share one issue, add this to every brief:

```text
Interface contract (do not deviate without telling the orchestrator):
- Owned files: <list>. Do not edit files owned by another agent.
- Shared API: <signatures/resources that must not change shape>.
- Integration point: <the function/scene where your work plugs in>.
Other agents are editing the same branch concurrently. Commit small and pull
before you push; on a conflict, stop and report instead of guessing.
```
