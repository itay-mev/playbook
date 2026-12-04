extends GutTest
## Bracket polish (#164): locked header/status/button text, blank future
## boxes, path highlight, scores, opponent identity, roster access, and the
## one card language — at both supported resolutions.

const Run := preload("res://scripts/campaign_run.gd")
const BracketScreen := preload("res://scenes/campaign_bracket.tscn")
const HomeScene := preload("res://scenes/home.tscn")

const PAPER := PlaybookTheme.PAPER
const INK := PlaybookTheme.INK
const ACCENT := PlaybookTheme.ACCENT
const ROUND_LABELS := ["ROUND OF 16", "QUARTERFINALS", "SEMIFINALS", "CHAMPIONSHIP"]


func test_opponent_identity_is_deterministic_and_well_formed() -> void:
	var first := Run.new(null, 4242)
	var second := Run.new(null, 4242)
	for team: String in Run.TEAM_NAMES:
		var a := first.opponent_identity(team)
		var b := second.opponent_identity(team)
		assert_eq(a, b, "Same seed and team always show the same identity: " + team)
		assert_eq(str(a.record), "%d–%d" % [int(a.wins), int(a.losses)])
		assert_between(int(a.wins), 8, 14)
		assert_between(int(a.losses), 2, 7)
		assert_has(Run.OPPONENT_STYLES, str(a.style))
		assert_has(Run.OPPONENT_GIMMICKS, str(a.gimmick))
		assert_false(str(a.style).is_empty())
		assert_false(str(a.gimmick).is_empty())
	var identities: Dictionary = {}
	for team: String in Run.TEAM_NAMES:
		identities[str(first.opponent_identity(team))] = true
	assert_gt(identities.size(), 1, "Sixteen teams do not all share one identity")


func test_bracket_header_status_and_buttons_follow_locked_decisions() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	assert_eq(screen._title.text, "TOURNAMENT BRACKET")
	assert_false(screen._title.text.contains("wins"), "No win count in the header")
	assert_eq(screen._status.text, "Round 1")
	assert_eq(screen._continue.text, "Continue")
	assert_eq(screen._back.text, "Exit to Lobby")
	assert_not_null(screen.find_child("RosterButton", true, false))
	assert_eq((screen.find_child("RosterButton", true, false) as Button).text, "Roster")


func test_future_round_boxes_are_blank_and_round_labels_kept() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	for round_index: int in 4:
		var heading := (screen._round_columns[round_index].get_child(0) as Label).text
		assert_eq(heading, ROUND_LABELS[round_index])
	for round_index: int in range(1, 4):
		for button: Button in screen._round_buttons[round_index]:
			assert_eq(button.text, "", "%s stays blank" % button.name)
			assert_false(button.text.contains("🔒"), "No lock emoji in %s" % button.name)
			assert_false(button.text.contains("Awaiting"), "No placeholder text in %s" % button.name)


func test_round_zero_cards_show_opponent_record_and_style() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	for match_index: int in range(1, 8):
		var away_name: String = run.bracket_teams[match_index * 2 + 1]
		var identity := run.opponent_identity(away_name)
		var button := screen._round_buttons[0][match_index] as Button
		# Names on separate lines (a one-line "Home vs Away" truncates
		# at 960x540); the away record rides on line 2, and the style
		# + gimmick live in the tooltip. The playable card below keeps
		# record + style on the card itself.
		assert_string_contains(button.text, away_name)
		assert_string_contains(button.text, str(identity.record))
		assert_string_contains(button.tooltip_text, str(identity.style))
		assert_string_contains(button.tooltip_text, str(identity.gimmick))
	var playable := screen._round_buttons[0][0] as Button
	assert_false(playable.disabled)
	var opponent := run.encounter_opponent_name(0)
	var identity := run.opponent_identity(opponent)
	assert_string_contains(playable.text, "You vs " + opponent)
	assert_string_contains(playable.text, str(identity.record))
	assert_string_contains(playable.text, str(identity.style))
	assert_string_contains(playable.tooltip_text, str(identity.gimmick))


func test_completed_games_show_final_scores() -> void:
	var run := Run.new(null, 9917)
	run.begin_draft()
	assert_eq(run.record_result(0, 80, 70), OK)
	assert_eq(run.skip_between_match_event(), OK)
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	var played := screen._round_buttons[0][0] as Button
	assert_string_contains(played.text, "80–70")
	var off_path := run.off_path_match(0, 1)
	assert_false(off_path.is_empty())
	var other := screen._round_buttons[0][1] as Button
	assert_string_contains(other.text, str(off_path.winner))
	assert_string_contains(other.text, "%d–%d" % [
		int(off_path.home_score) if off_path.winner == off_path.home else int(off_path.away_score),
		int(off_path.away_score) if off_path.winner == off_path.home else int(off_path.home_score)])
	# The loser does not fit on the card at 960x540, so the full
	# result lives in the tooltip.
	var loser_name := str(off_path.away if off_path.winner == off_path.home else off_path.home)
	assert_string_contains(other.tooltip_text, loser_name)
	var next_game := screen._round_buttons[1][0] as Button
	assert_false(next_game.disabled, "The quarterfinal is the next playable game")
	assert_string_contains(next_game.text, "You vs " + run.encounter_opponent_name(1))


func test_scout_strip_names_the_next_opponent_with_full_identity() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	assert_true(screen._scout.visible)
	var opponent := run.encounter_opponent_name(0)
	var identity := run.opponent_identity(opponent)
	assert_string_contains(screen._scout_label.text, "NEXT UP")
	assert_string_contains(screen._scout_label.text, opponent)
	assert_string_contains(screen._scout_label.text, str(identity.record))
	assert_string_contains(screen._scout_label.text, str(identity.style))
	assert_string_contains(screen._scout_label.text, str(identity.gimmick))


func test_roster_button_opens_a_read_only_roster_and_it_dismisses() -> void:
	var run := Run.new(null, 6031)
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var screen = BracketScreen.instantiate()
	screen.run = run
	viewport.add_child(screen)
	await wait_process_frames(2)
	var roster_button := screen.find_child("RosterButton", true, false) as Button
	_push_mouse_click(roster_button)
	await wait_process_frames(1)
	var view: Control = screen._roster_view
	assert_true(view.is_open(), "Roster opens from the bracket.")
	var rows: Control = view.get_node("RosterModal/RosterFrame/RosterRowsScroll/RosterRows")
	assert_eq(view.row_count(), run.roster.size() + run.bench.size())
	var first_row: Control = null
	for child: Node in rows.get_children():
		if child is PanelContainer:
			first_row = child
			break
	assert_not_null(first_row, "The roster lists the starters first")
	assert_eq((first_row.get_node("RosterRowBody/RosterName") as Label).text, run.roster[0].display_name)
	assert_string_contains((first_row.get_node("RosterRowBody/RosterOverall") as Label).text, "OVR")
	_push_mouse_click(view.get_node("RosterModal/RosterFrame/RosterHeading/RosterClose"))
	await wait_process_frames(1)
	assert_false(view.is_open(), "Close dismisses the roster.")
	_push_mouse_click(roster_button)
	await wait_process_frames(1)
	assert_true(view.is_open())
	viewport.push_input(_escape())
	await wait_process_frames(1)
	assert_false(view.is_open(), "Escape closes the roster.")
	_push_mouse_click(roster_button)
	await wait_process_frames(1)
	assert_true(view.is_open())
	_push_click_at(viewport, Vector2(12, 12))
	await wait_process_frames(1)
	assert_false(view.is_open(), "Clicking off the roster closes it.")


func test_bracket_cards_use_the_one_card_language() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	var plain := screen._round_buttons[0][1] as Button
	var plain_box := plain.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(plain_box.bg_color, PAPER)
	assert_eq(plain_box.border_color, INK)
	assert_eq(plain_box.border_width_left, PlaybookTheme.OUTLINE_THICK)
	assert_eq(plain_box.border_width_top, PlaybookTheme.OUTLINE_THICK)
	var playable := screen._round_buttons[0][0] as Button
	var playable_box := playable.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(playable_box.bg_color, ACCENT, "The next game is the ember primary")
	assert_eq(playable_box.border_color, INK)
	var future := screen._round_buttons[1][0] as Button
	var future_box := future.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(future_box.bg_color, PAPER)
	assert_eq(future_box.border_color, ACCENT, "Your future slot carries the accent border")
	var scout_box := screen._scout.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(scout_box.bg_color, PAPER)
	assert_eq(scout_box.border_color, INK)
	assert_eq(scout_box.border_width_left, PlaybookTheme.OUTLINE_THICK)


func test_bracket_content_is_centered_and_fits_both_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(960, 540), Vector2i(1152, 648)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var home = HomeScene.instantiate()
		var home_theme: Theme = home._make_theme()
		home.free()
		var run := Run.new(null, 777)
		run.begin_draft()
		# Record a round-0 result so the completed-game card lines
		# (winner + compact score + loser) get the width check too.
		assert_eq(run.record_result(0, 80, 70), OK)
		assert_eq(run.skip_between_match_event(), OK)
		var screen = BracketScreen.instantiate()
		screen.run = run
		screen.theme = home_theme
		viewport.add_child(screen)
		await wait_process_frames(3)
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var title_rect: Rect2 = screen._title.get_global_rect()
		assert_almost_eq(title_rect.get_center().x, viewport_size.x * 0.5, 1.0,
			"The bracket title is centered at %s" % viewport_size)
		var rounds := screen.find_child("BracketRounds", true, false) as Control
		assert_almost_eq(rounds.get_global_rect().get_center().x, viewport_size.x * 0.5, 1.0,
			"The bracket columns are centered at %s" % viewport_size)
		var content := Rect2()
		for round_buttons: Array in screen._round_buttons:
			var prior: Button
			for button: Button in round_buttons:
				assert_true(bounds.encloses(button.get_global_rect()),
					"Match %s should fit in %s" % [button.name, viewport_size])
				assert_true(button.size.y >= button.get_combined_minimum_size().y,
					"Match %s has room for its two text lines at %s" % [button.name, viewport_size])
				# Regression for the Dec 4 playtest: a one-line "Home vs
				# Away" truncated with an ellipsis. Every card line must
				# fit the inner width (8px content margins each side).
				var card_font := button.get_theme_font("font", "Button")
				for line: String in button.text.split("\n"):
					assert_lte(card_font.get_string_size(line,
						HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x,
						button.size.x - 16.0,
						"Card line '%s' fits %s at %s" % [line, button.name, viewport_size])
				if prior != null:
					assert_false(prior.get_global_rect().intersects(button.get_global_rect()),
						"Cards %s and %s overlap at %s" % [prior.name, button.name, viewport_size])
				prior = button
				content = button.get_global_rect() if not content.has_area() \
					else content.merge(button.get_global_rect())
		assert_almost_eq(content.get_center().x, viewport_size.x * 0.5, 1.0,
			"The bracket cards are balanced around the center at %s" % viewport_size)
		assert_true(bounds.encloses(screen._scout.get_global_rect()),
			"The scouting strip fits at %s" % viewport_size)
		assert_true(bounds.encloses(screen._roster_button.get_global_rect()),
			"The Roster button fits at %s" % viewport_size)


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
