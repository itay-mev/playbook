extends GutTest

const Run := preload("res://scripts/coaching_run.gd")
const Hand := preload("res://scripts/coaching_deck.gd")
const ALLIES := ["a", "b"]
const OPPONENTS := ["a", "x"]
const STARTERS := [
	"zone", "man", "press", "pick", "isolation", "pace",
	"reset", "weak_link", "switch_on", "three_and_d",
]


func _catalog(starters: Array = STARTERS) -> Dictionary:
	# Round-trip the fixture so numbers and lists have the JSON loader's types.
	return JSON.parse_string(JSON.stringify({
		"base_deck": starters,
		"cards": {
			"zone": {"kind": "defense", "cost": 1, "targets": []},
			"man": {"kind": "defense", "cost": 1, "targets": []},
			"press": {"kind": "defense", "cost": 1, "targets": []},
			"pick": {"kind": "offense", "cost": 1, "targets": []},
			"pop": {"kind": "offense", "cost": 1, "targets": []},
			"isolation": {"kind": "offense", "cost": 1, "targets": []},
			"pace": {"kind": "offense", "cost": 1, "targets": []},
			"reset": {"kind": "assignment", "cost": 2, "targets": [],
				"stoppage_discount": 1, "draw": 2},
			"weak_link": {"kind": "assignment", "cost": 1, "targets": ["ally", "opponent"]},
			"switch_on": {"kind": "adjustment", "cost": 2, "targets": ["ally", "ally"],
				"stoppage_discount": 1},
			"three_and_d": {"kind": "adjustment", "cost": 1, "targets": ["ally", "opponent"]},
			"paint": {"kind": "adjustment", "cost": 1, "targets": []},
		},
		"coaches": {
			"ike": {"grants": []},
			"kyro": {"grants": ["pick", "pop"]},
			"jozef": {"grants": ["paint"]},
		},
		"tendencies": {"locker_room_issues": {}, "glue": {}, "game_time": {}},
	}))


func _play(deck: Hand, id: String, targets: Array = []) -> Dictionary:
	var view := deck.snapshot()
	return deck.play(view.hand.find(id), targets, ALLIES, OPPONENTS, view.revision)


func _inventory(view: Dictionary) -> Array:
	var cards: Array = view.hand.duplicate()
	cards.append_array(view.discard)
	for id in view.remaining:
		for copy in view.remaining[id]:
			cards.append(id)
	for slot in [view.offense, view.defense]:
		if not slot.is_empty():
			cards.append(slot)
	cards.sort()
	return cards


func test_coach_grants_count_each_copy_and_tendencies_are_never_drawn() -> void:
	var catalog := _catalog()
	assert_null(Run.new(catalog, "bad_id", 12).start_match())
	for coach in ["ike", "kyro", "jozef"]:
		var run := Run.new(catalog, coach, 12)
		var expected := STARTERS.duplicate()
		expected.append_array(catalog.coaches[coach].grants)
		assert_eq(run.snapshot().cards, expected)
		assert_false(run.draft("glue"))
		assert_false(run.award("paint"))
		assert_true(run.award("glue"))
		assert_false(run.award("glue"))
		assert_true(run.draft("pick"))
		expected.append("pick")
		expected.sort()
		for i in 2:
			var view := run.start_match().snapshot()
			assert_eq(view.coach, coach)
			assert_eq(view.tendencies, ["glue"])
			assert_eq(_inventory(view), expected)
			assert_eq(view.hand.size(), 5)
			assert_eq(view.play_calls, 3)
			assert_true(view.stoppage)
		if coach == "kyro":
			assert_eq(expected.count("pick"), 3)


func test_blind_awards_are_unique_and_independent_of_matches_and_draws() -> void:
	var a := Run.new(_catalog(), "kyro", 348)
	var b := Run.new(_catalog(), "kyro", 348)
	var c := Run.new(_catalog(), "kyro", 348)
	for i in 3:
		var hand := a.start_match()
		assert_true(hand.exchange(1, hand.snapshot().revision))
		var awarded := a.award_blind()
		assert_ne(awarded, "")
		assert_eq(awarded, b.award_blind())
		assert_false(awarded in hand.snapshot().tendencies)
	assert_eq(a.award_blind(), "")
	assert_eq(b.start_match().snapshot().hand, c.start_match().snapshot().hand)


func test_checkpoint_keeps_full_seed_rewards_and_next_deal_across_json_reload() -> void:
	var catalog := _catalog()
	var run := Run.new(catalog, "kyro", 9223372036854775806)
	run.start_match()
	run.draft("paint")
	run.award_blind()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(run.to_dictionary()))
	catalog.coaches.kyro.grants.clear()
	var resumed := Run.from_dictionary(catalog, saved)
	assert_not_null(resumed)
	assert_eq(resumed.to_dictionary(), run.to_dictionary())
	assert_eq(resumed.award_blind(), run.award_blind())
	var a := run.start_match()
	var b := resumed.start_match()
	assert_eq(a.snapshot(), b.snapshot())
	assert_true(a.exchange(0, 0))
	assert_true(b.exchange(0, 0))
	assert_eq(a.snapshot(), b.snapshot())
	for field in ["format", "matches", "coach", "seed", "cards", "tendencies"]:
		var broken := saved.duplicate(true)
		broken.erase(field)
		assert_null(Run.from_dictionary(catalog, broken))
	saved.cards.append("old_play")
	assert_null(Run.from_dictionary(catalog, saved))


func test_slots_replace_separately_and_live_ball_or_basket_pause_locks_schemes() -> void:
	var deck := Run.new(_catalog(["pick", "zone", "pop", "paint", "man"]), "ike", 7).start_match()
	assert_true(_play(deck, "pick").ok)
	assert_true(_play(deck, "zone").ok)
	assert_true(_play(deck, "pop").ok)
	var view := deck.snapshot()
	assert_eq(view.offense, "pop")
	assert_eq(view.defense, "zone")
	assert_eq(view.discard, ["pick"])
	assert_eq(view.play_calls, 0)
	assert_eq(_play(deck, "man").reason, "play_calls")
	assert_true(deck.begin_possession(1))
	assert_eq(deck.snapshot().hand, view.hand)
	assert_eq(deck.snapshot().play_calls, 3)
	assert_eq(_play(deck, "man").reason, "scheme_locked")
	assert_false(deck.exchange(0, deck.snapshot().revision))
	assert_true(_play(deck, "paint").ok)
	assert_false(deck.begin_possession(1))
	assert_eq(deck.snapshot().play_calls, 2)
	assert_true(deck.begin_stoppage(1))
	assert_true(_play(deck, "man").ok)
	assert_eq(deck.snapshot().offense, "pop")
	assert_eq(deck.snapshot().defense, "man")
	assert_eq(deck.snapshot().discard, ["zone"])


func test_one_order_across_both_families_and_no_extra_refresh_on_timeout_resume() -> void:
	var deck := Run.new(_catalog(["weak_link", "switch_on", "pick", "zone", "paint"]), "ike", 2).start_match()
	assert_eq(_play(deck, "switch_on", ALLIES).cost, 1)
	assert_eq(_play(deck, "weak_link", ["a", "x"]).reason, "order_limit")
	assert_true(_play(deck, "pick").ok)
	assert_true(_play(deck, "zone").ok)
	assert_eq(deck.snapshot().play_calls, 0)
	assert_true(deck.begin_possession(1))
	assert_true(_play(deck, "weak_link", ["a", "x"]).ok)
	assert_true(_play(deck, "paint").ok)
	assert_true(deck.begin_stoppage(1))
	assert_eq(deck.snapshot().play_calls, 3)
	assert_true(_play(deck, "weak_link", ["a", "x"]).ok)
	assert_false(deck.begin_stoppage(2))
	assert_true(deck.resume())
	assert_false(deck.resume())
	assert_false(deck.begin_stoppage(1))
	assert_eq(deck.snapshot().play_calls, 2)
	assert_true(deck.begin_possession(2))
	assert_eq(deck.snapshot().play_calls, 3)


func test_stale_duplicate_or_ineligible_targets_never_spend() -> void:
	var deck := Run.new(_catalog(["switch_on", "three_and_d", "weak_link"]), "ike", 42).start_match()
	deck.begin_possession(1)
	var before := deck.snapshot()
	var index: int = before.hand.find("switch_on")
	for targets in [[], ["a"], ["a", "a"], ["a", "x"], ["absent", "b"], ["a", "b", "x"]]:
		assert_false(deck.play(index, targets, ALLIES, OPPONENTS, before.revision).ok)
	assert_true(deck.preview(index, ALLIES, ALLIES, OPPONENTS).ok)
	assert_false(deck.play(index, ALLIES, ["b"], OPPONENTS, before.revision).ok)
	assert_false(deck.play(-1, [], ALLIES, OPPONENTS, before.revision).ok)
	assert_eq(deck.snapshot(), before)
	var order := deck.play(index, ALLIES, ALLIES, OPPONENTS, before.revision)
	assert_eq(order.id, "switch_on")
	assert_eq(order.cost, 2)
	assert_eq(order.targets, ALLIES)
	assert_eq(deck.play(index, ALLIES, ALLIES, OPPONENTS, before.revision).reason, "stale")
	assert_true(_play(deck, "three_and_d", ["a", "a"]).ok, "IDs are side-specific")
	assert_eq(_play(deck, "weak_link", ["a", "x"]).reason, "play_calls")
	assert_eq(deck.snapshot().play_calls, 0)


func test_exchanges_recycle_without_exposing_the_draw_order_or_mutating_snapshots() -> void:
	var run := Run.new(_catalog(), "ike", 117)
	var deck := run.start_match()
	var expected := STARTERS.duplicate()
	expected.sort()
	for stop in 4:
		var before := deck.snapshot()
		assert_eq(before.hand.size(), 5)
		assert_eq(before.exchanges_left, 3)
		for i in 3:
			var previous := deck.snapshot()
			assert_true(deck.exchange(i, previous.revision))
			assert_false(deck.exchange(i, previous.revision))
			var view := deck.snapshot()
			assert_eq(view.discard.back(), previous.hand[i])
			assert_ne(view.hand[i], previous.hand[i])
			assert_eq(view.exchanges_left, 2 - i)
			assert_eq(view.play_calls, 3)
			assert_eq(_inventory(view), expected)
			assert_eq(view.remaining.keys(), _sorted(view.remaining.keys()))
			view.remaining.clear()
			view.hand.clear()
			view.discard.clear()
			assert_eq(_inventory(deck.snapshot()), expected)
		assert_false(deck.exchange(0, deck.snapshot().revision))
		deck.begin_possession(stop + 1)
		deck.begin_stoppage(stop + 1)


func _sorted(list: Array) -> Array:
	list.sort()
	return list


func test_depleted_draw_never_exchanges_a_card_for_itself() -> void:
	var deck := Run.new(_catalog(["reset"]), "ike", 1).start_match()
	assert_false(deck.exchange(0, 0))
	assert_eq(deck.snapshot().exchanges_left, 3)
	assert_eq(_play(deck, "reset").cost, 1)
	assert_eq(deck.snapshot().hand, [])
	assert_eq(deck.snapshot().discard, ["reset"])
	assert_true(deck.begin_possession(1))
	assert_eq(deck.snapshot().hand, [])
	assert_true(deck.begin_stoppage(1))
	assert_eq(deck.snapshot().hand, ["reset"])


func test_reset_draws_until_ten_and_stoppages_never_shrink_the_hand() -> void:
	var cards: Array[String] = []
	for i in 14:
		cards.append("reset")
	var deck := Run.new(_catalog(cards), "ike", 42).start_match()
	for i in 8:
		deck.begin_possession(i + 1)
		assert_eq(_play(deck, "reset").cost, 2)
		assert_eq(deck.snapshot().hand.size(), mini(6 + i, 10))
		assert_eq(_inventory(deck.snapshot()), cards)
		deck.begin_stoppage(i + 1)
		assert_eq(deck.snapshot().hand.size(), mini(6 + i, 10))
		assert_eq(_inventory(deck.snapshot()), cards)


func test_bad_hand_stays_playable_without_redrawing_until_a_stoppage() -> void:
	var deck := Run.new(_catalog(["pick", "zone", "pace", "press", "man", "pop"]), "ike", 6).start_match()
	var hand: Array = deck.snapshot().hand
	for trip in range(1, 5):
		assert_true(deck.begin_possession(trip))
		for id in hand:
			assert_eq(_play(deck, id).reason, "scheme_locked")
		assert_eq(deck.snapshot().hand, hand)


func test_only_a_full_stoppage_refills_to_five_and_restores_exchanges() -> void:
	var cards: Array[String] = []
	for i in 10:
		cards.append("paint")
	var deck := Run.new(_catalog(cards), "ike", 2).start_match()
	deck.begin_possession(1)
	for i in 3:
		assert_true(_play(deck, "paint").ok)
	assert_eq(deck.snapshot().hand.size(), 2)
	assert_eq(deck.snapshot().play_calls, 0)
	assert_true(deck.begin_possession(2))
	assert_eq(deck.snapshot().hand.size(), 2)
	assert_true(deck.begin_stoppage(1))
	assert_eq(deck.snapshot().hand.size(), 5)
	assert_eq(deck.snapshot().exchanges_left, 3)
	assert_true(deck.exchange(0, deck.snapshot().revision))
	assert_true(_play(deck, "paint").ok)
	assert_false(deck.begin_stoppage(1))
	assert_eq(deck.snapshot().hand.size(), 4)
	assert_eq(deck.snapshot().exchanges_left, 2)
	assert_false(deck.snapshot().order_available)
	assert_eq(deck.snapshot().play_calls, 2)
	assert_eq(_inventory(deck.snapshot()), cards)


func test_same_seeds_replay_each_coach_and_distinct_seeds_vary_the_deal() -> void:
	var catalog := _catalog()
	for coach in catalog.coaches:
		var openings := {}
		for n in 32:
			var first := Run.new(catalog, coach, n).start_match()
			var second := Run.new(catalog, coach, n).start_match()
			var opening := first.snapshot()
			openings[str(opening.hand)] = true
			assert_eq(opening, second.snapshot())
			assert_true(first.exchange(1, 0))
			assert_true(second.exchange(1, 0))
			assert_eq(first.snapshot(), second.snapshot())
		assert_gt(openings.size(), 1)
		print("Coaching deck ", coach, " openings across 32 seeds: ", openings.size())
