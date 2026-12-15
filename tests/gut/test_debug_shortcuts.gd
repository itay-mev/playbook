extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const SETTING := "debug/playbook/cheats_enabled"

var _original: Variant
var _scene
var _key: InputEventKey


func before_each() -> void:
	_original = ProjectSettings.get_setting(SETTING)
	ProjectSettings.set_setting(SETTING, true)
	_scene = Match.instantiate()
	add_child_autofree(_scene)
	_key = InputEventKey.new()
	_key.pressed = true
	_key.ctrl_pressed = true
	_key.shift_pressed = true
	_key.keycode = KEY_2


func after_each() -> void:
	ProjectSettings.set_setting(SETTING, _original)


func test_disabled_shortcuts_and_unsafe_input_are_ignored() -> void:
	ProjectSettings.set_setting(SETTING, false)
	for code in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_key.keycode = code
		assert_false(_scene._try_debug_shortcut(_key))
	ProjectSettings.set_setting(SETTING, true)
	_key.echo = true
	assert_false(_scene._try_debug_shortcut(_key))
	_key.echo = false
	_key.ctrl_pressed = false
	assert_false(_scene._try_debug_shortcut(_key))
	_key.ctrl_pressed = true
	_scene._set_playback_input(true)
	assert_false(_scene._try_debug_shortcut(_key))
	_scene._set_playback_input(false)
	_scene.open_pause()
	assert_false(_scene._try_debug_shortcut(_key))
	get_tree().paused = false
	assert_false(_scene.game.is_final)
	assert_eq(_scene.game.quarter, 1)


func test_instant_loss_from_a_lead() -> void:
	_scene.game.player_score = 12
	assert_true(_scene._try_debug_shortcut(_key))
	assert_true(_scene.game.is_final)
	assert_eq(_scene.game.opponent_score, 13)
	assert_true(_scene.get_node("%ResultPanel").visible)


func test_skip_opens_summary_then_resumes_coaching() -> void:
	_key.keycode = KEY_3
	assert_true(_scene._try_debug_shortcut(_key))
	assert_true(_scene._quarter_card_open)
	assert_eq(_scene.game.quarter, 2)
	assert_false(_scene._try_debug_shortcut(_key))
	_scene._on_quarter_card_continue()
	assert_false(_scene._try_debug_shortcut(_key))
	_scene.continue_after_quarter_break()
	assert_true(_scene._coach_can_act())
	assert_eq(_scene.game.quarter_possession_number, 1)


func test_force_overtime_ties_then_next_skip_can_finish() -> void:
	_scene.game.opponent_score = 20
	_key.keycode = KEY_4
	assert_true(_scene._try_debug_shortcut(_key))
	assert_eq(_scene.game.overtime_number, 1)
	assert_eq(_scene.game.player_score, 20)
	_scene._on_quarter_card_continue()
	_scene.continue_after_quarter_break()
	_scene.game.player_score += 1
	_key.keycode = KEY_3
	assert_true(_scene._try_debug_shortcut(_key))
	assert_true(_scene.game.is_final)
