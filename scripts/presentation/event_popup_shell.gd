class_name EventPopupShell
extends Control
## Shared event modal frame for between-match offers (#243).

const ArenaBackdropScript := preload("res://scripts/presentation/arena_backdrop.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

signal closed

const FADE_DURATION := 0.18

var _modal: PanelContainer
var _content: VBoxContainer
var _actions: HBoxContainer
var _backdrop: ColorRect
var _tween: Tween
var _closing := false


func build(title: String, content_min_size: Vector2 = Vector2(860, 0)) -> VBoxContainer:
	PlaybookTheme.apply_default_font()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var arena := ArenaBackdropScript.new()
	arena.name = "ArenaBackdrop"
	add_child(arena)
	_backdrop = ColorRect.new()
	_backdrop.name = "EventBackdropDim"
	_backdrop.color = PlaybookTheme.BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.name = "EventCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_modal = PanelContainer.new()
	_modal.name = "EventModal"
	_modal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_modal.custom_minimum_size = content_min_size
	_modal.add_theme_stylebox_override("panel", RosterRecoveryOverlay.roster_modal_box())
	center.add_child(_modal)
	resized.connect(_fit_modal)
	_fit_modal()
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 12)
	_modal.add_child(frame)
	var heading := Label.new()
	heading.name = "Title"
	heading.text = title
	heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	heading.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	frame.add_child(heading)
	_content = VBoxContainer.new()
	_content.name = "EventContent"
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	frame.add_child(_content)
	_actions = HBoxContainer.new()
	_actions.name = "EventActions"
	_actions.alignment = BoxContainer.ALIGNMENT_END
	_actions.add_theme_constant_override("separation", 12)
	frame.add_child(_actions)
	var feedback := ButtonStateFeedbackScript.new()
	feedback.name = "ButtonStateFeedback"
	add_child(feedback)
	feedback.configure_tree(self)
	modulate.a = 0.0
	return _content


func add_action(button: Button, primary: bool = false, parent: Container = null) -> void:
	var normal_box: StyleBoxFlat = PlaybookTheme.primary_button_box() if primary else PlaybookTheme.secondary_button_box()
	button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK if primary else PlaybookTheme.INK)
	button.add_theme_color_override("font_hover_color", PlaybookTheme.TEXT_ON_DARK if primary else PlaybookTheme.INK)
	var hover_box := normal_box.duplicate() as StyleBoxFlat
	hover_box.bg_color = PlaybookTheme.ACCENT_HOVER if primary else PlaybookTheme.PAPER_POPUP_HOVER
	var pressed_box := normal_box.duplicate() as StyleBoxFlat
	pressed_box.bg_color = PlaybookTheme.ACCENT.darkened(0.12) if primary else PlaybookTheme.PAPER_TILE_DEEP
	var disabled_box := normal_box.duplicate() as StyleBoxFlat
	disabled_box.bg_color = PlaybookTheme.ARENA_PANEL if primary else PlaybookTheme.PAPER_DISABLED
	button.add_theme_stylebox_override("normal", normal_box)
	button.add_theme_stylebox_override("hover", hover_box)
	button.add_theme_stylebox_override("pressed", pressed_box)
	button.add_theme_stylebox_override("disabled", disabled_box)
	button.add_theme_color_override("font_disabled_color",
		PlaybookTheme.ARENA_MUTED if primary else PlaybookTheme.PAPER_FONT_DISABLED)
	var action_parent := _actions if parent == null else parent
	action_parent.add_child(button)


func open() -> void:
	_closing = false
	modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close() -> void:
	if _closing:
		return
	_closing = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(func() -> void:
		closed.emit()
	)


func is_closing() -> bool:
	return _closing


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _closing:
		get_viewport().set_input_as_handled()
		request_skip()


func request_skip() -> void:
	close()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_backdrop.accept_event()
		request_skip()


func _fit_modal() -> void:
	if _modal == null:
		return
	_modal.custom_minimum_size = Vector2(maxf(360.0, minf(960.0, size.x - 48.0)),
		maxf(300.0, minf(540.0, size.y - 48.0)))
