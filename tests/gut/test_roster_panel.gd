extends GutTest
## Roster polish (#161): one card language, Q9 order (starters first,
## then bench by position), Q10 card content (name, position, overall,
## positional ability, heat/exhaustion rings — nothing else), team heat
## next to the players' rings, stats grouped in the six 2K categories,
## and view-only access from the bracket and the in-game Roster button.

const RosterPanelScript := preload("res://scripts/presentation/roster_panel.gd")
const Match := preload("res://scenes/full_court_match.tscn")
const BracketScreen := preload("res://scenes/campaign_bracket.tscn")
const Run := preload("res://scripts/campaign_run.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")

const PAPER := PlaybookTheme.PAPER
const INK := PlaybookTheme.INK
const ACCENT := PlaybookTheme.ACCENT


func _panel_with_game(game: GameState) -> RosterPanel:
	var panel := RosterPanelScript.new()
	add_child_autofree(panel)
	panel.open_roster(TeamRoster.new(game), game)
	return panel


func _player_for(position: Player.Position, display_name: String) -> Player:
	var player := Player.new()
	player.display_name = display_name
	player.position = position
	player.stats = PlayerStats.for_position(position)
	return player


func _scrambled_game() -> GameState:
	var starters: Array[Player] = []
	var bench: Array[Player] = []
	for position: int in [Player.Position.C, Player.Position.PF, Player.Position.SF,
			Player.Position.SG, Player.Position.PG]:
		starters.append(_player_for(position, "%s Starter" % Player.Position.keys()[position]))
		bench.append(_player_for(position, "%s Reserve" % Player.Position.keys()[position]))
	return GameState.new(starters, Deck.new(), 1, 1, null, [], false, 1, bench)


func _box_positions(panel: RosterPanel, rows: HFlowContainer) -> Array[String]:
	var positions: Array[String] = []
	for box: RosterPanel.PlayerBox in rows.get_children():
		positions.append(String((box.meta_label.text as String).split(" · ")[0]))
	return positions


func test_panel_and_cards_use_the_one_card_language() -> void:
	var game := AlphaMatch.start([], 1, false)
	var panel := _panel_with_game(game)

	var modal: PanelContainer = panel.get_node("RosterModal")
	var modal_box := modal.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(modal_box.bg_color, PAPER)
	assert_eq(modal_box.border_color, INK)
	assert_eq(modal_box.border_width_left, PlaybookTheme.OUTLINE_THICK)
	var starter: RosterPanel.PlayerBox = panel._active_rows.get_child(0)
	var starter_box := starter.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(starter_box.bg_color, PlaybookTheme.ROSTER_STARTER)
	assert_eq(starter_box.border_color, INK)
	assert_eq(starter_box.border_width_left, PlaybookTheme.OUTLINE_MEDIUM)
	var bench_box := (panel._bench_rows.get_child(0) as RosterPanel.PlayerBox).get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(bench_box.bg_color, PlaybookTheme.ROSTER_BENCH)
	assert_eq(bench_box.border_color, INK)
	assert_ne(starter_box.bg_color, bench_box.bg_color, "Starter and bench tiles read apart.")
	# The old blue chrome is gone from the theme home itself.
	assert_eq(PlaybookTheme.ROSTER_STARTER, Color("#f3e7c7"))
	assert_eq(PlaybookTheme.ROSTER_BENCH, Color("#efe2c4"))
	assert_eq(PlaybookTheme.ROSTER_BORDER, INK)


func test_starters_come_first_then_bench_by_position() -> void:
	var panel := _panel_with_game(_scrambled_game())

	assert_eq(_box_positions(panel, panel._active_rows), ["PG", "SG", "SF", "PF", "C"])
	assert_eq(_box_positions(panel, panel._bench_rows), ["PG", "SG", "SF", "PF", "C"])
	var starter_heading: Label = panel.get_node("RosterModal/Frame/ContentScroll/Content/StarterHeading")
	var bench_heading: Label = panel.get_node("RosterModal/Frame/ContentScroll/Content/BenchHeading")
	assert_eq(starter_heading.text, "STARTERS")
	assert_eq(bench_heading.text, "BENCH")
	assert_true(panel._active_rows.get_parent() != panel._bench_rows.get_parent(),
		"Starters and bench live in separate sections.")


func test_cards_show_only_the_locked_per_player_info() -> void:
	var game := AlphaMatch.start([], 1, false)
	var player: Player = game.roster[Player.Position.PG]
	var panel := _panel_with_game(game)
	var box: RosterPanel.PlayerBox = panel._active_rows.get_child(Player.Position.PG)

	assert_eq(box.name_label.text, player.display_name)
	assert_eq(box.meta_label.text, "PG · OVR %d" % PlayerStats.overall_for(player))
	assert_eq(box.ability_label.text, "Floor General")
	assert_eq(box.exhausted_label.text, "")
	# No trait copy, no fouls, no flavor text anywhere on the card.
	var card_text := ""
	for label: Label in [box.name_label, box.meta_label, box.ability_label, box.exhausted_label]:
		card_text += label.text + " "
	assert_false("PF " in card_text, "Personal fouls are not per-player popup info.")
	assert_false("trait" in card_text.to_lower())
	assert_eq(box.summary_text, "%s · PG · OVR %d · Floor General · HEAT 0/%d · EXH 0" % [
		player.display_name, PlayerStats.overall_for(player), player.heat_cap,
	])


func test_overall_is_the_mean_of_the_19_attributes() -> void:
	var full := Player.new()
	full.stats = PlayerStats.new()
	for stat: int in PlayerStats.Stat.values():
		full.stats.set_value(stat, 99)
	assert_eq(PlayerStats.overall_for(full), 99)
	var empty := Player.new()
	assert_eq(PlayerStats.overall_for(empty), PlayerStats.NEUTRAL)
	var mixed := Player.new()
	mixed.stats = PlayerStats.new()
	mixed.stats.set_value(PlayerStats.Stat.CLOSE_SHOT, 80)
	mixed.stats.set_value(PlayerStats.Stat.THREE_POINT_SHOT, 60)
	# 17 neutral 50s + 80 + 60 = 990 / 19 = 52.1 -> 52.
	assert_eq(PlayerStats.overall_for(mixed), 52)
	# The six categories cover every attribute exactly once.
	var seen: Array[int] = []
	for group: Array in PlayerStats.STAT_GROUPS:
		seen.append_array(group[1])
	seen.sort()
	var expected: Array[int] = []
	for stat: int in PlayerStats.Stat.values():
		expected.append(stat)
	assert_eq(seen, expected)
	assert_eq(PlayerStats.STAT_GROUPS.size(), 6)


func test_heat_and_exhaustion_rings_track_the_match() -> void:
	var game := AlphaMatch.start([], 1, false)
	var starter: Player = game.roster[Player.Position.SG]
	game._player_conditions[starter].heat = 2
	game._player_conditions[starter].exhaustion = 1
	var reserve: Player = game.get_bench_roster()[Player.Position.C]
	game._bench_conditions[reserve].exhaustion = RosterPanel.EXHAUSTED_AT + 1
	var panel := _panel_with_game(game)
	var box: RosterPanel.PlayerBox = panel._active_rows.get_child(Player.Position.SG)

	assert_eq(box.heat_ring.value, 2)
	assert_eq(box.heat_ring.max_value, starter.heat_cap)
	assert_eq(box.heat_ring.ring_color, PlaybookTheme.HEAT)
	assert_eq(box.exhaustion_ring.value, 1)
	assert_eq(box.exhaustion_ring.max_value, RosterPanel.EXHAUSTED_AT)
	assert_eq(box.exhaustion_ring.ring_color, PlaybookTheme.EXHAUSTION)
	assert_eq(box.exhausted_label.text, "")
	var tired: RosterPanel.PlayerBox = panel._bench_rows.get_child(Player.Position.C)
	assert_eq(tired.exhaustion_ring.value, RosterPanel.EXHAUSTED_AT + 1)
	assert_eq(tired.exhausted_label.text, "EXHAUSTED")


func test_team_heat_ring_shows_the_team_stage() -> void:
	var game := AlphaMatch.start([], 1, false)
	game._team_heat[GameState.Side.PLAYER].stage = 2
	var panel := _panel_with_game(game)

	assert_eq(panel._team_heat_ring.value, 2)
	assert_eq(panel._team_heat_ring.max_value, TeamHeat.MAX_STAGE)
	assert_eq(panel._team_heat_ring.ring_color, PlaybookTheme.HEAT)


func test_selected_player_stats_are_grouped_in_the_six_2k_categories() -> void:
	var game := AlphaMatch.start([], 1, false)
	var player: Player = game.roster[Player.Position.PF]
	var panel := _panel_with_game(game)
	var box: RosterPanel.PlayerBox = panel._active_rows.get_child(Player.Position.PF)

	assert_false(panel._player_detail_grid.visible)
	box.pressed.emit()
	assert_true(panel._player_detail_grid.visible)
	assert_string_contains(panel._player_detail_heading.text, player.display_name.to_upper())
	var grid: GridContainer = panel._player_detail_grid
	assert_eq(grid.get_child_count(), 6)
	var headings: Array[String] = []
	for category: VBoxContainer in grid.get_children():
		headings.append((category.get_child(0) as Label).text)
	assert_eq(headings, ["SHOOTING", "PLAYMAKING", "DEFENSE", "REBOUNDING", "ATHLETICISM", "STAMINA"])
	var detail_text := ""
	for label: Label in panel._detail_stat_labels:
		detail_text += label.text + " "
	assert_eq(panel._detail_stat_labels.size(), 19)
	assert_string_contains(detail_text, "Close %d" % player.stat_value(PlayerStats.Stat.CLOSE_SHOT))
	assert_string_contains(detail_text, "3PT %d" % player.stat_value(PlayerStats.Stat.THREE_POINT_SHOT))
	assert_string_contains(detail_text, "Off. reb. %d" % player.stat_value(PlayerStats.Stat.OFFENSIVE_REBOUND))
	assert_false("CLOSESHOT" in detail_text, "No raw attribute dump.")
	assert_false("DRIVINGLAYUP" in detail_text)


func test_selecting_a_player_marks_the_card_with_the_accent_border() -> void:
	var game := AlphaMatch.start([], 1, false)
	var panel := _panel_with_game(game)
	var box: RosterPanel.PlayerBox = panel._active_rows.get_child(0)

	box.pressed.emit()
	var selected_box := box.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(selected_box.border_color, ACCENT)
	assert_eq(selected_box.border_width_left, PlaybookTheme.OUTLINE_THICK)
	var other: RosterPanel.PlayerBox = panel._active_rows.get_child(1)
	var plain_box := other.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(plain_box.border_color, INK)


func test_view_only_mode_hides_substitutes_and_offers_close() -> void:
	var starters: Array[Player] = []
	var bench: Array[Player] = []
	for position: int in Player.Position.values():
		starters.append(_player_for(position, "%s Starter" % Player.Position.keys()[position]))
		bench.append(_player_for(position, "%s Reserve" % Player.Position.keys()[position]))
	var panel := RosterPanelScript.new()
	add_child_autofree(panel)
	panel.open_roster_view(starters, bench)

	assert_true(panel.is_view_only)
	assert_true(panel.is_open)
	assert_false(panel._substitute_button.visible)
	assert_eq(panel._continue_button.text, "Close")
	assert_eq(panel._active_rows.get_child_count(), 5)
	assert_eq(panel._bench_rows.get_child_count(), 5)
	assert_eq(panel._team_heat_ring.value, 0)
	panel._continue_button.pressed.emit()
	assert_false(panel.is_open)


func test_view_only_panel_closes_on_escape_but_leaves_the_match_unpaused() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var panel: RosterPanel = match_scene._roster_panel

	match_scene._on_roster_button_pressed()
	await wait_process_frames(1)
	assert_true(panel.is_open, "Roster button opens the view-only panel.")
	assert_true(panel.is_view_only)
	assert_false(panel._substitute_button.visible)

	viewport.push_input(_escape())
	await wait_process_frames(1)
	assert_false(panel.is_open, "Escape closes the view-only roster.")
	assert_false(match_scene.get_node("%Pause").is_open(), "Escape did not open the pause overlay.")


func test_view_only_panel_closes_on_click_off() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var panel: RosterPanel = match_scene._roster_panel

	match_scene._on_roster_button_pressed()
	await wait_process_frames(1)
	assert_true(panel.is_open)

	_push_click_at(viewport, Vector2(12, 12))
	await wait_process_frames(1)
	assert_false(panel.is_open, "Clicking off the roster closes it.")
	assert_false(match_scene.get_node("%Pause").is_open(), "Click-off did not open the pause overlay.")


func test_roster_button_opens_the_view_only_panel_in_a_match() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var button: Button = match_scene._roster_button
	var panel: RosterPanel = match_scene._roster_panel

	assert_true(button.visible, "Roster button shows during a live match.")
	assert_false(button.disabled, "Roster button is usable on the coach's turn.")
	_push_mouse_click(button)
	await wait_process_frames(1)
	assert_true(panel.is_open)
	assert_true(panel.is_view_only)
	assert_eq(panel._title_label.text, "Roster")
	_push_mouse_click(panel._continue_button)
	await wait_process_frames(1)
	assert_false(panel.is_open, "Close dismisses the view-only roster.")


func test_bracket_roster_button_opens_the_view_only_panel() -> void:
	var run := Run.new(null, 9321)
	run.coach_id = Coaches.DEVELOPER
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.roster.size(), 5)
	assert_eq(run.bench.size(), 2)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var bracket := BracketScreen.instantiate()
	bracket.run = run
	viewport.add_child(bracket)
	await wait_process_frames(3)
	var panel: RosterPanel = bracket.get_node("RosterPanel")
	var button: Button = bracket.find_child("RosterButton", true, false)

	_push_mouse_click(button)
	await wait_process_frames(1)
	assert_true(panel.is_open, "Bracket Roster button opens the panel.")
	assert_true(panel.is_view_only)
	assert_eq(panel._active_rows.get_child_count(), 5)
	assert_eq(panel._bench_rows.get_child_count(), 2)
	var shown_names: Array[String] = []
	for box: RosterPanel.PlayerBox in panel._active_rows.get_children():
		shown_names.append(box.name_label.text)
	shown_names.sort()
	var roster_names: Array[String] = []
	for player: Player in run.roster:
		roster_names.append(player.display_name)
	roster_names.sort()
	assert_eq(shown_names, roster_names)

	viewport.push_input(_escape())
	await wait_process_frames(1)
	assert_false(panel.is_open, "Escape closes the bracket roster.")


func test_panel_fits_inside_the_viewport_at_both_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		match_scene._enter_quarter_break()
		await wait_process_frames(2)
		var panel: RosterPanel = match_scene._roster_panel
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var modal: Control = panel.get_node("RosterModal")
		assert_true(bounds.encloses(modal.get_global_rect()), "Roster modal fits at %s." % viewport_size)
		var close_button: Control = panel.get_node("RosterModal/Frame/ActionRow/ContinueButton")
		assert_true(bounds.encloses(close_button.get_global_rect()), "Continue fits at %s." % viewport_size)
		var first_card: Control = panel._active_rows.get_child(0)
		assert_true(bounds.encloses(first_card.get_global_rect()), "First card fits at %s." % viewport_size)


## Regression: the 112px card let the HEAT/EXH captions spill past the
## bottom edge and clip (seen live at 1152x648 and 960x540). The captions
## must sit inside the card, including on an EXHAUSTED card, where the
## extra line makes the content tallest.
func test_ring_captions_stay_inside_the_player_card() -> void:
	var game := AlphaMatch.start([], 1, false)
	var starter: Player = game.roster[Player.Position.PF]
	game._player_conditions[starter].exhaustion = RosterPanel.EXHAUSTED_AT
	var reserve: Player = game.get_bench_roster()[Player.Position.C]
	game._bench_conditions[reserve].exhaustion = RosterPanel.EXHAUSTED_AT
	var panel := _panel_with_game(game)
	await wait_process_frames(2)
	for rows: HFlowContainer in [panel._active_rows, panel._bench_rows]:
		for box: RosterPanel.PlayerBox in rows.get_children():
			for caption: Label in _ring_captions(box):
				assert_true(box.get_global_rect().encloses(caption.get_global_rect()),
					"%s caption stays inside its card." % caption.text)
	# The bench cards sit in their own scroll container: the whole card,
	# not just its captions, must be visible in the scroll viewport —
	# a too-short viewport clipped the bottom 30px off every bench card.
	var bench_scroll: Control = panel.get_node("RosterModal/Frame/ContentScroll/Content/BenchScroll")
	for box: RosterPanel.PlayerBox in panel._bench_rows.get_children():
		assert_true(bench_scroll.get_global_rect().encloses(box.get_global_rect()),
			"Bench card stays inside the bench scroll viewport.")


func _ring_captions(box: Control) -> Array[Label]:
	var captions: Array[Label] = []
	for node: Node in box.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text == "HEAT" or label.text == "EXH":
			captions.append(label)
	return captions


func _escape() -> InputEventKey:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	return escape


func _push_mouse_click(control: Control) -> void:
	var viewport := control.get_viewport()
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	assert_same(viewport.gui_get_hovered_control(), control, "Pointer reaches %s." % control.name)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	viewport.push_input(click, true)
	click = click.duplicate() as InputEventMouseButton
	click.pressed = false
	viewport.push_input(click, true)


func _push_click_at(viewport: Viewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	viewport.push_input(click, true)
	click = click.duplicate() as InputEventMouseButton
	click.pressed = false
	viewport.push_input(click, true)
