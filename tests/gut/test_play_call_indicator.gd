extends GutTest
## Play-call basketball indicator (issue #187, approved mockups Dec 3):
## the wedge removed is (used / total) * 360 degrees, sweeping clockwise
## from the top, so the slice is a percentage — it works for any total,
## including buffs that raise total calls.

const PlayCallIndicator := preload("res://scripts/presentation/play_call_indicator.gd")
const Match := preload("res://scenes/full_court_match.tscn")


func test_wedge_angle_is_used_over_total_times_360() -> void:
	assert_eq(PlayCallIndicator.wedge_angle_degrees(3, 3), 0.0, "A full ball loses nothing.")
	assert_eq(PlayCallIndicator.wedge_angle_degrees(2, 3), 120.0, "One of three calls used.")
	assert_eq(PlayCallIndicator.wedge_angle_degrees(4, 7), 3.0 / 7.0 * 360.0,
		"A buffed total slices by percentage, not by fixed thirds.")
	assert_eq(PlayCallIndicator.wedge_angle_degrees(0, 3), 360.0, "No calls left, whole ball gone.")
	assert_eq(PlayCallIndicator.wedge_angle_degrees(1, 1), 0.0)
	assert_eq(PlayCallIndicator.WEDGE_START_DEGREES, -90.0,
		"The wedge always starts at the top and sweeps clockwise.")


func test_used_fraction_clamps() -> void:
	assert_eq(PlayCallIndicator.used_fraction(3, 3), 0.0)
	assert_eq(PlayCallIndicator.used_fraction(0, 3), 1.0)
	assert_eq(PlayCallIndicator.used_fraction(5, 3), 0.0, "More remaining than total is still full.")
	assert_eq(PlayCallIndicator.used_fraction(0, 0), 0.0, "No total means no wedge.")


func test_exported_ball_is_loaded_with_nearest_filtering() -> void:
	var indicator := PlayCallIndicator.new()
	add_child_autofree(indicator)
	assert_not_null(indicator._ball_texture)
	assert_eq(indicator._ball_texture.resource_path, PlayCallIndicator.BALL_TEXTURE_PATH)
	assert_eq(indicator._ball_texture.get_size(), PlayCallIndicator.ART_SIZE)
	assert_eq(indicator.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)


func test_missing_export_keeps_the_indicator_usable() -> void:
	var indicator := PlayCallIndicator.new("res://assets/sprites/play_calls/missing.png")
	add_child_autofree(indicator)
	indicator.size = Vector2(100, 100)
	assert_null(indicator._ball_texture)
	for remaining in range(5, -1, -1):
		indicator.set_calls(remaining, 5)
		await get_tree().process_frame
		assert_eq(indicator.get_node("Count").text, "%d/5" % remaining)


func test_set_calls_shows_n_over_x_and_clamps() -> void:
	var indicator := PlayCallIndicator.new()
	add_child_autofree(indicator)
	indicator.set_calls(3, 3)
	assert_eq(indicator.get_node("Count").text, "3/3")
	indicator.set_calls(2, 3)
	assert_eq(indicator.get_node("Count").text, "2/3")
	indicator.set_calls(4, 7)
	assert_eq(indicator.get_node("Count").text, "4/7")
	indicator.set_calls(9, 3)
	assert_eq(indicator.get_node("Count").text, "3/3", "Remaining never exceeds the total.")
	indicator.set_calls(-1, 3)
	assert_eq(indicator.get_node("Count").text, "0/3", "Remaining never goes below zero.")


func test_indicator_uses_theme_and_keeps_dark_missing_piece() -> void:
	assert_eq(PlayCallIndicator.BALL_FILL, PlaybookTheme.PAPER,
		"The ball is the theme's cream paper, not gray.")
	assert_eq(PlayCallIndicator.SEAM, PlaybookTheme.INK)
	assert_eq(PlayCallIndicator.OUTLINE, PlaybookTheme.INK)
	assert_eq(PlayCallIndicator.TEXT_COLOR, PlaybookTheme.INK)
	assert_eq(PlayCallIndicator.TEXT_OUTLINE, PlaybookTheme.PAPER,
		"The count reads over the seams on a paper outline.")
	assert_eq(PlayCallIndicator.MISSING, Color("#1c1c1c"),
		"The missing piece is very dark gray so it is obvious it is gone.")


func test_indicator_is_smaller_and_count_is_boldly_outlined() -> void:
	var indicator := PlayCallIndicator.new()
	add_child_autofree(indicator)
	assert_eq(indicator.custom_minimum_size, Vector2(100, 100),
		"~20% smaller than the first pass (124).")
	var count := indicator.get_node("Count") as Label
	assert_eq(count.get_theme_constant("outline_size"), 6,
		"Thick paper outline so N/X reads over the seams.")
	assert_eq(count.get_theme_font_size("font_size"), 42,
		"VT323 renders small, so the count is 42px even though the ball shrank.")


func test_match_scene_shows_indicator_not_scoreboard_calls() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	assert_null(match_scene.get_node_or_null("%Calls"),
		"The scoreboard no longer has a Calls label.")
	var indicator: PlayCallIndicator = match_scene.get_node("OverlayLayer/Overlay/PlayCallIndicator")
	assert_not_null(indicator, "The basketball lives bottom-right of the match screen.")
	assert_eq(indicator.get_node("Count").text, "3/3")
	assert_eq(match_scene.game.play_calls_total, GameState.CALLS_PER_POSSESSION)
	match_scene.game._play_calls = 1
	match_scene._refresh()
	assert_eq(indicator.get_node("Count").text, "1/3",
		"The indicator follows the remaining calls.")
	assert_true(indicator.visible, "The indicator shows while the game is live.")


func test_counter_sits_behind_match_modals_and_their_backdrops() -> void:
	var scene := Match.instantiate()
	add_child_autofree(scene)
	var indicator: Control = scene._call_indicator
	for modal: Control in [scene._roster_recovery, scene._roster_panel, scene._quarter_card, scene._results_view]:
		assert_same(indicator.get_parent(), modal.get_parent())
		assert_lt(indicator.get_index(), modal.get_index())
		assert_lte(indicator.z_index, modal.z_index)


func test_buffed_total_after_banked_extra_call() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	game._bank_next_possession_call(GameState.Side.PLAYER, 1)
	assert_eq(game.get_pending_play_calls(GameState.Side.PLAYER), 1)
	game._start_possession()
	assert_eq(game.play_calls, 4, "Fast Break banks +1 for the next possession.")
	assert_eq(game.play_calls_total, 4)
	match_scene._refresh()
	var indicator: PlayCallIndicator = match_scene.get_node("OverlayLayer/Overlay/PlayCallIndicator")
	assert_eq(indicator.get_node("Count").text, "4/4")
	assert_eq(PlayCallIndicator.wedge_angle_degrees(4, 4), 0.0)
