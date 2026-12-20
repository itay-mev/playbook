class_name ActItineraryView
extends Control

signal advance_requested
signal back_requested

const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const OFFICE_PATH := "res://assets/sprites/backdrops/coach_office.png"
const PauseScene := preload("res://scenes/pause_overlay.tscn")
const StateFeedback := preload("res://scripts/presentation/button_state_feedback.gd")
const Stop := CampaignRun.ActStop
const STOP_NAMES := {
	Stop.DRAFT: "Draft", Stop.TRYOUTS: "Tryouts", Stop.EASY: "Conference Match",
	Stop.CAMP: "Training Camp", Stop.HARD: "Conference Match", Stop.TOURNAMENT: "Tournament",
}
const STOP_NODE_NAMES := {
	Stop.DRAFT: "Draft", Stop.TRYOUTS: "Tryouts", Stop.EASY: "EasyLeadIn",
	Stop.CAMP: "TrainingCamp", Stop.HARD: "HardLeadIn", Stop.TOURNAMENT: "Tournament",
}

var run: CampaignRun
var preferences: CoachPreferences
var _advance_button: Button
var _pause: PauseOverlay


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_add_office_backdrop()
	var tint := PlaybookTheme.add_menu_tint(self)
	_label(self, "ActNumber", "ACT %d OF %d" % [run.current_act() + 1, CampaignRun.ACT_COUNT],
		Rect2(0.049, 0.075, 0.8, 0.075), 46, PlaybookTheme.HEAT)
	var active := run.next_act_stop()
	var current_stop := _build_route(active)
	_build_destination(active)
	var feedback := StateFeedback.new()
	add_child(feedback)
	feedback.configure_buttons([_advance_button, current_stop])
	_pause = PauseScene.instantiate() as PauseOverlay
	_pause.name = "Pause"
	_pause.preferences = preferences
	_pause.exit_requested.connect(func() -> void: back_requested.emit())
	_pause.resumed.connect(func() -> void: _advance_button.grab_focus())
	add_child(_pause)
	_pause.visibility_changed.connect(func() -> void: tint.visible = not _pause.visible)
	_advance_button.grab_focus()


func _add_office_backdrop() -> void:
	var backing := ColorRect.new()
	backing.color = PlaybookTheme.ARENA
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var office := TextureRect.new()
	office.name = "CoachOffice"
	office.texture = OptionalSpriteSheet.load_texture(OFFICE_PATH, Vector2i(1152, 648))
	office.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	office.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.add_child(office)
	office.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open_pause()


func open_pause() -> void:
	_pause.open_pause()


func _build_route(active: CampaignRun.ActStop) -> Button:
	var route := _panel(self, Rect2(0.045, 0.198, 0.91, 0.355),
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
	var current_stop: Button
	for index: int in stops.size():
		var stop := stops[index]
		var center := (float(index) + 0.5) / stops.size()
		var current := stop == active
		if current:
			current_stop = _build_current_stop(route, center, STOP_NAMES[stop])
		var marker_color := PlaybookTheme.ACCENT if current else (
			PlaybookTheme.ACCENT_DARK if index < active_index else PlaybookTheme.ARENA_LINE)
		_panel(route, Rect2(center - 0.0085, 0.292, 0.017, 0.078), marker_color,
			PlaybookTheme.HEAT if current else PlaybookTheme.PANEL_EDGE, 5)
		var label_name: String = STOP_NODE_NAMES[stop]
		_label(route, label_name, STOP_NAMES[stop], Rect2(center - 0.097, 0.46, 0.194, 0.15), 26,
			PlaybookTheme.TEXT_ON_DARK, true)
		_label(route, label_name + "Status", _stop_status(stop, current, index < active_index),
			Rect2(center - 0.097, 0.62, 0.194, 0.15), 22,
			PlaybookTheme.HEAT if current else PlaybookTheme.ARENA_MUTED, true)
	return current_stop


func _build_current_stop(route: Panel, center: float, stop_name: String) -> Button:
	var tile := Button.new()
	tile.name = "CurrentStop"
	tile.accessibility_name = "Go to " + stop_name
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.add_theme_stylebox_override("normal",
		_panel_style(PlaybookTheme.CARD_DARK, PlaybookTheme.ACCENT, 13))
	tile.add_theme_stylebox_override("hover",
		_panel_style(PlaybookTheme.ARENA_HOVER, PlaybookTheme.ACCENT, 13))
	tile.add_theme_stylebox_override("pressed", tile.get_theme_stylebox("normal"))
	var focus := _panel_style(Color.TRANSPARENT, PlaybookTheme.HEAT, 13)
	tile.add_theme_stylebox_override("focus", focus)
	tile.pressed.connect(_advance)
	_place(route, tile, Rect2(center - 0.096, 0.139, 0.192, 0.722))
	return tile


func _stop_status(stop: CampaignRun.ActStop, current: bool, visited: bool) -> String:
	if current:
		return "Next stop"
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
	var destination := _panel(self, Rect2(0.045, 0.593, 0.91, 0.228),
		PlaybookTheme.ARENA_PANEL, PlaybookTheme.PANEL_EDGE, 16)
	var detail: String
	match active:
		Stop.CAMP:
			detail = "Train one player, run a team drill, or skip."
		Stop.TRYOUTS:
			detail = "Choose up to two prospects."
		Stop.TOURNAMENT:
			detail = "%d single-elimination rounds" % CampaignRun.ROUND_COUNT
		_:
			detail = "Opponent OVR %d" % run.encounter_strength()
	_label(destination, "NextStop", STOP_NAMES[active], Rect2(0.029, 0.21, 0.69, 0.32), 44)
	_label(destination, "NextStopDetail", detail, Rect2(0.029, 0.56, 0.68, 0.20), 26, PlaybookTheme.ARENA_MUTED)
	_advance_button = Button.new()
	_advance_button.name = "Advance"
	_advance_button.text = "Go"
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
	_advance_button.pressed.connect(_advance)
	_place(destination, _advance_button, Rect2(0.775, 0.284, 0.187, 0.432))


func _advance() -> void:
	advance_requested.emit()


func _panel(parent: Control, area: Rect2, fill: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _panel_style(fill, edge, radius))
	_place(parent, panel, area)
	return panel


func _panel_style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style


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
