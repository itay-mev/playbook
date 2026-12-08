extends PanelContainer

const Draft := preload("res://scenes/campaign_draft.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

signal decided(sign_player: bool)

var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = PlaybookTheme.ARENA
	add_theme_stylebox_override("panel", backdrop)


func show_offer(player: Player, can_sign: bool) -> void:
	var center := CenterContainer.new()
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 380.0
	var paper := StyleBoxFlat.new()
	paper.bg_color = PlaybookTheme.PAPER
	paper.border_color = PlaybookTheme.INK
	paper.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	paper.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	paper.set_content_margin_all(24.0)
	paper.shadow_color = PlaybookTheme.SHADOW
	paper.shadow_size = 6
	card.add_theme_stylebox_override("panel", paper)
	center.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)
	_add_label(content, "Title", "Free agent offer", PlaybookTheme.FONT_TITLE)
	var accent := ColorRect.new()
	accent.color = PlaybookTheme.ACCENT
	accent.custom_minimum_size.y = PlaybookTheme.OUTLINE_THICK
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(accent)
	_add_label(content, "PlayerName", player.display_name, PlaybookTheme.FONT_HEADING)
	_add_label(content, "Position", Player.Position.keys()[player.position])
	var total := 0
	for stat: PlayerStats.Stat in PlayerStats.Stat.values():
		total += player.stats.value_of(stat)
	var overall := roundi(float(total) / PlayerStats.Stat.size())
	_add_label(content, "Overall", "Overall %d" % overall)
	_add_label(content, "Ability", Draft.ABILITIES[player.position])
	_status = _add_label(content, "Status", "" if can_sign else "Your bench is full.")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = not can_sign

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(actions)
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip"
	skip.pressed.connect(func() -> void: decided.emit(false))
	actions.add_child(skip)
	var sign := Button.new()
	sign.name = "Sign"
	sign.text = "Sign Player"
	sign.disabled = not can_sign
	sign.pressed.connect(func() -> void: decided.emit(true))
	actions.add_child(sign)
	var state_feedback := ButtonStateFeedbackScript.new()
	state_feedback.name = "ButtonStateFeedback"
	add_child(state_feedback)
	state_feedback.configure_tree(self)
	skip.grab_focus()


func show_save_error(error: Error) -> void:
	_status.text = "Campaign could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func _add_label(parent: Container, label_name: String, copy: String, font_size: int = PlaybookTheme.FONT_BODY) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = copy
	label.add_theme_color_override("font_color", PlaybookTheme.INK)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
