extends GutTest
## Possession pips (#159, Q6): circles counting the possessions remaining
## in the quarter — 5 in regulation, 3 in overtime, counting down as
## possessions are used. No "1 of 5" text anywhere.

const PossessionPips := preload("res://scripts/presentation/possession_pips.gd")


func test_remaining_counts_the_current_possession_as_still_to_play() -> void:
	assert_eq(PossessionPips.remaining_possessions(1, 5), 5)
	assert_eq(PossessionPips.remaining_possessions(2, 5), 4)
	assert_eq(PossessionPips.remaining_possessions(5, 5), 1)
	assert_eq(PossessionPips.remaining_possessions(1, 3), 3)
	assert_eq(PossessionPips.remaining_possessions(3, 3), 1)


func test_remaining_clamps_past_the_end_of_the_period() -> void:
	assert_eq(PossessionPips.remaining_possessions(6, 5), 0)
	assert_eq(PossessionPips.remaining_possessions(0, 5), 5)


func test_set_possessions_sizes_the_row_to_the_pip_count() -> void:
	var pips := PossessionPips.new()
	add_child_autofree(pips)
	pips.set_possessions(5, 5)
	assert_eq(pips.remaining, 5)
	assert_eq(pips.total, 5)
	assert_eq(pips.custom_minimum_size, Vector2(94, 14))
	pips.set_possessions(3, 3)
	assert_eq(pips.remaining, 3)
	assert_eq(pips.total, 3)
	assert_eq(pips.custom_minimum_size, Vector2(54, 14))
	pips.set_possessions(9, 5)
	assert_eq(pips.remaining, 5, "Remaining never exceeds the total.")
	pips.set_possessions(-2, 5)
	assert_eq(pips.remaining, 0, "Remaining never goes below zero.")
