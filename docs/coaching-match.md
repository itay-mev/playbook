# Run a coaching match

This preview connects the [coaching catalog](coaching-rules.md), [hand](coaching-deck.md), [orders](coaching-effects.md) and [autonomous basketball](autonomous-match.md). It does not write a campaign slot. The existing campaign still owns its usual clipboard, replay, clock and legacy coach powers.

## Try a seeded game

After a project import, run the coaching match tests from the repository root.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/gut/test_coaching_match.gd -gexit
```

The tests exercise the real JSON, all five coaches, distinct first reads for each scheme, both sides of the ball and the difference between a live order and the possession it affects. Use the same seed and run progression to compare the effect of one command.

```gdscript
const Floor := preload("res://scripts/possession_floor.gd")
const Catalog := preload("res://scripts/coaching_catalog.gd")
const Run := preload("res://scripts/coaching_run.gd")
const Match := preload("res://scripts/coaching_match.gd")

func opening() -> void:
	var data := Catalog.read()
	var run := Run.new(data, "kyro_austin", 361)
	var draft := CampaignRun.new(null, 361)
	draft.begin_draft()
	for i in draft.draft_candidates.size():
		draft.choose_draft_candidate(0)
	var game := Match.exhibition(draft, 361)
	var coach := Match.new(game, data, run, 361)
	var hand := coach.hand()
	var pick := hand.hand.find("pick_and_pop")
	if pick >= 0:
		coach.play(pick, [], hand.revision)
	coach.continue_play(coach.revision)
	var events := coach.resolve_trip(coach.revision)
	print(events.size(), " events. Next state ", Match.Phase.keys()[coach.phase])
```

The exhibition uses your draft and a second seeded campaign draft for the opponent. Both starting fives have positional abilities, stats, skills and traits. Only the home team has substitutions. Custom fixtures must disable automatic opponent resolution. The controller supplies both teams. Supply a second Run to give the away team its own hand. Leaving it out uses the basic away game plan. Opponent coaching changes are later work.

## Timing and ownership

- The controller exposes a single revision. Use that token for a play, exchange, timeout, substitution, Continue or resolution. A stale token cannot spend a card or resolve a trip twice. A cancelled preview changes nothing.
- Setup, intermission and timeout permit scheme changes and exchanges. Use `preview` and `play` with a zero-based index and the ordered list of active player IDs. In a live trip, the policy for that trip is already fixed. The queue updates only at the following boundary. No second screen read consumes another card.
- Continue starts a trip. The caller can accept live orders before calling `resolve_trip`. Resolve once, play the ordered event list, then inspect the phase. On a miss or turnover the next trip starts automatically. A made field goal on either end pauses. Free throws stay in their foul sequence. A period break or terminal buzzer takes priority. An empty batch means no progress, so the caller must stop and check the token and lineup.
- A timeout requested during a committed trip opens at the next boundary. A basket timeout opens immediately. The next intermission supersedes a pending timeout without charging the new quarter. Substitute only in the timeout or intermission window. Each team's last offensive possession of quarter four can trigger Game Time.
- A rebound or miss updates coach streaks before a retained second chance. The renderer never applies those events again. Use `last_screen.reads` for actual decision snapshots on a full floor. The shorter-lineup fallback has no ten-player snapshot.

## Basketball scope

The default, Pick and Roll and Pick and Pop use the high screen. The six other offensive schemes start directly in spacing, without inventing a pick or applying a screen bonus. Isolation clears one side, Space and Pace widens both wings, Princeton presents a high post and cutter, Motion exchanges spots, Read and React rotates off the ball and Dribble-Drive attacks a gap. The reads, passes, fouls and shots share the same resolver. These are opening patterns, not complete system playbooks.

Five zone shapes shift toward the ball. Man coverage changes the cushion and route around the pick. Four presses represent pressure at the first half-court read. Full backcourt pursuit, continuous motion, box-outs, outlets and opponent counters still need their own reviews. A team with fewer than five eligible players uses the existing one-on-one fallback.

At the first read after a pick, each point of temporary screener Strength adds 0.1 feet to the on-ball defender’s gap. Temporary defender Strength counters this, capped at 1.5 feet in either direction. This is a prototype contact rule. The handler’s Speed with Ball influences driving, without changing the animation clock. Both active lineups rest at quarter breaks. The existing Rim Protector ability can subtract one from the points awarded on a made shot. Count the attempt by release position.

The mismatch distance, pressure distances, spacing coordinates and Off the Dribble preference weight are prototype choices. Revisit them using attempts, makes, turnovers and defensive concessions separately. A selected matchup never forces a finish. Do not use a successful automated test as human readability approval.
