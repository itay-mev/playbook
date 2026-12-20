extends "res://scripts/presentation/event_popup_shell.gd"

const Portrait := preload("res://scripts/presentation/event_player_portrait.gd")

signal decided(choice: CampaignRun.CampChoice, player_id: String, option_index: int)

var _run: CampaignRun
var _choices: HBoxContainer
var _focus: VBoxContainer
var _players: OptionButton
var _mode: OptionButton
var _target: OptionButton
var _portrait: EventPlayerPortrait
var _apply: Button
var _status: Label


func show_camp(run: CampaignRun) -> void:
	_run = run
	var content := build("Training Camp", Vector2(960, 540), ArenaBackdrop.Scene.LOCKER_ROOM)
	_label(content, "Choose one training reward.", PlaybookTheme.FONT_BODY)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 22)
	content.add_child(_choices)
	_add_choice("Individual Focus", "+3 to one stat or +1 to one category",
		"Choose focus", _show_focus)
	_add_choice("Team Drill", "+1 starting team heat in the next match",
		"Choose drill", func() -> void: _submit(CampaignRun.CampChoice.TEAM_DRILL))
	_build_focus(content)
	_focus.hide()
	_status = _label(content, "", PlaybookTheme.FONT_META)
	_status.hide()
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip"
	skip.pressed.connect(request_skip)
	add_action(skip)
	_apply = Button.new()
	_apply.text = "Apply focus"
	_apply.pressed.connect(_apply_focus)
	add_action(_apply, true)
	_apply.hide()
	open()


func _add_choice(title: String, detail: String, action: String, selected: Callable) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 170
	card.add_theme_stylebox_override("panel", RosterRecoveryOverlay.roster_card_box())
	_choices.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	_label(column, title, PlaybookTheme.FONT_HEADING)
	var description := _label(column, detail, PlaybookTheme.FONT_BODY)
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var button := Button.new()
	button.text = action
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_stylebox_override("normal", PlaybookTheme.primary_button_box())
	button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	button.pressed.connect(selected)
	column.add_child(button)


func _build_focus(content: VBoxContainer) -> void:
	_focus = VBoxContainer.new()
	_focus.add_theme_constant_override("separation", 10)
	content.add_child(_focus)
	var player_row := HBoxContainer.new()
	player_row.add_theme_constant_override("separation", 14)
	_focus.add_child(player_row)
	_portrait = Portrait.new()
	player_row.add_child(_portrait)
	_players = OptionButton.new()
	_players.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for player: Player in _run.roster + _run.bench:
		_players.add_item("%s  ·  %s  ·  OVR %d" % [player.display_name,
			Player.Position.keys()[player.position], PlayerStats.overall_for(player)])
	player_row.add_child(_players)
	if _players.item_count > 0:
		_players.select(0)
	_players.item_selected.connect(_show_portrait)
	_mode = OptionButton.new()
	_mode.add_item("One attribute  +3")
	_mode.add_item("One category  +1")
	_focus.add_child(_mode)
	_mode.item_selected.connect(_populate_targets)
	_target = OptionButton.new()
	_focus.add_child(_target)
	_populate_targets(0)
	var back := Button.new()
	back.text = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_show_training_options)
	_focus.add_child(back)


func _show_focus() -> void:
	_choices.hide()
	_focus.show()
	_apply.show()
	_apply.disabled = _players.item_count == 0
	if _players.item_count > 0:
		_show_portrait(_players.selected)
	_players.grab_focus()


func _show_training_options() -> void:
	_focus.hide()
	_apply.hide()
	_choices.show()


func _show_portrait(index: int) -> void:
	var player: Player = (_run.roster + _run.bench)[index]
	_portrait.configure(player, _run.starter_appearances, int(player.position),
		_run.player_appearances.get(String(player.id), {}))


func _populate_targets(mode: int) -> void:
	_target.clear()
	if mode == 0:
		for attribute: String in PlayerStats.STAT_SHORT_LABELS:
			_target.add_item(attribute)
	else:
		for category: Array in PlayerStats.STAT_GROUPS:
			_target.add_item(category[0])
	_target.select(0)


func _apply_focus() -> void:
	if _players.selected < 0 or _target.selected < 0:
		return
	var player: Player = (_run.roster + _run.bench)[_players.selected]
	var choice := CampaignRun.CampChoice.STAT if _mode.selected == 0 else CampaignRun.CampChoice.CATEGORY
	_submit(choice, String(player.id), _target.selected)


func request_skip() -> void:
	_submit(CampaignRun.CampChoice.SKIP)


func _submit(choice: CampaignRun.CampChoice, player_id := "", option_index := -1) -> void:
	if not is_closing():
		decided.emit(choice, player_id, option_index)


func show_save_error(error: Error) -> void:
	_status.text = "Training camp choice could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func _label(parent: Container, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	parent.add_child(label)
	return label
