extends Control

signal appearance_changed
signal back_requested
signal start_requested

const Appearances := preload("res://scripts/starter_appearances.gd")
const Catalog := preload("res://scripts/player_appearance_catalog.gd")
const Sprite := preload("res://scenes/previews/player_variation_sprite.gd")

const BACKGROUND := Color("#10191d")
const PANEL := Color("#162326")
const INSET := Color("#1b2c2e")
const BORDER := Color("#344744")
const INK := Color("#fff0d5")
const MUTED := Color("#aebeb5")
const ACCENT := Color("#efd189")
const BLUE := Color("#7bb6e9")
const FLOOR_MARK := Color("#e8bc89")
const FLOOR := Rect2(54, 157, 608, 356)
const BOARDS := [
	Color("#ae7853"), Color("#b07a54"), Color("#b68058"), Color("#b47e56"),
	Color("#b78058"), Color("#ae7854"), Color("#b17a54"), Color("#b98159"),
]
const STATIONS: Array[Vector2] = [
	Vector2(153, 323), Vector2(245, 413), Vector2(352, 317),
	Vector2(484, 420), Vector2(566, 295),
]
const POSITIONS: Array[String] = ["PG", "SG", "SF", "PF", "C"]
const NUMBERS: Array[int] = [4, 12, 21, 33, 45]
const HOME_KIT := 0
const FIELD_LABELS: Array[String] = [
	"Skin tone", "Hair style", "Hair color", "Body build", "Socks", "Shoes",
]
const POSE_NAMES: Array[String] = ["Ready", "Moving", "Shot"]

enum Mode { PREVIEW, SETTINGS, CAMPAIGN_ENTRY }

var mode := Mode.PREVIEW
var appearances := Appearances.new()
var _selected := 0
var _pose := Sprite.Pose.READY
var _starters: Array[Button] = []
var _poses: Array[Button] = []
var _editors: Array[OptionButton] = []


func _ready() -> void:
	theme = _make_theme()
	if mode != Mode.PREVIEW:
		var back_x := 812.0 if mode == Mode.CAMPAIGN_ENTRY else 996.0
		var back := _add_button("Back", "Back", Rect2(back_x, 39, 118, 40))
		if mode == Mode.CAMPAIGN_ENTRY:
			back.tooltip_text = "Discard lineup edits and return to Home"
		back.pressed.connect(back_requested.emit)
	for starter: int in Appearances.STARTER_COUNT:
		var button := _add_button(
			"Starter%d" % (starter + 1), "%s    #%d" % [POSITIONS[starter], NUMBERS[starter]],
			Rect2(54 + starter * 124, 539, 112, 36)
		)
		button.toggle_mode = true
		button.pressed.connect(_select_starter.bind(starter))
		_starters.append(button)
		var marker := _add_button(
			"Court%d" % (starter + 1), "", Rect2(STATIONS[starter] - Vector2(32, 42), Vector2(64, 75))
		)
		marker.focus_mode = Control.FOCUS_NONE
		marker.tooltip_text = "%s · #%d" % [POSITIONS[starter], NUMBERS[starter]]
		var transparent := StyleBoxEmpty.new()
		for state: String in ["normal", "pressed", "focus"]:
			marker.add_theme_stylebox_override(state, transparent)
		marker.add_theme_stylebox_override("hover", _box(Color.TRANSPARENT, ACCENT))
		marker.pressed.connect(_select_starter.bind(starter))

	for index: int in POSE_NAMES.size():
		var pose_button := _add_button(
			POSE_NAMES[index], POSE_NAMES[index], Rect2(733 + index * 121, 267, 116, 33)
		)
		pose_button.toggle_mode = true
		pose_button.pressed.connect(_select_pose.bind(index))
		_poses.append(pose_button)

	for index: int in Catalog.FIELDS.size():
		var field := Catalog.FIELDS[index]
		var editor := OptionButton.new()
		editor.name = field
		editor.position = Vector2(866, 323 + index * 36)
		editor.size = Vector2(228, 31)
		editor.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		editor.tooltip_text = FIELD_LABELS[index]
		if field == "hair_color":
			editor.tooltip_text = "Shaved keeps this color for the next hairstyle."
		var entries: Dictionary = appearances.catalog.options[field]
		for id: String in entries:
			editor.add_item(entries[id][0])
			editor.set_item_metadata(editor.item_count - 1, id)
		editor.item_selected.connect(_set_variant.bind(index))
		add_child(editor)
		_editors.append(editor)

	var reset := _add_button("ResetStarter", "Reset starter", Rect2(966, 553, 128, 33))
	reset.pressed.connect(_reset_starter)
	if mode == Mode.CAMPAIGN_ENTRY:
		var start := _add_button("StartGame", "Start Game 1", Rect2(942, 39, 172, 40))
		start.theme_type_variation = &"StartButton"
		start.pressed.connect(start_requested.emit)
	_refresh()
	if mode != Mode.PREVIEW:
		_starters[0].grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			var starter := int(event.keycode) - KEY_1
			_select_starter(starter)
			_starters[starter].grab_focus()
			get_viewport().set_input_as_handled()


func _select_starter(starter: int) -> void:
	_selected = starter
	_refresh()


func _select_pose(pose: Sprite.Pose) -> void:
	_pose = pose
	_refresh()


func _reset_starter() -> void:
	appearances.reset(_selected)
	_refresh()
	appearance_changed.emit()


func _set_variant(item: int, field_index: int) -> void:
	var id: String = _editors[field_index].get_item_metadata(item)
	appearances.set_id(_selected, Catalog.FIELDS[field_index], id)
	queue_redraw()
	appearance_changed.emit()


func _refresh() -> void:
	for starter: int in _starters.size():
		_starters[starter].set_pressed_no_signal(starter == _selected)
	for pose: int in _poses.size():
		_poses[pose].set_pressed_no_signal(pose == _pose)
	for field_index: int in _editors.size():
		var editor := _editors[field_index]
		var id := appearances.get_id(_selected, Catalog.FIELDS[field_index])
		for item: int in editor.item_count:
			if editor.get_item_metadata(item) == id:
				editor.select(item)
				break
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	draw_rect(Rect2(39, 33, 3, 47), ACCENT)
	_label(Vector2(54, 47), "PLAYBOOK", 13, ACCENT)
	_label(Vector2(52, 81), "Starting five", 36, INK)
	match mode:
		Mode.CAMPAIGN_ENTRY:
			_label(Vector2(364, 77), "Review your lineup for Game 1", 17)
		Mode.SETTINGS:
			_label(Vector2(364, 77), "Default lineup appearance", 17)
		Mode.PREVIEW:
			_label(Vector2(364, 77), "Sprite preview", 17)

	draw_style_box(_box(PANEL, BORDER), Rect2(39, 99, 638, 503))
	_label(Vector2(54, 134), "Your lineup at match scale", 18, INK)
	_draw_court()
	_draw_lineup()
	_label(Vector2(54, 591), "Select a starter on the floor or press 1–5.", 13)

	draw_style_box(_box(PANEL, BORDER), Rect2(700, 99, 414, 503))
	_draw_detail()


func _draw_court() -> void:
	draw_rect(FLOOR, BOARDS[0])
	for board: int in 38:
		var left := FLOOR.position.x + board * 16
		draw_rect(Rect2(left, FLOOR.position.y, 16, FLOOR.size.y), BOARDS[board % BOARDS.size()])
		for joint: int in 4:
			var top := FLOOR.position.y + 24 + board % 4 * 10 + joint * 85
			draw_rect(Rect2(left, top, 16, 1), Color("#81523765"))
	var center := Vector2(358, 201)
	draw_rect(Rect2(211, 158, 294, 128), Color("#824a3e"))
	draw_rect(Rect2(211, 159, 294, 127), FLOOR_MARK, false, 2)
	draw_arc(Vector2(358, 286), 56, 0.0, PI, 40, FLOOR_MARK, 2.0, true)
	draw_arc(center, 256, 0.0, PI, 96, FLOOR_MARK, 2.0, true)
	draw_line(Vector2(102, 158), Vector2(102, 201), FLOOR_MARK, 2.0)
	draw_line(Vector2(614, 158), Vector2(614, 201), FLOOR_MARK, 2.0)
	draw_arc(Vector2(358, 512), 60, PI, TAU, 40, FLOOR_MARK, 2.0, true)
	draw_rect(Rect2(55, 158, 606, 354), FLOOR_MARK, false, 2)
	draw_rect(Rect2(331, 181, 54, 4), INK)
	draw_arc(Vector2(358, 198), 11, 0.0, TAU, 24, Color("#f49d64"), 3.0, true)


func _draw_lineup() -> void:
	for starter: int in STATIONS.size():
		var anchor := STATIONS[starter]
		var selected := starter == _selected
		Sprite.draw_player(
			self, anchor, appearances, starter, HOME_KIT, NUMBERS[starter], _pose,
			starter > 2, selected
		)
		var badge := Rect2(anchor + Vector2(-25, 13), Vector2(50, 19))
		draw_rect(badge, ACCENT if selected else PANEL)
		_label(
			badge.position + Vector2(0, 14), POSITIONS[starter], 12,
			BACKGROUND if selected else INK, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x
		)


func _draw_detail() -> void:
	_label(Vector2(721, 133), "Starter appearance", 18, INK)
	draw_style_box(_box(INSET, BORDER), Rect2(721, 148, 373, 106))
	var anchor := Vector2(802, 231)
	Sprite.draw_player(
		self, anchor, appearances, _selected, HOME_KIT, NUMBERS[_selected], _pose,
		_selected > 2, true, 4
	)
	_label(Vector2(879, 196), "%s · #%d" % [POSITIONS[_selected], NUMBERS[_selected]], 22, INK)
	_label(Vector2(880, 218), "Home kit", 13, BLUE)
	draw_line(Vector2(721, 313), Vector2(1094, 313), BORDER)
	for index: int in FIELD_LABELS.size():
		_label(Vector2(733, 345 + index * 36), FIELD_LABELS[index], 16, INK)
	draw_line(Vector2(721, 540), Vector2(1094, 540), BORDER)


func _add_button(node_name: String, label: String, bounds: Rect2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.position = bounds.position
	button.size = bounds.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(button)
	return button


func _make_theme() -> Theme:
	var ui_theme := Theme.new()
	ui_theme.default_font = ThemeDB.fallback_font
	ui_theme.default_font_size = 16
	for type: String in ["Button", "OptionButton"]:
		ui_theme.set_color("font_color", type, MUTED)
		ui_theme.set_color("font_hover_color", type, INK)
		ui_theme.set_color("font_pressed_color", type, ACCENT)
		ui_theme.set_color("font_focus_color", type, INK)
		ui_theme.set_stylebox("normal", type, _box(INSET, BORDER))
		ui_theme.set_stylebox("hover", type, _box(Color("#2c403e"), Color("#668176")))
		ui_theme.set_stylebox("pressed", type, _box(Color("#34443b"), ACCENT))
		ui_theme.set_stylebox("focus", type, _box(Color.TRANSPARENT, INK))
	ui_theme.set_stylebox("panel", "PopupMenu", _box(PANEL, BORDER))
	ui_theme.set_stylebox("hover", "PopupMenu", _box(Color("#34443b"), ACCENT))
	ui_theme.set_color("font_color", "PopupMenu", INK)
	ui_theme.set_color("font_hover_color", "PopupMenu", ACCENT)
	ui_theme.set_constant("v_separation", "PopupMenu", 10)
	ui_theme.set_type_variation("StartButton", "Button")
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		ui_theme.set_color(state, "StartButton", BACKGROUND)
	ui_theme.set_stylebox("normal", "StartButton", _box(ACCENT, ACCENT))
	ui_theme.set_stylebox("hover", "StartButton", _box(Color("#ffe2a4"), ACCENT))
	ui_theme.set_stylebox("pressed", "StartButton", _box(Color("#d6b975"), ACCENT))
	return ui_theme


func _box(fill: Color, line: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(1)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


func _label(
	at: Vector2, label: String, font_size: int, color := MUTED,
	alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0
) -> void:
	draw_string(ThemeDB.fallback_font, at, label, alignment, width, font_size, color)
