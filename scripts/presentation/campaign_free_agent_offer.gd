extends "res://scripts/presentation/event_popup_shell.gd"

const Draft := preload("res://scenes/campaign_draft.gd")
const PortraitScript := preload("res://scripts/presentation/event_player_portrait.gd")

signal decided(sign_player: bool)

var _status: Label
var _decision_sent := false


func show_offer(player: Player, can_sign: bool, appearances: StarterAppearances = null,
		profiles: Dictionary = {}) -> void:
	var content := build("Free agent offer", Vector2(960, 540), ArenaBackdrop.Scene.SIGNING_OFFICE)
	var card := PanelContainer.new()
	card.name = "PlayerCard"
	card.custom_minimum_size = Vector2(400, 150)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", RosterRecoveryOverlay.roster_card_box())
	content.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	var portrait := PortraitScript.new()
	portrait.name = "PlayerPortrait"
	portrait.configure(player, appearances, int(player.position), profiles.get(String(player.id), {}))
	row.add_child(portrait)
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override("separation", 4)
	row.add_child(details)
	_add_label(details, "PlayerName", player.display_name, PlaybookTheme.FONT_HEADING)
	var total := 0
	for stat: PlayerStats.Stat in PlayerStats.Stat.values():
		total += player.stat_value(stat)
	_add_label(details, "Position", Player.Position.keys()[player.position])
	var overall := roundi(float(total) / PlayerStats.Stat.size())
	_add_label(details, "Overall", "Overall %d" % overall, PlaybookTheme.FONT_META)
	_add_label(details, "Ability", Draft.ABILITIES[player.position], PlaybookTheme.FONT_META)
	_status = _add_label(content, "Status", "Your bench is full." if not can_sign else "")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = not can_sign
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip"
	skip.pressed.connect(func() -> void: _decide(false))
	add_action(skip)
	var sign := Button.new()
	sign.name = "Sign"
	sign.text = "Sign Player"
	sign.disabled = not can_sign
	sign.pressed.connect(func() -> void: _decide(true))
	add_action(sign, true)
	open()
	skip.grab_focus()


func _decide(sign_player: bool) -> void:
	if _decision_sent or is_closing():
		return
	_decision_sent = true
	decided.emit(sign_player)


func show_save_error(error: Error) -> void:
	_decision_sent = false
	_status.text = "Campaign could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func request_skip() -> void:
	_decide(false)


func _add_label(parent: Container, label_name: String, copy: String,
		font_size: int = PlaybookTheme.FONT_BODY) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	parent.add_child(label)
	return label
