extends GutTest
## Pixelated fonts throughout the game (issue #190, Itay picked pairing C
## Dec 3): VT323 is the display/body face for ALL UI text, Wallpoet is the
## scoreboard face. Only these two faces exist; everything else gets VT323
## from the project default font, and scoreboard lines get Wallpoet through
## PlaybookTheme.apply_scoreboard_font — never a font file path at a call
## site (the theme literal rule enforces that).

const Match := preload("res://scenes/full_court_match.tscn")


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
	for unique_name in ["Score", "HomeLegend", "AwayLegend", "Possession", "BallLabel", "CoachInfo"]:
		var label := match_scene.get_node("%" + unique_name) as Label
		assert_eq(label.get_theme_font("font"), PlaybookTheme.SCOREBOARD_FONT,
			"%s must use the Wallpoet scoreboard face." % unique_name)


func test_scoreboard_meta_is_two_rows() -> void:
	# The long Q1 line ("Q1 · Home ball · 1/5 · The Old-School Grinder ·
	# Two Timeouts") squeezes faint at 11px in dot-matrix faces, so the
	# meta row is split: possession on one line, coach info on the next.
	# The possession row (#159) holds the quarter label, the pips, and the
	# ball side, so the quarter label keeps its name inside the row.
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var meta := match_scene.get_node("%Meta") as VBoxContainer
	assert_not_null(meta, "Meta must be a VBoxContainer with one row per line.")
	assert_eq(meta.get_child(0).name, "PossessionRow")
	assert_eq(meta.get_child(1).name, "CoachInfo")
	var row := meta.get_child(0) as HBoxContainer
	assert_eq(row.get_child(0).name, "Possession")
	assert_eq(row.get_child(1).name, "PossessionPips")
	assert_eq(row.get_child(2).name, "BallLabel")


func test_scoreboard_bar_stays_tight_without_the_coach_line() -> void:
	# Standalone has no coach line, so the bar keeps its short height
	# instead of carrying the coach row's empty space at the bottom.
	# The "Set Offense" court-read row (#159) is part of both heights.
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	assert_false(match_scene.get_node("%CoachInfo").visible)
	assert_eq(match_scene.get_node("%Scoreboard").offset_bottom, 150.0)
	assert_eq(match_scene.get_node("%LiveRead").offset_top, 152.0)


func test_scoreboard_bar_grows_for_the_coach_line() -> void:
	var match_scene := Match.instantiate()
	match_scene.campaign_mode = true
	match_scene.campaign_coach_id = &"old_school_grinder"
	add_child_autofree(match_scene)
	assert_true(match_scene.get_node("%CoachInfo").visible)
	assert_eq(match_scene.get_node("%Scoreboard").offset_bottom, 174.0)
	assert_eq(match_scene.get_node("%LiveRead").offset_top, 176.0)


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
