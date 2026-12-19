extends CenterContainer
## One settings surface for Home and the paused game.

signal back_requested

const Preferences := preload("res://scripts/coach_preferences.gd")
var preferences: CoachPreferences

@onready var _back: Button = %Back
@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _window_size: OptionButton = %WindowSize
@onready var _fast_animations: CheckButton = %AnimationSpeed
@onready var _status: Label = %Status


func _ready() -> void:
	theme = modal_theme()
	style_panel(self)
	for button: BaseButton in [_back, _fullscreen, _window_size, _fast_animations]:
		PlaybookTheme.style_dark_modal_button(button)
	for toggle: CheckButton in [_fullscreen, _fast_animations]:
		toggle.add_theme_stylebox_override("hover_pressed", toggle.get_theme_stylebox("hover"))
	for dimensions: Vector2i in Preferences.WINDOW_SIZES:
		_window_size.add_item("%d × %d" % [dimensions.x, dimensions.y])
	_status.add_theme_color_override("font_color", PlaybookTheme.WARNING)
	_back.pressed.connect(back_requested.emit)
	_fullscreen.toggled.connect(_set_fullscreen)
	_fast_animations.toggled.connect(_set_fast_animations)
	_window_size.item_selected.connect(_set_window_size)


func open(saved: CoachPreferences) -> void:
	preferences = saved
	_fullscreen.set_pressed_no_signal(preferences.fullscreen)
	_fullscreen.text = "On" if preferences.fullscreen else "Off"
	_window_size.select(maxi(Preferences.WINDOW_SIZES.find(preferences.window_size), 0))
	_window_size.disabled = preferences.fullscreen
	_fast_animations.set_pressed_no_signal(preferences.fast_animations)
	_fast_animations.text = "5×" if preferences.fast_animations else "1×"
	show()
	_back.grab_focus()


func show_load_error() -> void:
	_status.text = "Saved settings could not be read."


func _set_fullscreen(enabled: bool) -> void:
	preferences.fullscreen = enabled
	_fullscreen.text = "On" if enabled else "Off"
	_window_size.disabled = enabled
	preferences.apply_display(get_window())
	_save()


func _set_fast_animations(enabled: bool) -> void:
	preferences.fast_animations = enabled
	_fast_animations.text = "5×" if enabled else "1×"
	_save()


func _set_window_size(index: int) -> void:
	if index < 0 or index >= Preferences.WINDOW_SIZES.size():
		return
	preferences.window_size = Preferences.WINDOW_SIZES[index]
	preferences.apply_display(get_window())
	_save()


func _save() -> void:
	var result := preferences.save()
	_status.text = "" if result == OK else "Settings could not be saved."


static func style_panel(page: CenterContainer) -> void:
	var panel := page.get_node("Panel") as PanelContainer
	panel.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_box(24.0, 18.0))
	var column := panel.get_node("Column") as VBoxContainer
	var rule := ColorRect.new()
	rule.color = PlaybookTheme.PANEL_EDGE
	rule.custom_minimum_size.y = 1.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	column.move_child(rule, 1)


static func modal_theme() -> Theme:
	var overlay_theme := Theme.new()
	overlay_theme.default_font = PlaybookTheme.DISPLAY_FONT
	overlay_theme.default_font_size = PlaybookTheme.FONT_PRIMARY_BUTTON
	overlay_theme.set_color("font_color", "Label", PlaybookTheme.TEXT_ON_DARK)
	overlay_theme.set_stylebox("panel", "PopupMenu", PlaybookTheme.dark_modal_box(10.0, 7.0))
	overlay_theme.set_stylebox("hover", "PopupMenu",
		PlaybookTheme.dark_modal_button_box(PlaybookTheme.ARENA_HOVER))
	overlay_theme.set_color("font_color", "PopupMenu", PlaybookTheme.TEXT_ON_DARK)
	overlay_theme.set_constant("v_separation", "PopupMenu", 12)
	return overlay_theme
