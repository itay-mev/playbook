extends GutTest
## Interaction and visual-state regressions for issues #221 and #305.

const Home := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")
const Run := preload("res://scripts/campaign_run.gd")
const BracketScreen := preload("res://scenes/campaign_bracket.tscn")

var _settings_path: String
var _campaign_path: String


func before_each() -> void:
	_settings_path = "user://gut_issue_221_%s.cfg" % Time.get_ticks_usec()
	_campaign_path = _settings_path.get_basename() + "_campaign"


func after_each() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	var campaign_dir := DirAccess.open(_campaign_path)
	if campaign_dir != null:
		for filename: String in campaign_dir.get_files():
			campaign_dir.remove(filename)
		DirAccess.remove_absolute(_campaign_path)


func test_mouse_activation_clears_focus_ring_and_keyboard_restores_it() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	await wait_process_frames(1)
	var play := app.get_node("%Play") as Button
	var feedback := app.get_node("ButtonStateFeedback")
	assert_eq(play.focus_mode, Control.FOCUS_ALL, "Keyboard navigation remains enabled")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	feedback._on_button_gui_input(click, play)
	assert_true(play.get_theme_stylebox("focus") is StyleBoxEmpty,
		"Mouse activation does not leave a keyboard focus ring")
	feedback._restore_keyboard_focus_style()
	assert_false(play.get_theme_stylebox("focus") is StyleBoxEmpty,
		"Keyboard activation restores a visible focus keyline")


func test_disabled_bracket_nodes_are_static_and_only_next_match_is_focusable() -> void:
	var run := Run.new(null, 221)
	run.begin_draft()
	assert_eq(run.record_result(0, 80, 70), OK)
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	var active := screen._round_buttons[1][0] as Button
	var completed := screen._round_buttons[0][0] as Button
	var future := screen._round_buttons[2][0] as Button
	assert_false(active.disabled)
	assert_eq(active.focus_mode, Control.FOCUS_ALL)
	assert_true(completed.disabled)
	assert_eq(completed.focus_mode, Control.FOCUS_NONE)
	var completed_style := completed.get_theme_stylebox("disabled") as StyleBoxFlat
	assert_eq(completed_style.bg_color, PlaybookTheme.PAPER,
		"Completed scores remain readable static cards")
	assert_eq(completed_style.border_color, PlaybookTheme.INK,
		"Completed scores do not carry the progression highlight")
	assert_true(future.disabled)
	assert_eq(future.focus_mode, Control.FOCUS_NONE)
	assert_eq((future.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color,
		PlaybookTheme.ARENA_PANEL, "Future nodes use a muted static surface")


func test_replace_slot_overlay_names_each_slot_and_preserves_saves() -> void:
	var saved_contents: Array[String] = []
	for slot: int in Run.SLOT_COUNT:
		var saved := Run.new(null, 221 + slot)
		saved.save_directory = _campaign_path
		saved.begin_draft()
		for pick: int in saved.draft_candidates.size():
			assert_eq(saved.choose_draft_candidate(0), OK)
		assert_eq(saved.save_to_slot(slot), OK)
		saved_contents.append(FileAccess.get_file_as_string(saved._slot_path(slot)))

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	viewport.add_child(app)
	app._show_campaign()
	await wait_process_frames(2)
	var screen = app._active_content
	var overlay := screen._overwrite_dimmer as ColorRect
	var panel := overlay.find_child("OverwritePanel", true, false) as PanelContainer
	var title := panel.find_child("Title", true, false) as Label
	var divider := panel.find_child("Divider", true, false) as ColorRect
	var warning := panel.find_child("Warning", true, false) as Label
	var cancel := panel.find_child("Cancel", true, false) as Button
	var replace := panel.find_child("Replace", true, false) as Button
	var actions: Array[Node] = screen._slot_screen.find_children("*", "Button", true, false)
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(style.bg_color, PlaybookTheme.ARENA_PANEL)
	assert_eq(style.bg_color.a, 1.0)
	assert_gt(style.corner_radius_top_left, 0)
	assert_eq(title.text, "Replace campaign slot?")
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(cancel.text, "Cancel")
	assert_eq(replace.text, "Replace run")
	assert_eq(panel.find_children("*", "Button", true, false).size(), 2,
		"The overlay only provides Cancel and Replace run")
	_assert_brightness_only(cancel, PlaybookTheme.ARENA)
	_assert_brightness_only(replace, PlaybookTheme.ACCENT)

	for slot: int in Run.SLOT_COUNT:
		var new_draft := actions[slot * 2 + 1] as Button
		_click_at(viewport, new_draft.get_global_rect().get_center())
		await wait_process_frames(2)
		assert_true(overlay.visible, "Occupied Slot %d prompts before replacement" % (slot + 1))
		assert_eq(warning.text,
			"This replaces the saved run in Slot %d. All progress made in Slot %d will be lost."
			% [slot + 1, slot + 1])
		assert_eq(warning.get_line_count(), 2, "The compact warning wraps within its column")
		assert_same(viewport.gui_get_focus_owner(), cancel, "Cancel gets first focus")
		assert_lte(title.get_global_rect().end.y, divider.get_global_rect().position.y)
		assert_lt(divider.get_global_rect().end.y, warning.get_global_rect().position.y)
		assert_eq(divider.get_global_rect().position.x, panel.get_global_rect().position.x)
		assert_eq(divider.get_global_rect().end.x, panel.get_global_rect().end.x)
		assert_eq(divider.size.y, float(style.border_width_top))
		assert_eq(divider.color, style.border_color)
		var action_center := (cancel.get_global_rect().position.x + replace.get_global_rect().end.x) * 0.5
		assert_almost_eq(action_center, panel.get_global_rect().get_center().x, 1.0,
			"Cancel and Replace run are centered as a group")
		assert_lte(warning.get_global_rect().end.y, cancel.get_global_rect().position.y)
		assert_lte(cancel.get_global_rect().end.x, replace.get_global_rect().position.x)
		match slot:
			0:
				# Tab and Shift+Tab wrap between only the two modal actions.
				_key(viewport, KEY_TAB)
				assert_same(viewport.gui_get_focus_owner(), replace)
				_key(viewport, KEY_TAB)
				assert_same(viewport.gui_get_focus_owner(), cancel)
				_key(viewport, KEY_TAB, true)
				assert_same(viewport.gui_get_focus_owner(), replace)
				_key(viewport, KEY_UP)
				assert_same(viewport.gui_get_focus_owner(), replace)
				_key(viewport, KEY_ESCAPE)
			1:
				_click_at(viewport, title.get_global_rect().get_center())
				assert_true(overlay.visible, "A click inside the panel does not dismiss it")
				_click_at(viewport, Vector2(12, 12))
			2:
				_click_at(viewport, cancel.get_global_rect().get_center())
		assert_false(overlay.visible)
		assert_eq(screen._pending_overwrite, -1)
		assert_same(app._active_content, screen, "Dismissal stays on the slot screen")
		assert_same(viewport.gui_get_focus_owner(), new_draft, "Focus returns to the invoking action")

	var third_draft := actions[5] as Button
	_click_at(viewport, third_draft.get_global_rect().get_center())
	await wait_process_frames(2)
	_key(viewport, KEY_ENTER)
	assert_false(overlay.visible, "Enter on the default Cancel safely dismisses the warning")
	assert_eq(screen._slot, -1)
	_click_at(viewport, third_draft.get_global_rect().get_center())
	await wait_process_frames(2)
	_click_at(viewport, replace.get_global_rect().get_center())
	assert_false(overlay.visible)
	assert_true(screen._coach_screen.visible)
	assert_eq(screen._slot, 2, "Replace opens a new draft for the confirmed slot")
	for slot: int in Run.SLOT_COUNT:
		var path := _campaign_path.path_join("slot_%d.json" % (slot + 1))
		assert_eq(FileAccess.get_file_as_string(path), saved_contents[slot],
			"Original save data stays intact until the new draft is complete")

	var coach := screen._coach_screen.find_children("*", "Button", true, false)[0] as Button
	coach.pressed.emit()
	for pick: int in screen._run.draft_candidates.size():
		screen._candidate_buttons[0].pressed.emit()
	for slot: int in Run.SLOT_COUNT - 1:
		var path := _campaign_path.path_join("slot_%d.json" % (slot + 1))
		assert_eq(FileAccess.get_file_as_string(path), saved_contents[slot], "Other slots stay intact")
	var replacement := Run.new()
	replacement.save_directory = _campaign_path
	assert_eq(replacement.load_from_slot(2), OK)
	assert_true(replacement.orchestrated_campaign, "The completed new campaign replaces Slot 3")
	await wait_process_frames(1)


func test_tournament_itinerary_uses_upcoming_until_it_is_the_next_stop() -> void:
	var run := Run.new(null, 305)
	run.begin_new_campaign()
	var itinerary := ActItineraryView.new()
	itinerary.run = run
	itinerary.preferences = Preferences.new(_settings_path)
	add_child_autofree(itinerary)
	var tournament := itinerary.find_child("TournamentStatus", true, false) as Label
	assert_eq(tournament.text, "Upcoming")

	run.match_phase = "bracket"
	var current := ActItineraryView.new()
	current.run = run
	current.preferences = itinerary.preferences
	add_child_autofree(current)
	tournament = current.find_child("TournamentStatus", true, false) as Label
	assert_eq(tournament.text, "Next stop")


func _assert_brightness_only(button: Button, fill: Color) -> void:
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	var hover := button.get_theme_stylebox("hover") as StyleBoxFlat
	var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_eq(normal.bg_color, fill)
	assert_gt(hover.bg_color.get_luminance(), normal.bg_color.get_luminance())
	assert_lt(pressed.bg_color.get_luminance(), normal.bg_color.get_luminance())
	assert_eq(hover.border_color, normal.border_color)
	assert_eq(pressed.border_color, normal.border_color)
	assert_true(button.get_theme_stylebox("focus") is StyleBoxEmpty)
	assert_eq(button.scale, Vector2.ONE)


func _key(viewport: Viewport, key: Key, shift := false) -> void:
	var press := InputEventKey.new()
	press.keycode = key
	press.shift_pressed = shift
	press.pressed = true
	viewport.push_input(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	viewport.push_input(release)


func _click_at(viewport: Viewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = position
	click.pressed = true
	viewport.push_input(click, true)
	var release := click.duplicate() as InputEventMouseButton
	release.pressed = false
	viewport.push_input(release, true)
