extends GutTest

const Pity = preload("res://scripts/free_agent_pity.gd")


func test_easy_win_uses_seeded_fifty_percent_roll() -> void:
	var pity = Pity.new()
	var succeeds := _rng_with_value(0.25)
	var fails := _rng_with_value(0.75)
	assert_true(pity.should_show_offer("easy", true, 0, succeeds))
	assert_false(pity.should_show_offer("easy", true, 1, fails))
	assert_true(pity.has_shown_offer(0))
	assert_false(pity.has_shown_offer(1))


func test_first_hard_win_is_guaranteed_after_no_prior_offer() -> void:
	var pity = Pity.new()
	var rng := _rng_with_value(0.99)
	assert_true(pity.should_show_offer("hard", true, 0, rng))
	assert_true(pity.has_shown_offer(0))


func test_hard_win_rolls_normally_after_an_offer_was_shown() -> void:
	var pity = Pity.new()
	var succeeds := _rng_with_value(0.25)
	assert_true(pity.should_show_offer("easy", true, 0, succeeds))
	var fails := _rng_with_value(0.75)
	assert_false(pity.should_show_offer("hard", true, 0, fails))
	var succeeds_again := _rng_with_value(0.25)
	assert_true(pity.should_show_offer("hard", true, 0, succeeds_again))


func test_losses_do_not_roll_or_mark_act_as_seen() -> void:
	var pity = Pity.new()
	var rng := _rng_with_value(0.0)
	assert_false(pity.should_show_offer("easy", false, 0, rng))
	assert_false(pity.should_show_offer("hard", false, 0, rng))
	assert_false(pity.has_shown_offer(0))
	assert_true(pity.should_show_offer("hard", true, 0, _rng_with_value(0.99)))


func test_skipped_offer_state_survives_serialization_and_resets_by_act() -> void:
	var pity = Pity.new()
	assert_true(pity.should_show_offer("easy", true, 1, _rng_with_value(0.1)))
	var restored = Pity.new()
	assert_eq(restored.from_array(pity.to_array()), OK)
	assert_true(restored.has_shown_offer(1))
	assert_false(restored.should_show_offer("hard", true, 1, _rng_with_value(0.99)))
	assert_true(restored.should_show_offer("hard", true, 2, _rng_with_value(0.99)))


func test_invalid_persisted_state_does_not_replace_current_state() -> void:
	var pity = Pity.new()
	assert_true(pity.should_show_offer("hard", true, 0, _rng_with_value(0.9)))
	assert_eq(pity.from_array([0, 0]), ERR_INVALID_DATA)
	assert_eq(pity.from_array([1.5]), ERR_INVALID_DATA)
	assert_true(pity.has_shown_offer(0))


func test_json_roundtrip_restores_integer_act_values() -> void:
	var pity = Pity.new()
	assert_true(pity.should_show_offer("easy", true, 2, _rng_with_value(0.1)))
	var parsed: Variant = JSON.parse_string(JSON.stringify(pity.to_array()))
	var restored = Pity.new()
	assert_eq(restored.from_array(parsed), OK)
	assert_true(restored.has_shown_offer(2))


func _rng_with_value(value: float) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	# Find a seed whose first roll lands on the requested side of the threshold.
	for seed_value: int in 10000:
		rng.seed = seed_value
		if (rng.randf() < 0.5) == (value < 0.5):
			rng.seed = seed_value
			return rng
	return rng
