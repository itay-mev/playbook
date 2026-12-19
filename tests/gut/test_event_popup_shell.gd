extends GutTest

const HomeScene := preload("res://scenes/home.tscn")
const HomeScript := preload("res://scripts/home.gd")

enum Event { FREE_AGENT, TRADE, CAMP }

var _save_directory: String


func before_each() -> void:
	_save_directory = "user://gut_event_popup_%d" % Time.get_ticks_usec()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_directory.path_join("slot_1.json")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_directory))


func test_free_agent_backdrop_dismissal_skips_signing() -> void:
	await _verify_event(Event.FREE_AGENT, "Free agent offer", "PlayerCard", CampaignRun.ActStop.TOURNAMENT)


func test_end_of_act_trade_skip_dismisses_without_replacing_a_player() -> void:
	await _verify_event(Event.TRADE, "End-of-Act Trade", "Prospects", CampaignRun.ActStop.TRYOUTS)


func test_training_camp_escape_dismisses_without_granting_a_reward() -> void:
	await _verify_event(Event.CAMP, "Training Camp", "EventContent", CampaignRun.ActStop.HARD)


func _verify_event(event: Event, title: String, event_control: String, next_stop: CampaignRun.ActStop) -> void:
	var run := _campaign_before_event(event)
	assert_eq(run.save_to_slot(0), OK)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var home := HomeScene.instantiate() as HomeScript
	home.campaign_save_directory = _save_directory
	viewport.add_child(home)
	home._on_campaign_ready(run)
	if event == Event.CAMP:
		var itinerary := home._active_content as ActItineraryView
		assert_not_null(itinerary)
		home.preferences.bus_travel_fast = true
		itinerary._advance_button.pressed.emit()
		var travel := home._active_content as BusTravelView
		travel.set_process(false)
		travel._process(0.5)

	var popup := home._active_content as EventPopupShell
	assert_not_null(popup, "%s opens in the shared shell." % title)
	if popup == null:
		return
	_check_shell(popup, title)
	var content := popup.find_child(event_control, true, false)
	assert_not_null(content)
	if event == Event.CAMP:
		assert_eq((content.get_child(0) as Label).text, "Choose one training reward.")
	_check_fade(popup, 0.0, 0.75, 1.0)
	await get_tree().process_frame
	await get_tree().process_frame

	var before := run.to_dictionary()
	watch_signals(popup)
	match event:
		Event.FREE_AGENT:
			_click(viewport, Vector2(12, 12))
		Event.TRADE:
			var skip := popup.find_child("Skip", true, false) as Button
			_click(viewport, skip.get_global_rect().get_center())
		Event.CAMP:
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			viewport.push_input(escape)

	assert_true(popup.is_closing(), "The input starts the common close animation.")
	if not popup.is_closing():
		return
	assert_signal_not_emitted(popup, "closed")
	assert_same(home._active_content, popup, "The new screen waits for the close animation.")
	_check_fade(popup, 1.0, 0.25, 0.0)
	assert_signal_emit_count(popup, "closed", 1)
	assert_true(home._active_content is ActItineraryView)
	assert_eq(run.next_act_stop(), next_stop)

	var after := run.to_dictionary()
	var restored := CampaignRun.new()
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_eq(restored.next_act_stop(), next_stop)
	assert_false(restored.has_between_match_event())
	assert_false(restored.has_training_camp())
	assert_eq(restored.training_camp_heat_stage(), 0)
	var persisted := restored.to_dictionary()
	for field: String in ["roster", "bench", "player_appearances", "deck_plays"]:
		assert_eq(after[field], before[field], "%s preserves %s." % [title, field])
		assert_eq(persisted[field], before[field], "%s persists unchanged %s." % [title, field])
	await get_tree().process_frame


func _campaign_before_event(event: Event) -> CampaignRun:
	var run := CampaignRun.new(null, 6031)
	run.save_directory = _save_directory
	run.begin_new_campaign()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.record_result(0, 55 if event == Event.FREE_AGENT else 80, 60), OK)
	if event == Event.FREE_AGENT:
		assert_eq(run.record_result(0, 80, 60), OK)
		assert_true(run.has_free_agent_offer())
		return run
	if event == Event.CAMP:
		if run.has_between_match_event():
			assert_eq(run.skip_between_match_event(), OK)
		assert_true(run.has_training_camp())
		return run
	if run.has_between_match_event():
		assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.resolve_training_camp(CampaignRun.CampChoice.SKIP), OK)
	assert_eq(run.record_result(0, 80, 60), OK)
	if run.has_between_match_event():
		assert_eq(run.skip_between_match_event(), OK)
	for round_index: int in CampaignRun.ROUND_COUNT:
		assert_eq(run.record_result(round_index, 80, 60), OK)
	assert_true(run.is_end_act_trade_offer())
	return run


func _check_shell(popup: EventPopupShell, title: String) -> void:
	assert_true(popup.get_node("ArenaBackdrop") is ArenaBackdrop)
	assert_eq((popup.get_node("EventBackdropDim") as ColorRect).color, PlaybookTheme.BACKDROP)
	var modal := popup.find_child("EventModal", true, false) as PanelContainer
	var panel := modal.get_theme_stylebox("panel")
	var roster_panel := RosterRecoveryOverlay.roster_modal_box()
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_eq(panel.get_margin(side), roster_panel.get_margin(side))
	if panel is StyleBoxTexture:
		assert_eq((panel as StyleBoxTexture).texture.resource_path,
			"res://assets/sprites/portraits/event_shell.png")
	else:
		assert_true(panel is StyleBoxFlat)
		assert_eq((panel as StyleBoxFlat).bg_color, roster_panel.bg_color)
		assert_eq((panel as StyleBoxFlat).border_color, roster_panel.border_color)
		assert_eq((panel as StyleBoxFlat).border_width_left, roster_panel.border_width_left)
	var heading := popup.find_child("Title", true, false) as Label
	assert_eq(heading.text, title)
	assert_eq(heading.get_theme_font_size("font_size"), PlaybookTheme.FONT_TITLE)


func _check_fade(popup: EventPopupShell, initial: float, midpoint: float, finish: float) -> void:
	var fade := popup._tween
	fade.pause()
	assert_almost_eq(popup.modulate.a, initial, 0.001)
	assert_between(EventPopupShell.FADE_DURATION, 0.15, 0.25)
	fade.custom_step(EventPopupShell.FADE_DURATION * 0.5)
	assert_almost_eq(popup.modulate.a, midpoint, 0.001)
	fade.custom_step(EventPopupShell.FADE_DURATION * 0.5 + 0.01)
	assert_almost_eq(popup.modulate.a, finish, 0.001)


func _click(viewport: Viewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.pressed = true
	viewport.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	viewport.push_input(release, true)
