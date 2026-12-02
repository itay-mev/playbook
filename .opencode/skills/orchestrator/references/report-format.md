# Orchestrator report format

Keep it scannable. The user reads this once, then plays the build.

## 1. Headline

One or two lines: what shipped, what is blocked, and the build path.

> 3 of 4 issues verified. Bench UI shipped (#83); heat aura is blocked on a
> failing acceptance step (#82). Build: `build/playtest/playtest-20261201-2045.exe`.

## 2. Per issue

| Issue | Branch / PR | Status | Evidence |
| --- | --- | --- | --- |
| #83 | `codex/issue-83-bench`, PR #90 | verified | 131/131 GUT, lint clean, smoke clean, substitution flow checked in a rendered run |
| #81 | — | blocked | agent could not resolve `Player` resource cycle; see log |

Then, under the table, one short paragraph per issue with only the non-obvious
facts: a design decision, a deviation from the issue, a risk the verifier
flagged. Skip restating the issue.

## 3. Integration

- Which branches were merged into the playtest build, in what order.
- Conflicts or branches left out, and why.
- The commit/branch the build actually contains. State plainly when the build
  includes unmerged PR work rather than `main`.

## 4. Blockers and follow-ups

Bullets. Each one names the issue, the failing check, and what a human must
decide. Do not bury a failure in prose.

## 5. Playtest

Absolute path to the exe or ZIP. How to launch (double-click, or the demo
builder's menu). One line on what the build is.

Then 3–5 bullets in this shape:

- **Do:** call Pick and Roll with the center, then Kick-Out Three.
  **Expect:** the roller rolls, the receiver shoots from the arc, the score
  updates after the ball lands.
  **Bug signal:** the ball teleports, the clipboard stays locked after playback,
  or the score changes twice.

Rules for the watch list:

- Tie each item to an acceptance criterion or to the code path with the most
  risk. No generic advice like "check for crashes".
- Say what a failure looks like, not just what success looks like.
- Mention where to look: which screen, which control, which quarter.
- If visual polish is subjective, phrase it as a question for the user
  ("does the aura read at 960×540?") rather than a pass/fail.
