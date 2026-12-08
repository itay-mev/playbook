extends PanelContainer

const Draft := preload("res://scenes/campaign_draft.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

signal decided(outgoing_id: String, incoming_index: int)
signal skipped

var _roster_picker: OptionButton
var _trade_buttons: Array[Button] = []
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = PlaybookTheme.ARENA
	add_theme_stylebox_override("panel", backdrop)


func show_offer(run: CampaignRun) -> void:
	var center := CenterContainer.new()
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 0)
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
	content.add_theme_constant_override("separation", 10)
	card.add_child(content)
	_add_label(content, "Title", "Trade offer", PlaybookTheme.FONT_TITLE)
	_add_label(content, "Prompt", "Choose one of your players and one prospect.")
	var accent := ColorRect.new()
	accent.color = PlaybookTheme.ACCENT
	accent.custom_minimum_size.y = PlaybookTheme.OUTLINE_THICK
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(accent)
	_roster_picker = OptionButton.new()
	_roster_picker.name = "OutgoingPlayer"
	_roster_picker.custom_minimum_size.y = 42
	_roster_picker.select(-1)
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
	_roster_picker.select(-1)
	var prospects := HBoxContainer.new()
	prospects.add_theme_constant_override("separation", 14)
	content.add_child(prospects)
	var incoming_players := run.trade_players()
	for index: int in incoming_players.size():
		var player := incoming_players[index]
		var prospect := PanelContainer.new()
		prospect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prospect.custom_minimum_size = Vector2(0, 220)
		var prospect_paper := StyleBoxFlat.new()
		prospect_paper.bg_color = PlaybookTheme.PAPER
		prospect_paper.border_color = PlaybookTheme.INK
		prospect_paper.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
		prospect_paper.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
		prospect_paper.set_content_margin_all(14.0)
		prospect.add_theme_stylebox_override("panel", prospect_paper)
		prospects.add_child(prospect)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 5)
		prospect.add_child(details)
		_add_label(details, "SourceTeam", run.trade_offer_team(index), 13)
		_add_label(details, "PlayerName", player.display_name, PlaybookTheme.FONT_HEADING)
		_add_label(details, "Position", Player.Position.keys()[player.position])
		var total := 0
		for stat: PlayerStats.Stat in PlayerStats.Stat.values():
			total += player.stats.value_of(stat)
		_add_label(details, "Overall", "Overall %d" % roundi(float(total) / PlayerStats.Stat.size()))
		_add_label(details, "Ability", Draft.ABILITIES[player.position])
		var trade_button := Button.new()
		trade_button.name = "Trade%d" % index
		trade_button.text = "Trade this prospect"
		trade_button.disabled = true
		trade_button.add_theme_stylebox_override("normal", _accent_box(PlaybookTheme.ACCENT))
		trade_button.add_theme_stylebox_override("hover", _accent_box(PlaybookTheme.ACCENT_HOVER))
		trade_button.add_theme_color_override("font_color", PlaybookTheme.PAPER)
		trade_button.pressed.connect(_trade.bind(index))
		details.add_child(trade_button)
		_trade_buttons.append(trade_button)
	_status = _add_label(content, "Status", "")
	_status.visible = false
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip trade"
	skip.pressed.connect(func() -> void: skipped.emit())
	content.add_child(skip)
	var state_feedback := ButtonStateFeedbackScript.new()
	state_feedback.name = "ButtonStateFeedback"
	add_child(state_feedback)
	state_feedback.configure_tree(self)
	skip.grab_focus()


func _trade(incoming_index: int) -> void:
	if _roster_picker == null or _roster_picker.get_selected() < 0:
		return
	decided.emit(str(_roster_picker.get_item_metadata(_roster_picker.get_selected())), incoming_index)


func _on_outgoing_selected(index: int) -> void:
	for button: Button in _trade_buttons:
		button.disabled = index < 0


func show_error(error: Error) -> void:
	_status.text = "Trade could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func _add_label(parent: Container, label_name: String, copy: String,
		font_size: int = PlaybookTheme.FONT_BODY) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = copy
	label.add_theme_color_override("font_color", PlaybookTheme.INK)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _accent_box(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = PlaybookTheme.INK
	style.set_border_width_all(PlaybookTheme.OUTLINE_FINE)
	style.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	return style
