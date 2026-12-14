class_name ActItineraryView
extends Control

signal advance_requested
signal back_requested

const PauseScene := preload("res://scenes/pause_overlay.tscn")
const StateFeedback := preload("res://scripts/presentation/button_state_feedback.gd")
const Stop := CampaignRun.ActStop
const STOP_NAMES := {
	Stop.DRAFT: "Draft", Stop.TRYOUTS: "Tryouts", Stop.EASY: "Easy Lead-In",
	Stop.CAMP: "Training Camp", Stop.HARD: "Hard Lead-In", Stop.TOURNAMENT: "Tournament",
}

var run: CampaignRun
var preferences: CoachPreferences
var _advance_button: Button
var _pause: PauseOverlay


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = PlaybookTheme.ARENA
	_place(self, backdrop, Rect2(0, 0, 1, 1))
	_label(self, "ActNumber", "ACT %d OF %d" % [run.current_act() + 1, CampaignRun.ACT_COUNT],
		Rect2(0.06, 0.075, 0.8, 0.05), 25, PlaybookTheme.HEAT)
	_label(self, "Title", "Road to the tournament", Rect2(0.055, 0.117, 0.89, 0.105), 58)
	var active := run.next_act_stop()
	_build_route(active)
	_build_destination(active)
	_pause = PauseScene.instantiate() as PauseOverlay
	_pause.name = "Pause"
	_pause.preferences = preferences
	_pause.exit_requested.connect(func() -> void: back_requested.emit())
	_pause.resumed.connect(func() -> void: _advance_button.grab_focus())
	add_child(_pause)
	_advance_button.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open_pause()


func open_pause() -> void:
	_pause.open_pause()


func _build_route(active: CampaignRun.ActStop) -> void:
	var route := _panel(self, Rect2(0.046, 0.258, 0.908, 0.35),
		PlaybookTheme.ARENA_PANEL, PlaybookTheme.PANEL_EDGE, 16)
	var first_stop := Stop.DRAFT if run.current_act() == 0 else Stop.TRYOUTS
	var stops: Array[CampaignRun.ActStop] = [first_stop, Stop.EASY, Stop.CAMP, Stop.HARD, Stop.TOURNAMENT]
	var active_index := stops.find(active)
	var path := ColorRect.new()
	path.color = PlaybookTheme.ARENA_LINE
	_place(route, path, Rect2(0.1, 0.318, 0.8, 0.027))
	if active_index > 0:
		var visited := ColorRect.new()
		visited.color = PlaybookTheme.ACCENT_DARK
		_place(route, visited, Rect2(0.1, 0.318, active_index * 0.2, 0.027))
	for index: int in stops.size():
		var stop := stops[index]
		var center := (float(index) + 0.5) / stops.size()
		var current := stop == active
		if current:
			_panel(route, Rect2(center - 0.085, 0.16, 0.17, 0.70),
				PlaybookTheme.CARD_DARK, PlaybookTheme.ACCENT_DARK, 12)
		var marker_color := PlaybookTheme.ACCENT if current else (
			PlaybookTheme.ACCENT_DARK if index < active_index else PlaybookTheme.ARENA_LINE)
		_panel(route, Rect2(center - 0.008, 0.282, 0.016, 0.087), marker_color,
			PlaybookTheme.HEAT if current else PlaybookTheme.PANEL_EDGE.lightened(0.25), 5)
		var label_name := String(STOP_NAMES[stop]).replace(" ", "").replace("-", "")
		_label(route, label_name, STOP_NAMES[stop], Rect2(center - 0.095, 0.455, 0.19, 0.15), 27,
			PlaybookTheme.TEXT_ON_DARK, true)
		_label(route, label_name + "Status", _stop_status(stop, current, index < active_index),
			Rect2(center - 0.095, 0.625, 0.19, 0.15), 23,
			PlaybookTheme.HEAT if current else PlaybookTheme.ARENA_MUTED, true)


func _stop_status(stop: CampaignRun.ActStop, current: bool, visited: bool) -> String:
	if current:
		return "Next stop"
	if stop == Stop.TOURNAMENT:
		return "%d rounds" % CampaignRun.ROUND_COUNT
	if not visited:
		return "Upcoming"
	if stop == Stop.EASY or stop == Stop.HARD:
		var result := run.lead_in_result("easy" if stop == Stop.EASY else "hard")
		if not result.is_empty():
			return "%s %d–%d" % ["Won" if result.player_score > result.opponent_score else "Lost",
				int(result.player_score), int(result.opponent_score)]
	if stop == Stop.CAMP:
		var easy := run.lead_in_result("easy")
		if not easy.is_empty() and easy.player_score < easy.opponent_score:
			return "Skipped"
	return "Complete"


func _build_destination(active: CampaignRun.ActStop) -> void:
	var destination := _panel(self, Rect2(0.046, 0.65, 0.908, 0.23),
		PlaybookTheme.ARENA_PANEL, PlaybookTheme.PANEL_EDGE, 16)
	var detail: String
	var action: String
	match active:
		Stop.CAMP:
			detail = "Train one player, run a team drill, or skip."
			action = "Enter Training Camp"
		Stop.TRYOUTS:
			detail = "Choose up to two prospects."
			action = "Open Tryouts"
		Stop.TOURNAMENT:
			detail = "%d single-elimination rounds" % CampaignRun.ROUND_COUNT
			action = "Enter Tournament"
		_:
			detail = "%s  ·  Opponent OVR %d" % [run.encounter_opponent_name(), run.encounter_strength()]
			action = "Play " + String(STOP_NAMES[active])
	_label(destination, "NextStopTag", "NEXT STOP", Rect2(0.027, 0.12, 0.65, 0.18), 22, PlaybookTheme.HEAT)
	_label(destination, "NextStop", STOP_NAMES[active], Rect2(0.023, 0.29, 0.69, 0.32), 42)
	_label(destination, "NextStopDetail", detail, Rect2(0.027, 0.65, 0.68, 0.20), 23, PlaybookTheme.ARENA_MUTED)
	_advance_button = Button.new()
	_advance_button.name = "Advance"
	_advance_button.text = action
	_advance_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_advance_button.add_theme_font_override("font", PlaybookTheme.DISPLAY_FONT)
	_advance_button.add_theme_font_size_override("font_size", 27)
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_advance_button.add_theme_color_override(state, PlaybookTheme.TEXT_ON_DARK)
	var primary := PlaybookTheme.primary_button_box()
	var hover := primary.duplicate() as StyleBoxFlat
	hover.bg_color = PlaybookTheme.ACCENT_HOVER
	_advance_button.add_theme_stylebox_override("normal", primary)
	_advance_button.add_theme_stylebox_override("hover", hover)
	_advance_button.add_theme_stylebox_override("pressed", primary)
	_advance_button.pressed.connect(func() -> void: advance_requested.emit())
	_place(destination, _advance_button, Rect2(0.719, 0.32, 0.254, 0.40))
	var feedback := StateFeedback.new()
	add_child(feedback)
	feedback.configure_buttons([_advance_button])


func _panel(parent: Control, area: Rect2, fill: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel", style)
	_place(parent, panel, area)
	return panel


func _label(parent: Control, node_name: String, copy: String, area: Rect2, font_size: int,
		color: Color = PlaybookTheme.TEXT_ON_DARK, centered := false) -> void:
	var label := Label.new()
	label.name = node_name
	label.text = copy
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", PlaybookTheme.DISPLAY_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_place(parent, label, area)


func _place(parent: Control, child: Control, area: Rect2) -> void:
	parent.add_child(child)
	child.anchor_left = area.position.x
	child.anchor_top = area.position.y
	child.anchor_right = area.end.x
	child.anchor_bottom = area.end.y
	child.offset_left = 0.0
	child.offset_top = 0.0
	child.offset_right = 0.0
	child.offset_bottom = 0.0
	if not child is Button:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
