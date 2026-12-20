extends "res://scripts/presentation/event_popup_shell.gd"

const Draft := preload("res://scenes/campaign_draft.gd")
const PortraitScript := preload("res://scripts/presentation/event_player_portrait.gd")

signal decided(outgoing_id: String, incoming_index: int)
signal skipped

var _roster_picker: OptionButton
var _trade_buttons: Array[Button] = []
var _status: Label
var _decision_sent := false


func show_offer(run: CampaignRun) -> void:
	var title := "End-of-Act Trade" if run.is_end_act_trade_offer() else "Trade offer"
	var content := build(title, Vector2(960, 540), ArenaBackdrop.Scene.TRADE_OFFICE)
	var prompt := _add_label(content, "Prompt", "Choose one of your players and one prospect.")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roster_picker = OptionButton.new()
	_roster_picker.name = "OutgoingPlayer"
	_roster_picker.custom_minimum_size.y = 42
	_roster_picker.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	_roster_picker.add_theme_stylebox_override("normal", _picker_box(PlaybookTheme.CARD_DARK))
	_roster_picker.add_theme_stylebox_override("hover", _picker_box(PlaybookTheme.ARENA_HOVER))
	_roster_picker.add_theme_stylebox_override("pressed", _picker_box(PlaybookTheme.ARENA_PANEL))
	_roster_picker.add_theme_stylebox_override("focus", _picker_box(PlaybookTheme.CARD_DARK))
	_roster_picker.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_roster_picker.add_theme_color_override("font_hover_color", PlaybookTheme.TEXT_ON_DARK)
	_roster_picker.add_theme_color_override("font_pressed_color", PlaybookTheme.TEXT_ON_DARK)
	_roster_picker.add_item("Select a player from your roster")
	_roster_picker.set_item_disabled(0, true)
	_roster_picker.item_selected.connect(_on_outgoing_selected)
	content.add_child(_roster_picker)
	for player: Player in run.roster:
		_roster_picker.add_item("Trade away %s  ·  %s" % [player.display_name,
			Player.Position.keys()[player.position]])
		_roster_picker.set_item_metadata(_roster_picker.item_count - 1, String(player.id))
	for player: Player in run.bench:
		_roster_picker.add_item("Trade away %s  ·  %s  ·  reserve" % [player.display_name,
			Player.Position.keys()[player.position]])
		_roster_picker.set_item_metadata(_roster_picker.item_count - 1, String(player.id))
	_roster_picker.select(0)
	var prospects := HBoxContainer.new()
	prospects.name = "Prospects"
	prospects.add_theme_constant_override("separation", 12)
	prospects.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(prospects)
	var incoming_players := run.trade_players()
	for index: int in incoming_players.size():
		var player := incoming_players[index]
		var prospect := PanelContainer.new()
		prospect.name = "Prospect%d" % index
		prospect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prospect.add_theme_stylebox_override("panel", RosterRecoveryOverlay.roster_card_box())
		prospects.add_child(prospect)
		var details := VBoxContainer.new()
		details.alignment = BoxContainer.ALIGNMENT_CENTER
		details.add_theme_constant_override("separation", 5)
		prospect.add_child(details)
		_add_label(details, "SourceTeam", run.trade_offer_team(index), PlaybookTheme.FONT_META)
		var portrait := PortraitScript.new()
		portrait.name = "PlayerPortrait"
		portrait.configure(player, run.starter_appearances, int(player.position), run.trade_player_appearance(index))
		details.add_child(portrait)
		_add_label(details, "PlayerName", player.display_name, PlaybookTheme.FONT_HEADING)
		_add_label(details, "Position", Player.Position.keys()[player.position])
		var total := 0
		for stat: PlayerStats.Stat in PlayerStats.Stat.values():
			total += player.stat_value(stat)
		_add_label(details, "Overall", "OVR %d" % roundi(float(total) / PlayerStats.Stat.size()))
		_add_label(details, "Ability", Draft.ABILITIES[player.position], PlaybookTheme.FONT_META)
		var trade_button := Button.new()
		trade_button.name = "Trade%d" % index
		trade_button.text = "Trade for this player"
		trade_button.disabled = true
		trade_button.pressed.connect(_trade.bind(index))
		add_action(trade_button, true, details)
		_trade_buttons.append(trade_button)
	_status = _add_label(content, "Status", "")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = false
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip trade"
	skip.pressed.connect(_request_skip)
	add_action(skip)
	open()
	skip.grab_focus()


func _trade(incoming_index: int) -> void:
	if _decision_sent or is_closing() or _roster_picker == null or _roster_picker.get_selected() <= 0:
		return
	_decision_sent = true
	decided.emit(str(_roster_picker.get_item_metadata(_roster_picker.get_selected())), incoming_index)


func _on_outgoing_selected(index: int) -> void:
	for button: Button in _trade_buttons:
		button.disabled = index <= 0 or _decision_sent


func _request_skip() -> void:
	if _decision_sent or is_closing():
		return
	_decision_sent = true
	skipped.emit()


func request_skip() -> void:
	_request_skip()


func show_error(error: Error) -> void:
	_decision_sent = false
	_status.text = "Trade could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func _add_label(parent: Container, label_name: String, copy: String,
		font_size: int = PlaybookTheme.FONT_BODY) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	parent.add_child(label)
	return label


func _picker_box(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = PlaybookTheme.ARENA_LINE
	style.set_border_width_all(PlaybookTheme.OUTLINE_FINE)
	style.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style
