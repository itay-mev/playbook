# Autonomous match preview

Use an isolated GameState for a match. The existing campaign retains its own resolver and hand. Both teams in this preview use the same driver. Each call returns one ordered batch ending with POSSESSION_STARTED for the next team or BUZZER for the final play.

```gdscript
const Floor := preload("res://scripts/possession_floor.gd")
const Driver := preload("res://scripts/autonomous_match.gd")

func play_one_trip() -> void:
	var game := AlphaMatch.start([], 342, false, [], true)
	var match_driver := Driver.new(game, 91)
	var defense := match_driver.defense(GameState.Side.OPPONENT)
	defense.set_coverage(ScreenDefense.Coverage.OVER)
	var events := match_driver.play_trip(game.roster[1], game.roster[4], true)
	for event in events:
		print(GameState.EventKind.keys()[event.kind])
```

- Keep the driver for the match. GameState owns score, quarter, foul eligibility, both lineups, exhaustion and execution randomness. The driver seeds decisions separately by possession number and side. The two teams share a possession number for a home and away pair.
- Supply optional active players for handler and screener. A different lead receives the ball from its previous holder before the screen. The ordinary system fills missing roles. Use a team's DefensivePlan to assign defenders and coverage between trips. The third argument requests corner help. Set `pop` to move the screener back outside the arc.
- A short lineup plays one-on-one with an eligible defender. A retained rebound or non-shooting foul permits another look. This fallback does not simulate five-player spacing or zones. An invalid target, identical participants, a team with no eligible players or a completed game returns an empty batch. Check for an empty batch before advancing again.
- `last_screen` holds the resolved floor and committed reads for the ten-player path. It is null after a short-lineup trip. The basketball driver automatically continues at internal recognition boundaries. Use SHOT_MADE and FREE_THROW_MADE to identify scoring events. Score pauses, live order queues and the coaching hand belong to the outer controller.
- Set `on_read` to a callback taking the moving floor and adjusting positions before each choice. Set `stat_bonus` to a pure function of player, PlayerStats.Stat and optional PlayContext. Return an additive delta for preferences and execution. Execution context is null during decisions and fatigue. The controller should retain the trip's original side while evaluating exhaustion, since the next possession may already have started. Set `shot_preference` to a relative jumper weight. Clear controller-owned callbacks when the match ends.
- Empty hands never force a turnover here. Legacy GameState still rotates its unused hands at possession boundaries. An accepted scheme needs no matching legacy card. Interceptions, fouls, free throws, boards and period changes continue to use the existing rules. Hand timing and coach energy are independent of the legacy hand.

Run the GUT suite with `bash ci/run-tests.sh`. The autonomous scenarios cover a full game with and without cards, zero calls, forced overtime, substitutions, foul trouble, real turnovers and the effect of targeted roles on subsequent reads. Full motion and rebound positioning remain separate work.
