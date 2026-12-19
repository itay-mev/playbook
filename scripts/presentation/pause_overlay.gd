class_name PauseOverlay
extends Control
## Freezes the live match behind a tinted menu and hosts the in-match settings page.

signal resumed
signal exit_requested

const SettingsPage := preload("res://scripts/presentation/settings_page.gd")
const Preferences := preload("res://scripts/coach_preferences.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

## Shared with the title screen so display edits made mid-match survive the return home.
var preferences: CoachPreferences

@onready var _menu: CenterContainer = %PauseMenu
@onready var _settings_page: SettingsPage = %PauseSettingsPage
@onready var _unpause: Button = %PauseUnpause
@onready var _settings_button: Button = %PauseSettings
@onready var _exit: Button = %PauseExit


func _ready() -> void:
	theme = SettingsPage.modal_theme()
	$Tint.color = PlaybookTheme.BACKDROP
	SettingsPage.style_panel(_menu)
	PlaybookTheme.style_dark_modal_button(_unpause, true)
	PlaybookTheme.style_dark_modal_button(_settings_button)
	PlaybookTheme.style_dark_modal_button(_exit)
	_unpause.pressed.connect(close_pause)
	_settings_button.pressed.connect(_show_settings)
	_exit.pressed.connect(_on_exit_pressed)
	_settings_page.back_requested.connect(_show_menu)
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
	_menu.hide()
	_settings_page.open(_ensure_preferences())


func _ensure_preferences() -> CoachPreferences:
	if preferences == null:
		preferences = Preferences.new()
		preferences.load_saved()
	return preferences
