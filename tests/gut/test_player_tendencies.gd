extends GutTest

const Action := PlayerTendencies.Action
const Look := PlayerTendencies.Look
const SAMPLES := 512


func _open_look() -> PlayerTendencies.Look:
	var look := Look.new()
	look.three_available = true
	look.midrange_available = true
	look.separation_feet = 6.0
	look.rim_path_open = true
	var corner := Player.new()
	look.eligible_receivers.append(corner)
	look.receiver_advantage[corner] = 1.0
	return look


func _guard() -> Player:
	var guard := Player.new()
	guard.stats = PlayerStats.new()
	return guard


## Resolve only selected jump shots. The same synthetic 50% base chance and a
## separate seed stream isolate legacy execution from preference and spacing.
func _made(handler: Player, three: bool, decision_seed: int) -> bool:
	var shot := Play.new()
	shot.make_chance = 0.5
	shot.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT if three else PlayerStats.Stat.MID_RANGE_SHOT
	shot.release_feet = Vector2(0, 25 if three else 16)
	var deck := Deck.new()
	deck.plays = [shot]
	var game := GameState.new([handler], deck, 1, decision_seed + SAMPLES, Deck.new(), [], false)
	var result := game.call_play(0, handler)
	if result not in [GameState.PlayResult.MAKE, GameState.PlayResult.MISS]:
		fail_test("Expected a resolved shot for decision seed %d" % decision_seed)
	return result == GameState.PlayResult.MAKE


func _sample(label: String, handler: Player, look: PlayerTendencies.Look) -> Array[int]:
	var attempts: Array[int] = []
	attempts.resize(Action.size())
	attempts.fill(0)
	var threes_made := 0
	var mids_made := 0
	for decision_seed in range(SAMPLES):
		var option := PlayerTendencies.choose(handler, look, decision_seed)
		attempts[option.action] += 1
		match option.action:
			Action.PULL_UP_THREE:
				threes_made += int(_made(handler, true, decision_seed))
			Action.MIDRANGE:
				mids_made += int(_made(handler, false, decision_seed))
			Action.PASS:
				if option.receiver != look.eligible_receivers[0]:
					fail_test("Pass went to an ineligible player")
	print("Tendencies %s n=%d three=%d made=%d mid=%d made=%d drive=%d pass=%d reset=%d" % [
		label, SAMPLES, attempts[Action.PULL_UP_THREE], threes_made, attempts[Action.MIDRANGE],
		mids_made, attempts[Action.DRIVE], attempts[Action.PASS], attempts[Action.RESET],
	])
	return attempts


func test_paired_seeds_reveal_strengths_before_shot_execution() -> void:
	var look := _open_look()
	var neutral := _sample("neutral", _guard(), look)
	var weak := _guard()
	weak.stats.three_point_shot = 30
	var poor := _sample("poor shooter", weak, look)
	var shooter := _guard()
	shooter.stats.three_point_shot = 99
	var open := _sample("shooter", shooter, look)
	assert_gt(open[Action.PULL_UP_THREE], neutral[Action.PULL_UP_THREE])
	assert_gt(neutral[Action.PULL_UP_THREE], poor[Action.PULL_UP_THREE])
	assert_gt(open[Action.DRIVE], 0)
	assert_gt(open[Action.PASS], 0)

	var driver := _guard()
	driver.stats.driving_layup = 99
	driver.stats.ball_handle = 99
	var downhill := _sample("driver", driver, look)
	assert_gt(downhill[Action.DRIVE], neutral[Action.DRIVE])

	var passer := _guard()
	passer.stats.pass_accuracy = 99
	var help := _sample("passer", passer, look)
	assert_gt(help[Action.PASS], neutral[Action.PASS])

	look.separation_feet = 0.5
	var contested := _sample("shooter closeout", shooter, look)
	assert_lt(contested[Action.PULL_UP_THREE], open[Action.PULL_UP_THREE])


func test_legal_receivers_keep_identity_and_advantage_without_reopening_a_closed_lane() -> void:
	var guard := _guard()
	var look := Look.new()
	var covered := Player.new()
	var free := Player.new()
	var bench := Player.new()
	look.eligible_receivers = [covered, free, guard, null]
	look.receiver_advantage[free] = 1.0
	look.receiver_advantage[bench] = 1.0
	var options := PlayerTendencies.preferences(guard, look)
	assert_eq(options.size(), 3)
	assert_same(options[0].receiver, covered)
	assert_same(options[1].receiver, free)
	assert_gt(options[1].weight, options[0].weight)
	assert_eq(options[2].action, Action.RESET)
	look.eligible_receivers.clear()
	assert_eq(PlayerTendencies.preferences(guard, look).size(), 1)
	assert_eq(PlayerTendencies.choose(guard, look, 42).action, Action.RESET)


func test_midrange_uses_its_own_rating() -> void:
	var look := Look.new()
	look.midrange_available = true
	var guard := _guard()
	var neutral := PlayerTendencies.preferences(guard, look)[0]
	assert_eq(neutral.action, Action.MIDRANGE)
	guard.stats.mid_range_shot = 90
	assert_gt(PlayerTendencies.preferences(guard, look)[0].weight, neutral.weight)


func test_missing_stats_match_neutral_and_previews_leave_match_randomness_untouched() -> void:
	var legacy := Player.new()
	var neutral := _guard()
	var look := _open_look()
	var game := GameState.new([legacy], Deck.new(), 1, 45)
	var before := game._rng.state
	var bare := PlayerTendencies.preferences(legacy, look)
	var explicit := PlayerTendencies.preferences(neutral, look)
	assert_eq(bare.size(), explicit.size())
	for index in range(bare.size()):
		assert_eq(bare[index].weight, explicit[index].weight)
	for decision_seed in range(32):
		var first := PlayerTendencies.choose(legacy, look, decision_seed)
		var again := PlayerTendencies.choose(legacy, look, decision_seed)
		assert_eq(first.action, again.action)
		assert_eq(first.receiver, again.receiver)
	assert_eq(game._rng.state, before)
