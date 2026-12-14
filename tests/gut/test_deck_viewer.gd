extends GutTest

const DeckViewerScript := preload("res://scripts/presentation/deck_viewer.gd")
const Match := preload("res://scenes/full_court_match.tscn")


func test_viewer_lists_every_play_with_cost_points_and_effect() -> void:
	var viewer := DeckViewerScript.new()
	add_child_autofree(viewer)
	var drive := _play("Finish Drive", "Drive into the paint for a layup.", 1, 2, false)
	var logo := _play("Logo Three", "The ball handler at full heat takes a deep three.", 3, 3, true)
	var reset := _play("Reset Offense", "Reset the formation and start over.", 1, 2, false)
	viewer.open_deck([drive, logo, reset])

	assert_true(viewer.is_open())
	assert_eq(viewer.row_count(), 3)
	assert_eq(viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckTitle").text, "Playbook · 3 plays")
	var rows: Control = viewer.get_node("DeckModal/DeckFrame/DeckRowsScroll/DeckRows")
	assert_eq(_row_name(rows, 0), "Finish Drive")
	assert_eq(_row_meta(rows, 0), "1 CALL · 2 PTS")
	assert_eq(_row_effect(rows, 0), "Drive into the paint for a layup.")
	assert_eq(_row_meta(rows, 1), "3 CALLS · 3 PTS")
	assert_eq(_row_effect(rows, 1), "The ball handler at full heat takes a deep three.")
	assert_eq(_row_tag(rows, 1), "HEAT CHECK")
	assert_eq(_row_tag(rows, 0), "")
	assert_eq(_row_effect(rows, 2), "Reset the formation and start over.")

	viewer.close_deck()
	assert_false(viewer.is_open())


func test_viewer_stays_correct_as_the_deck_changes() -> void:
	var viewer := DeckViewerScript.new()
	add_child_autofree(viewer)
	var first := _play("Pick and Roll", "A teammate screens for the ball handler.", 1, 2, false)
	var second := _play("Kick-Out Three", "Kick out to the perimeter for three.", 2, 3, false)
	viewer.open_deck([first])
	assert_eq(viewer.row_count(), 1)

	viewer.open_deck([first, second])
	assert_eq(viewer.row_count(), 2)
	var rows: Control = viewer.get_node("DeckModal/DeckFrame/DeckRowsScroll/DeckRows")
	assert_eq(_row_name(rows, 1), "Kick-Out Three")
	assert_eq(viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckTitle").text, "Playbook · 2 plays")


func test_empty_deck_shows_a_message_instead_of_rows() -> void:
	var viewer := DeckViewerScript.new()
	add_child_autofree(viewer)
	viewer.open_deck([])

	assert_true(viewer.is_open())
	assert_eq(viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckTitle").text, "Playbook · 0 plays")
	var empty: Label = viewer.get_node("DeckModal/DeckFrame/DeckRowsScroll/DeckRows/DeckEmpty")
	assert_eq(empty.text, "No plays in the playbook yet.")


func test_viewer_uses_the_dark_roster_language() -> void:
	var viewer := DeckViewerScript.new()
	add_child_autofree(viewer)
	viewer.open_deck([_play("Pick and Roll", "Screen and drive.", 1, 2, false)])

	var modal: PanelContainer = viewer.get_node("DeckModal")
	var panel_box := modal.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(panel_box.bg_color, PlaybookTheme.ARENA_PANEL)
	assert_eq(panel_box.border_color, PlaybookTheme.PANEL_EDGE)
	assert_eq(panel_box.border_width_left, PlaybookTheme.OUTLINE_MEDIUM)
	assert_eq(panel_box.border_width_top, PlaybookTheme.OUTLINE_MEDIUM)
	var close_button: Button = viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckClose")
	var close_box := close_button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(close_box.bg_color, PlaybookTheme.ARENA)
	assert_eq(close_box.border_color, PlaybookTheme.PANEL_EDGE)


func test_playbook_button_opens_the_viewer_with_the_match_deck() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	var game: GameState = match_scene.game
	assert_true(game.deck.size() > 0, "The match deck is the fixture.")
	_push_mouse_click(overlay.get_node("RosterBenchToggle"))
	await wait_process_frames(1)
	assert_true(overlay.is_open())

	var playbook := overlay.get_node("RosterModal/RosterFrame/RosterHeading/RosterPlaybook") as Button
	playbook.grab_focus()
	for pressed: bool in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = pressed
		viewport.push_input(enter)
	await wait_process_frames(1)
	var viewer: Control = overlay.get_node("DeckViewer")
	assert_true(viewer.is_open(), "Enter on the focused Playbook button opens the deck viewer.")
	assert_eq(viewer.row_count(), game.deck.size())
	var rows: Control = viewer.get_node("DeckModal/DeckFrame/DeckRowsScroll/DeckRows")
	assert_eq(_row_name(rows, 0), game.deck[0].display_name)
	assert_same(viewport.gui_get_focus_owner(), viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckClose"))


func test_escape_closes_the_viewer_but_leaves_the_roster_open() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	_push_mouse_click(overlay.get_node("RosterBenchToggle"))
	await wait_process_frames(1)
	_push_mouse_click(overlay.get_node("RosterModal/RosterFrame/RosterHeading/RosterPlaybook"))
	await wait_process_frames(1)
	var viewer: Control = overlay.get_node("DeckViewer")
	assert_true(viewer.is_open())

	viewport.push_input(_escape())
	await wait_process_frames(1)
	assert_false(viewer.is_open(), "Escape closes the deck viewer.")
	assert_true(overlay.is_open(), "Escape leaves the roster modal open.")
	assert_false(match_scene.get_node("%Pause").is_open(), "Escape did not open the pause overlay.")


func test_click_off_the_viewer_closes_it() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	_push_mouse_click(overlay.get_node("RosterBenchToggle"))
	await wait_process_frames(1)
	_push_mouse_click(overlay.get_node("RosterModal/RosterFrame/RosterHeading/RosterPlaybook"))
	await wait_process_frames(1)
	var viewer: Control = overlay.get_node("DeckViewer")
	assert_true(viewer.is_open())

	_push_click_at(viewport, Vector2(12, 12))
	await wait_process_frames(1)
	assert_false(viewer.is_open(), "Clicking off the viewer closes it.")
	assert_true(overlay.is_open(), "Clicking off leaves the roster modal open.")


func test_viewer_fits_inside_the_viewport_at_both_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
		_push_mouse_click(overlay.get_node("RosterBenchToggle"))
		await wait_process_frames(1)
		_push_mouse_click(overlay.get_node("RosterModal/RosterFrame/RosterHeading/RosterPlaybook"))
		await wait_process_frames(1)
		var viewer: Control = overlay.get_node("DeckViewer")
		assert_true(viewer.is_open(), str(viewport_size))
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var modal: Control = viewer.get_node("DeckModal")
		assert_true(bounds.encloses(modal.get_global_rect()), "Deck modal fits at %s." % viewport_size)
		var close_button: Control = viewer.get_node("DeckModal/DeckFrame/DeckHeading/DeckClose")
		assert_true(bounds.encloses(close_button.get_global_rect()), "Close fits at %s." % viewport_size)
		viewer.close_deck()


func _play(display_name: String, description: String, cost: int, points: int, heat_check: bool) -> Play:
	var play := Play.new()
	play.display_name = display_name
	play.description = description
	play.call_cost = cost
	play.points = points
	play.is_heat_check = heat_check
	return play


func _row_name(rows: Control, index: int) -> String:
	return (rows.get_child(index).get_node("DeckRowBody/DeckRowTop/DeckRowName") as Label).text


func _row_meta(rows: Control, index: int) -> String:
	return (rows.get_child(index).get_node("DeckRowBody/DeckRowTop/DeckRowMeta") as Label).text


func _row_effect(rows: Control, index: int) -> String:
	return (rows.get_child(index).get_node("DeckRowBody/DeckRowEffect") as Label).text


func _row_tag(rows: Control, index: int) -> String:
	var tag := rows.get_child(index).get_node_or_null("DeckRowBody/DeckRowTop/DeckRowTag") as Label
	return tag.text if tag != null else ""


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
