extends Node
class_name ButtonStateFeedback
## Adds transient pointer/press feedback while keeping keyboard focus visible.

const PRESS_SCALE := Vector2(0.99, 0.99)
const PRESS_IN_SECONDS := 0.05
const PRESS_OUT_SECONDS := 0.08
const FOCUS_ACTIONS := ["ui_focus_next", "ui_focus_prev", "ui_up", "ui_down",
	"ui_left", "ui_right", "ui_accept"]

var _focus_styles: Dictionary = {}
var _configured: Dictionary = {}
var _scale_tweens: Dictionary = {}


func _ready() -> void:
	# Shared with the pause menu, which must keep keyboard navigation while the
	# match tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


func configure_tree(root: Node) -> void:
	for node: Node in root.find_children("*", "Button", true, false):
		var button := node as Button
		var single_button: Array[Button] = [button]
		configure_buttons(single_button)


func configure_buttons(buttons: Array[Button]) -> void:
	for button: Button in buttons:
		if button == null or button.focus_mode == Control.FOCUS_NONE:
			continue
		var button_id := button.get_instance_id()
		if _configured.has(button_id):
			continue
		_configured[button_id] = true
		_focus_styles[button_id] = button.get_theme_stylebox("focus")
		button.gui_input.connect(_on_button_gui_input.bind(button))
		button.button_down.connect(_animate_press.bind(button))
		button.button_up.connect(_animate_release.bind(button))
		button.tree_exiting.connect(_forget_button.bind(button_id), CONNECT_ONE_SHOT)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	for action: String in FOCUS_ACTIONS:
		if event.is_action_pressed(action):
			call_deferred("_restore_keyboard_focus_style")
			return


func _on_button_gui_input(event: InputEvent, button: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Button keeps focus so Enter/Space still activate it, but its focus ring
		# was reached by mouse and should not outlive the pointer hover.
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _restore_keyboard_focus_style() -> void:
	if not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and _focus_styles.has(focused.get_instance_id()):
		(focused as Button).add_theme_stylebox_override("focus",
			_focus_styles[focused.get_instance_id()])


func _animate_press(button: Button) -> void:
	var tween := _new_scale_tween(button)
	tween.tween_property(button, "scale", PRESS_SCALE, PRESS_IN_SECONDS)
	tween.tween_property(button, "scale", Vector2.ONE, PRESS_OUT_SECONDS)


func _animate_release(button: Button) -> void:
	var tween := _new_scale_tween(button)
	tween.tween_property(button, "scale", Vector2.ONE, PRESS_OUT_SECONDS)


func _new_scale_tween(button: Button) -> Tween:
	var button_id := button.get_instance_id()
	if _scale_tweens.has(button_id):
		var prior := _scale_tweens[button_id] as Tween
		if prior.is_running():
			prior.kill()
	var tween := create_tween()
	_scale_tweens[button_id] = tween
	tween.finished.connect(_clear_scale_tween.bind(button_id, tween))
	return tween


func _clear_scale_tween(button_id: int, tween: Tween) -> void:
	if _scale_tweens.get(button_id) == tween:
		_scale_tweens.erase(button_id)


func _forget_button(button_id: int) -> void:
	_configured.erase(button_id)
	_focus_styles.erase(button_id)
	if _scale_tweens.has(button_id):
		var tween := _scale_tweens[button_id] as Tween
		if tween.is_running():
			tween.kill()
		_scale_tweens.erase(button_id)
