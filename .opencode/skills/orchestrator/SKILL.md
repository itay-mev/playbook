---
name: Orchestrator
description: Fan out GitHub issues to DeepSeek V4.1 Flash subagents, verify their work, report findings, and hand over a playable Windows build with a focused watch list. Use when the user names one or more issues (or a goal spanning issues) and wants parallel delivery plus a playtest build.
---

# Orchestrator

The user starts by invoking this skill and plainly stating the target, for
example "issues 83 and 81" or "get the bench plus the heat aura done". Treat
that statement as the whole brief. Do not ask for a spec unless it is genuinely
ambiguous; resolve ambiguity by reading the issues first.

## Non-negotiables

- Every subagent runs `opencode/deepseek-v4.1-flash-free`.
- 3–5 agents maximum in flight. One ticket, branch, and worktree per issue.
- Agents never touch `main`, never merge, never push to a branch they do not own.
- Only the human merges. Your integration worktree is local and disposable.
- Run one game instance at a time. Two Godot play sessions at once is a bug.
- Record real command output. Never claim a check you did not run.
- Art production stays human-gated. No agent invents sprites or assets.

## Environment (this checkout)

Read `docs/local-environment.md` first if any command fails. Short version:

```bash
export GODOT_BIN=/d/Playbook/.tools/godot/Godot_v4.5.1-stable_win64_console.exe
export PYTHON_BIN=python
export GH_CONFIG_DIR='D:\Playbook\.tools\gh-config'
export PATH="/d/Playbook/.tools/gh/bin:$PATH"
```

- Bash: `C:\Program Files\Git\bin\bash.exe`. `python3` is a broken Store alias.
- Git ownership is mismatched: prefix git with
  `-c safe.directory=D:/Playbook` (and the same for worktree paths).
- `gh` is authenticated as `itay-mev` only when `GH_CONFIG_DIR` is set.
- Godot is a portable install (`._sc_`): export templates live in
  `.tools/godot/editor_data`, so `--export-release "Windows Desktop"` works.
- The Godot MCP server is configured. Editor tools need Godot open with the
  plugin enabled; runtime tools also need `GODOT_MCP_AUTOLOADS=1` in the
  editor's environment. Headless CLI checks never need MCP.

## Phase 1 — Read before dispatching

1. Fetch each target issue in full (`gh issue view N --json ...` or the API).
2. Note dependencies. If an issue depends on an unmerged ticket, either pull
   that dependency into this run or defer the dependent issue and say why.
3. Check `git status` and `git log --oneline -5` on `main`; confirm the baseline
   is green (`bash ci/run-tests.sh`) before fan-out. Record the commit.
4. Read the code and tests each issue touches. A one-paragraph architecture
   note per issue sharpens the agent brief and prevents scope drift.

## Phase 2 — Choose independent or team

Default to **independent**: one agent per issue, each in its own worktree.
Use **team mode** only when one of these is true:

- Two issues edit the same files and would conflict constantly.
- One issue is a hard prerequisite for another (build the foundation first,
  then fan out).
- An issue is too large for one agent (split by file boundary, not by vibe).

In team mode, write the interface contract first (which functions/resources
change, and who owns them) and put it in every agent brief. Cap the team at 3.
Add one verifier agent that reviews the combined branch.

## Phase 3 — Spawn

Create one worktree per issue:

```bash
git -c safe.directory=D:/Playbook worktree add \
  -b codex/issue-<n>-<slug> \
  D:/Playbook/.tools/worktrees/issue-<n>-<slug> origin/main
```

Then spawn one `general` subagent per issue using the brief template in
`references/briefs.md`. Pass the issue number, worktree path, branch, the
architecture notes, the acceptance criteria, and the exact verification
commands. Spawn all independent agents in the same turn so they run in
parallel.

Do not poll. The harness returns a `<background-result>` when an agent goes
idle. While agents run, do only work that does not depend on them: draft the
report skeleton, pre-read the playtest risks, or stage the build script.

## Phase 4 — Verify

When an implementer reports done:

1. Read its evidence, not just its summary. Confirm the branch exists and has
   commits, and that the diff matches the issue scope.
2. Spawn a **fresh** `verifier` subagent (new session, no implementer context)
   on the same worktree or a clean checkout of the branch. It reruns
   `bash ci/run-tests.sh`, `bash ci/lint.sh`, the smoke check, and the issue's
   own acceptance steps, then posts results.
3. If verification fails, send the failures back to the same implementer
   session with the verifier's output. Two fix rounds maximum, then escalate
   to the user with the blocker. Do not silently absorb a failure.

## Phase 5 — Integrate and build

Once at least one branch verifies:

```bash
git -c safe.directory=D:/Playbook worktree add \
  D:/Playbook/.tools/worktrees/playtest-<timestamp> -b playtest/<timestamp> origin/main
```

Merge verified branches in dependency order. On conflict, abort that merge,
leave the branch out, and note it in the report; never force a resolution that
changes behavior. Rerun the full suite in the integration worktree, then export:

```powershell
$env:GODOT_BIN = 'D:\Playbook\.tools\godot\Godot_v4.5.1-stable_win64_console.exe'
powershell -ExecutionPolicy Bypass -File .tools\windows-demo-builder\Build-PlaybookDemo.ps1 `
  -RepoRoot D:\Playbook\.tools\worktrees\playtest-<timestamp> `
  -OutputRoot D:\Playbook\build\playtest\<timestamp>
```

Pass `-OutputRoot` so the ZIP lands in the main checkout instead of inside the
disposable worktree, and set `GODOT_BIN` because a worktree has no `.tools/`.
The builder verifies the export, smoke-launches each packaged scene, and prints
the ZIP and exe paths. Fall back to a direct
`--export-release "Windows Desktop"` from PowerShell if it rejects the worktree.
Never commit `build/`.

## Phase 6 — Report

Follow `references/report-format.md`. Lead with the outcome, then per-issue
status with evidence, then blockers and deliberate deviations. End with:

1. **Playtest build** — absolute path to the exe or ZIP, and which branch/commit
   it contains (including "unmerged PR work" if you merged branches locally).
2. **What to look for** — 3–5 concrete checks tied to the tickets and their risk
   areas, each phrased as action → expected → likely-bug signal.

Keep the playtest section short. The user wants to launch the build, not read a
manual.

## Phase 7 — Stable release (on request only)

`stable` marks what players run, so never move it unprompted. When the user asks
to cut or refresh a stable build, do it after the verified merges are on `main`:

```bash
gh workflow run sync-stable.yml -f source=main
gh run list --workflow "Sync stable" --limit 1   # newest run id
gh run watch <run-id> --exit-status
git fetch origin
git rev-parse origin/stable origin/main
```

The two revisions must match. The job is fast-forward only: if it fails because
`stable` holds commits `main` lacks, stop and ask the user before re-running
with `-f force=true`. It waits up to ten minutes for the source commit's checks
to be green and fails rather than moving `stable` onto an unverified commit, so
a red sync usually means CI is still running — re-run it, do not force it. One
push can never work: `GITHUB_TOKEN` may not rewrite workflow files, so forcing
`stable` back onto an old commit whose workflow files differ from `main` is
rejected. Leave tagging the release to the human; the workflow never tags.

## Failure handling

- Godot missing or version mismatch: stop, report, do not dispatch agents that
  cannot validate.
- One agent fails: keep other agents running, report the failure with its logs.
- Merge conflict: drop that branch from the integration build, report it.
- `stable` sync refuses to move because it holds commits `main` lacks: stop and
  ask the user. Never re-run with `force=true` on your own.
- Everything green but the build will not package: say so explicitly and hand
  over the source-run command instead (`godot --path .`) with the same watch
  list.
