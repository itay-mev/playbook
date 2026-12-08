extends GutTest
## Pixelated fonts throughout the game (issue #190, Itay picked pairing C
## Dec 3): VT323 is the display/body face for ALL UI text, Wallpoet is the
## scoreboard face. Only these two faces exist; everything else gets VT323
## from the project default font, and scoreboard lines get Wallpoet through
## PlaybookTheme.apply_scoreboard_font — never a font file path at a call
## site (the theme literal rule enforces that).

const Match := preload("res://scenes/full_court_match.tscn")
const CourtProjection := preload("res://scripts/full_court_projection.gd")


func test_font_files_and_licenses_are_vendored() -> void:
	for path in [
		"res://assets/fonts/VT323-Regular.ttf",
		"res://assets/fonts/Wallpoet-Regular.ttf",
		"res://assets/fonts/OFL-VT323.txt",
		"res://assets/fonts/OFL-Wallpoet.txt",
	]:
		assert_true(FileAccess.file_exists(path), "Missing vendored file: %s" % path)


func test_default_font_is_vt323_everywhere() -> void:
	# The default font is wired at runtime, not in project.godot: a
	# project.godot default_font cannot reference an imported TTF in 4.5
	# (the font data is not loadable yet when project settings are
	# parsed, so the game silently falls back to the built-in font).
	# PlaybookTheme.apply_default_font points both the ThemeDB fallback
	# font (used by controls with no override, and read directly by the
	# court jersey numbers) and the default theme at VT323.
	PlaybookTheme.apply_default_font()
	assert_eq(ThemeDB.fallback_font, PlaybookTheme.DISPLAY_FONT)
	assert_eq(ThemeDB.get_default_theme().default_font, PlaybookTheme.DISPLAY_FONT)
	var label := Label.new()
	add_child_autofree(label)
	assert_eq(label.get_theme_font("font"), PlaybookTheme.DISPLAY_FONT,
		"A label with no font override must render in VT323.")


func test_scoreboard_labels_use_wallpoet() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	for unique_name in ["Score", "HomeLegend", "AwayLegend", "Possession", "BallLabel"]:
		var label := match_scene.get_node("%" + unique_name) as Label
		assert_eq(label.get_theme_font("font"), PlaybookTheme.SCOREBOARD_FONT,
			"%s must use the Wallpoet scoreboard face." % unique_name)


func test_compact_scoreboard_meta_has_quarter_pips_and_possession() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var meta := match_scene.get_node("%Meta") as VBoxContainer
	assert_not_null(meta, "Meta must hold the broadcast possession row.")
	assert_eq(meta.get_child(0).name, "PossessionRow")
	assert_eq(meta.get_child_count(), 1, "Coach effects must not consume scoreboard space.")
	var row := meta.get_child(0) as HBoxContainer
	assert_eq(row.get_child(0).name, "Possession")
	assert_eq(row.get_child(1).name, "PossessionPips")
	assert_eq(row.get_child(2).name, "BallLabel")


func test_scoreboard_has_a_fixed_compact_height_and_ticker_below_it() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var scoreboard: Control = match_scene.get_node("%Scoreboard")
	var ticker: Control = match_scene.get_node("%LiveRead")
	assert_eq(scoreboard.offset_left, -180.0)
	assert_eq(scoreboard.offset_right, 180.0)
	assert_eq(scoreboard.offset_bottom - scoreboard.offset_top, 88.0)
	assert_eq(ticker.offset_top, 100.0)


func test_campaign_coach_effect_is_not_added_to_the_scoreboard() -> void:
	var match_scene := Match.instantiate()
	match_scene.campaign_mode = true
	add_child_autofree(match_scene)
	assert_null(match_scene.find_child("CoachInfo", true, false))
	assert_eq(match_scene.get_node("%Scoreboard").offset_bottom, 98.0)


func test_scoreboard_ticker_and_full_court_fit_below_broadcast_band() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)

	var scoreboard := match_scene.get_node("%Scoreboard") as Control
	var ticker := match_scene.get_node("%LiveRead") as Control
	var score := match_scene.get_node("%Score") as Label
	var court_read := match_scene.get_node("%CourtRead") as Label
	var court: FullCourtArena = match_scene.get_node("ArenaLayer/CourtArea/BroadcastArena")
	match_scene._update_score(999, 999)
	var longest_read := "Set Offense · Defense helps off Alexandria Montgomery Alonzo-Hernandez-Washington-Smith-Jones the Third"
	court_read.text = longest_read
	await wait_process_frames(2)

	var scoreboard_bounds := scoreboard.get_global_rect()
	assert_almost_eq(scoreboard.size.x, 360.0, 1.0)
	assert_true(scoreboard_bounds.encloses(score.get_global_rect()), "Three-digit scores must fit inside the scorebug.")
	assert_true(scoreboard_bounds.encloses(court_read.get_global_rect()), "The compact read must stay inside the scorebug.")
	assert_eq(court_read.get_line_count(), 1, "A long coach read stays on one compact row.")
	assert_eq(court_read.text, longest_read, "The clipped read remains available as full text.")
	assert_true(ticker.get_global_rect().position.y >= scoreboard.get_global_rect().end.y,
		"The ticker must start below the scorebug.")
	var play_rect := CourtProjection.FLOOR.grow(2.0)
	for direction: float in [-1.0, 1.0]:
		court.camera.attack_direction = direction
		var projected_play := _project_play_bounds(play_rect, court.camera)
		var fitted_play := Rect2(
			court.position + projected_play.position * court.scale,
			projected_play.size * court.scale,
		)
		assert_gt(fitted_play.size.x, viewport.size.x * 0.8,
			"Playable width must fill more than 80%% at pan %.1f." % direction)
		assert_gte(fitted_play.position.x, 8.0, "Playable floor clears the left gutter.")
		assert_lte(fitted_play.end.x, 1144.0, "Playable floor clears the right gutter.")
		assert_gte(fitted_play.position.y, 140.0, "Playable floor clears the scoreboard and ticker.")
		assert_lte(fitted_play.end.y, 536.0, "Playable floor clears the lower overlay band.")


func _project_play_bounds(play_rect: Rect2, camera: Variant) -> Rect2:
	var bounds := Rect2()
	var has_point := false
	for corner: Vector2 in [
		play_rect.position,
		Vector2(play_rect.end.x, play_rect.position.y),
		play_rect.end,
		Vector2(play_rect.position.x, play_rect.end.y),
	]:
		var projected: Vector2 = camera.project(corner)
		if not has_point:
			bounds = Rect2(projected, Vector2.ZERO)
			has_point = true
		else:
			bounds = bounds.expand(projected)
	return bounds


func test_apply_scoreboard_font_routes_through_the_theme() -> void:
	var label := Label.new()
	add_child_autofree(label)
	PlaybookTheme.apply_scoreboard_font(label)
	assert_eq(label.get_theme_font("font"), PlaybookTheme.SCOREBOARD_FONT)


func test_indicator_count_follows_the_project_default_font() -> void:
	# The N/X label carries no explicit font override, so it follows the
	# project default (VT323) like every other UI label.
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var indicator: PlayCallIndicator = match_scene.get_node("OverlayLayer/Overlay/PlayCallIndicator")
	var count := indicator.get_node("Count") as Label
	assert_false(count.has_theme_font_override("font"))
	assert_eq(count.get_theme_font("font"), PlaybookTheme.DISPLAY_FONT)
