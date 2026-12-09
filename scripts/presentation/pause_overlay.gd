class_name PauseOverlay
extends Control
## Freezes the live match behind a tinted menu and hosts the in-match settings page.

signal resumed
signal exit_requested

const Preferences := preload("res://scripts/coach_preferences.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

## Shared with the title screen so display edits made mid-match survive the return home.
var preferences: CoachPreferences
var exit_caption := "Exit to Lobby":
	set(value):
		exit_caption = value
		if is_node_ready():
			_exit.text = value

@onready var _menu: CenterContainer = %PauseMenu
@onready var _settings_page: CenterContainer = %PauseSettingsPage
@onready var _unpause: Button = %PauseUnpause
@onready var _settings_button: Button = %PauseSettings
@onready var _exit: Button = %PauseExit
@onready var _back: Button = %PauseBack
@onready var _fullscreen: CheckButton = %PauseFullscreen
@onready var _window_size: OptionButton = %PauseWindowSize
@onready var _starting_five: Button = %PauseStartingFive
@onready var _status: Label = %PauseStatus


func _ready() -> void:
	theme = _make_theme()
	_exit.text = exit_caption
	_unpause.pressed.connect(close_pause)
	_settings_button.pressed.connect(_show_settings)
	_exit.pressed.connect(_on_exit_pressed)
	_back.pressed.connect(_show_menu)
	_fullscreen.toggled.connect(_set_fullscreen)
	_window_size.item_selected.connect(_set_window_size)
	var state_feedback := ButtonStateFeedbackScript.new()
	state_feedback.name = "ButtonStateFeedback"
	add_child(state_feedback)
	state_feedback.configure_tree(self)
	hide()
	_show_menu()


## True while the match is frozen behind this overlay.
func is_open() -> bool:
	return visible


func open_pause() -> void:
	if visible:
		return
	_ensure_preferences()
	_show_menu()
	show()
	get_tree().paused = true
	_unpause.grab_focus()


func close_pause() -> void:
	if not visible:
		return
	_release()
	resumed.emit()


func _on_exit_pressed() -> void:
	if not visible:
		return
	_release()
	exit_requested.emit()


## Esc backs out one step: settings to the menu, menu to the live possession.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _settings_page.visible:
		_show_menu()
		_unpause.grab_focus()
	else:
		close_pause()


func _exit_tree() -> void:
	if not visible:
		return
	visible = false
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false


func _release() -> void:
	hide()
	_show_menu()
	get_tree().paused = false


func _show_menu() -> void:
	_menu.show()
	_settings_page.hide()


func _show_settings() -> void:
	_ensure_preferences()
	_refresh_settings()
	_menu.hide()
	_settings_page.show()
	_back.grab_focus()


func _refresh_settings() -> void:
	if _window_size.item_count == 0:
		for dimensions: Vector2i in Preferences.WINDOW_SIZES:
			_window_size.add_item("%d × %d" % [dimensions.x, dimensions.y])
	_fullscreen.set_pressed_no_signal(preferences.fullscreen)
	_fullscreen.text = "On" if preferences.fullscreen else "Off"
	_window_size.select(maxi(Preferences.WINDOW_SIZES.find(preferences.window_size), 0))
	_window_size.disabled = preferences.fullscreen
	_starting_five.disabled = true
	_status.text = ""


func _set_fullscreen(enabled: bool) -> void:
	_ensure_preferences()
	preferences.fullscreen = enabled
	_fullscreen.text = "On" if enabled else "Off"
	_window_size.disabled = enabled
	preferences.apply_display(get_window())
	_save()


func _set_window_size(index: int) -> void:
	if index < 0 or index >= Preferences.WINDOW_SIZES.size():
		return
	_ensure_preferences()
	preferences.window_size = Preferences.WINDOW_SIZES[index]
	preferences.apply_display(get_window())
	_save()


func _save() -> void:
	var result := preferences.save()
	_status.text = "" if result == OK else "Settings could not be saved."


func _ensure_preferences() -> CoachPreferences:
	if preferences == null:
		preferences = Preferences.new()
		preferences.load_saved()
	return preferences


func _make_theme() -> Theme:
	var overlay_theme := Theme.new()
	overlay_theme.default_font_size = PlaybookTheme.FONT_HEADING
	overlay_theme.set_color("font_color", "Label", PlaybookTheme.TEXT_ON_DARK)
	_add_button_theme(overlay_theme, "Button")
	_add_button_theme(overlay_theme, "OptionButton")
	_add_button_theme(overlay_theme, "CheckButton")
	overlay_theme.set_type_variation("PrimaryButton", "Button")
	_add_button_theme(overlay_theme, "PrimaryButton", PlaybookTheme.ACCENT, PlaybookTheme.ARENA, PlaybookTheme.ACCENT, PlaybookTheme.ACCENT_HOVER)
	overlay_theme.set_stylebox("panel", "PopupMenu", _box(PlaybookTheme.ARENA_PANEL, PlaybookTheme.ARENA_LINE))
	overlay_theme.set_stylebox("hover", "PopupMenu", _box(PlaybookTheme.ARENA_HOVER, PlaybookTheme.ACCENT))
	overlay_theme.set_color("font_color", "PopupMenu", PlaybookTheme.TEXT_ON_DARK)
	overlay_theme.set_constant("v_separation", "PopupMenu", 15)
	return overlay_theme


func _add_button_theme(
	output: Theme, type: String, fill := PlaybookTheme.ARENA_PANEL, text := PlaybookTheme.TEXT_ON_DARK,
	border := PlaybookTheme.ARENA_LINE, hover := PlaybookTheme.ARENA_HOVER,
) -> void:
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		output.set_color(key, type, text)
	output.set_color("font_disabled_color", type, PlaybookTheme.ARENA_MUTED)
	output.set_stylebox("normal", type, _box(fill, border))
	output.set_stylebox("hover", type, _box(hover, PlaybookTheme.ACCENT))
	output.set_stylebox("pressed", type, _box(fill.darkened(0.11), border))
	output.set_stylebox("disabled", type, _box(PlaybookTheme.ARENA_PANEL, PlaybookTheme.ARENA_LINE))
	output.set_stylebox("focus", type, _box(Color.TRANSPARENT, PlaybookTheme.TEXT_ON_DARK, PlaybookTheme.OUTLINE_MEDIUM))


func _box(fill: Color, border: Color, stroke := PlaybookTheme.OUTLINE_FINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(stroke)
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style
