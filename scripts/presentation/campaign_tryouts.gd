extends Control
## Distinct act-opening draft board for issue #245.

const Run := preload("res://scripts/campaign_run.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")
const ABILITIES := ["Floor General", "Sharpshooter", "Lockdown", "Glass Cleaner", "Rim Protector"]

signal decided(selected_indices: Array[int], replacement_ids: Array[String])

var _run: CampaignRun
var _offers: Array[Dictionary] = []
var _cards: Array[Button] = []
var _selected: Array[int] = []
var _replacement_rows: VBoxContainer
var _status: Label
var _counter: Label
var _continue: Button
var _skip: Button
var _replacement_pickers: Array[OptionButton] = []
var _heading: Label
var _frame: PanelContainer
var _content: VBoxContainer
var _instruction: Label
var _roster_note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_apply_layout)
	_build_board()
	call_deferred("_apply_layout")


func show_board(run: CampaignRun) -> void:
	_run = run
	_offers = run.tryouts_offers()
	_selected.clear()
	_build_cards()
	_update_selection()


func show_error(error: Error) -> void:
	_status.text = "Tryouts could not be saved. Try again. (%s)" % error_string(error)
	_status.show()


func _build_board() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = PlaybookTheme.ARENA
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	PlaybookTheme.add_menu_tint(self)
	_frame = PanelContainer.new()
	_frame.name = "TryoutsBoard"
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 31
	_frame.offset_top = 24
	_frame.offset_right = -31
	_frame.offset_bottom = -24
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = PlaybookTheme.ARENA_PANEL
	frame_style.border_color = PlaybookTheme.PANEL_EDGE
	frame_style.set_border_width_all(3)
	frame_style.set_content_margin_all(22)
	_frame.add_theme_stylebox_override("panel", frame_style)
	add_child(_frame)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	_frame.add_child(_content)
	var heading_row := HBoxContainer.new()
	heading_row.add_theme_constant_override("separation", 18)
	_content.add_child(heading_row)
	_heading = Label.new()
	_heading.name = "Title"
	_heading.text = "ACT TRYOUTS"
	_heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	_heading.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_row.add_child(_heading)
	_counter = Label.new()
	_counter.name = "SelectionCount"
	_counter.custom_minimum_size = Vector2(250, 44)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_counter.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	heading_row.add_child(_counter)
	var instruction := Label.new()
	instruction.text = "Pick up to two prospects."
	instruction.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	instruction.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
	_instruction = instruction
	_content.add_child(instruction)
	var cards := HBoxContainer.new()
	cards.name = "ProspectCards"
	cards.add_theme_constant_override("separation", 14)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(cards)
	for index: int in 5:
		var card := Button.new()
		card.name = "Prospect%d" % index
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_card_placeholder(card)
		card.pressed.connect(_toggle_offer.bind(index))
		cards.add_child(card)
		_cards.append(card)
	_roster_note = Label.new()
	_roster_note.text = "After each signing, choose any starter or bench player to replace when your roster is full."
	_roster_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster_note.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_roster_note.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	_content.add_child(_roster_note)
	_replacement_rows = VBoxContainer.new()
	_replacement_rows.name = "ReplacementChoices"
	_replacement_rows.add_theme_constant_override("separation", 5)
	_content.add_child(_replacement_rows)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_content.add_child(footer)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_color_override("font_color", PlaybookTheme.WARNING)
	footer.add_child(_status)
	_continue = Button.new()
	_continue.name = "Continue"
	_continue.text = "CONTINUE"
	_continue.custom_minimum_size = Vector2(218, 54)
	_continue.pressed.connect(_submit)
	footer.add_child(_continue)
	_skip = Button.new()
	_skip.name = "Skip"
	_skip.text = "SKIP TRYOUTS"
	_skip.custom_minimum_size = Vector2(170, 54)
	_skip.pressed.connect(_skip_tryouts)
	footer.add_child(_skip)
	var feedback := ButtonStateFeedbackScript.new()
	feedback.name = "ButtonStateFeedback"
	add_child(feedback)
	feedback.configure_tree(self)


func _card_placeholder(card: Button) -> void:
	card.custom_minimum_size = Vector2(0, 315)
	var style := StyleBoxFlat.new()
	style.bg_color = PlaybookTheme.CARD_DARK
	style.border_color = PlaybookTheme.ARENA_LINE
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("normal", style)
	card.add_theme_stylebox_override("hover", style)
	card.add_theme_stylebox_override("pressed", style)
	var body := VBoxContainer.new()
	body.name = "Details"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 6)
	card.add_child(body)
	var portrait := _Headshot.new()
	portrait.name = "Portrait"
	portrait.custom_minimum_size = Vector2(82, 82)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(portrait)
	for part_name: String in ["PlayerName", "Position", "Ability", "Action"]:
		var label := Label.new()
		label.name = part_name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if part_name == "PlayerName":
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
		label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON if part_name == "Action" else PlaybookTheme.FONT_BODY)
		body.add_child(label)


func _build_cards() -> void:
	if _cards.is_empty():
		return
	for index: int in _cards.size():
		var candidate: Dictionary = _offers[index]
		var card := _cards[index]
		var body := card.get_node("Details") as VBoxContainer
		var portrait := body.get_node("Portrait") as _Headshot
		portrait.configure(candidate.get("appearance", {}))
		(body.get_node("PlayerName") as Label).text = str(candidate.display_name).to_upper()
		(body.get_node("Position") as Label).text = "%s · OVR %d" % [Player.Position.keys()[int(candidate.position)], _offer_overall(candidate)]
		(body.get_node("Ability") as Label).text = ABILITIES[int(candidate.ability_index)]
		(body.get_node("Action") as Label).text = "SELECT"
		card.disabled = false
		card.set_meta("selected", false)
	_heading.text = "ACT %d TRYOUTS" % (_run.current_act() + 1)


func _toggle_offer(index: int) -> void:
	if _selected.has(index):
		_selected.erase(index)
	elif _selected.size() < 2:
		_selected.append(index)
	else:
		_status.text = "Choose no more than two prospects."
		return
	_status.text = ""
	_update_selection()


func _update_selection() -> void:
	if _run == null:
		return
	_counter.text = "%d / 2 SELECTED" % _selected.size()
	for index: int in _cards.size():
		var selected := _selected.has(index)
		_cards[index].set_meta("selected", selected)
		_set_card_selected(_cards[index], selected)
		var body := _cards[index].get_node("Details") as VBoxContainer
		(body.get_node("Action") as Label).text = "SELECTED" if selected else "SELECT"
	var replacement_count := maxi(0, _run.roster.size() + _run.bench.size() + _selected.size() - Appearances.STARTER_COUNT - Run.MAX_RESERVES)
	_rebuild_replacement_rows(replacement_count)
	_continue.disabled = _selected.is_empty() or not _replacements_valid()


func _set_card_selected(card: Button, selected: bool) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var style := card.get_theme_stylebox(state, "Button") as StyleBoxFlat
		if style == null:
			continue
		style.border_color = PlaybookTheme.ACCENT if selected else PlaybookTheme.ARENA_LINE
		style.set_border_width_all(3 if selected else 2)
	card.queue_redraw()


func _apply_layout() -> void:
	if _frame == null:
		return
	var compact := size.y < 680.0
	var very_compact := size.y < 570.0
	var frame_style := _frame.get_theme_stylebox("panel", "PanelContainer") as StyleBoxFlat
	if frame_style == null:
		return
	frame_style.set_content_margin_all(14.0 if compact else 22.0)
	_content.add_theme_constant_override("separation", 5 if very_compact else (8 if compact else 14))
	_heading.add_theme_font_size_override("font_size", 24 if very_compact else (28 if compact else PlaybookTheme.FONT_TITLE))
	_counter.custom_minimum_size = Vector2(220 if compact else 250, 38 if compact else 44)
	_counter.add_theme_font_size_override("font_size", 17 if very_compact else (19 if compact else PlaybookTheme.FONT_BUTTON))
	_instruction.add_theme_font_size_override("font_size", 15 if very_compact else (18 if compact else PlaybookTheme.FONT_BODY))
	_roster_note.add_theme_font_size_override("font_size", 15 if very_compact else (18 if compact else PlaybookTheme.FONT_BODY))
	_continue.custom_minimum_size.y = 42 if very_compact else (48 if compact else 54)
	_skip.custom_minimum_size.y = 42 if very_compact else (48 if compact else 54)
	for card: Button in _cards:
		card.custom_minimum_size.y = 174 if very_compact else (210 if compact else 315)
		var body := card.get_node("Details") as VBoxContainer
		body.add_theme_constant_override("separation", 2 if very_compact else (4 if compact else 6))
		var portrait := body.get_node("Portrait") as _Headshot
		portrait.custom_minimum_size = Vector2(54, 54) if very_compact else (Vector2(66, 66) if compact else Vector2(82, 82))
		for part_name: String in ["PlayerName", "Position", "Ability", "Action"]:
			var label := body.get_node(part_name) as Label
			label.add_theme_font_size_override("font_size", 15 if very_compact else (18 if compact else (PlaybookTheme.FONT_BUTTON if part_name == "Action" else PlaybookTheme.FONT_BODY)))


func _rebuild_replacement_rows(count: int) -> void:
	var old_ids: Array[String] = []
	for picker: OptionButton in _replacement_pickers:
		if picker.selected >= 0:
			old_ids.append(str(picker.get_item_metadata(picker.selected)))
	_replacement_pickers.clear()
	for child: Node in _replacement_rows.get_children():
		_replacement_rows.remove_child(child)
		child.queue_free()
	for replacement_index: int in count:
		var row := HBoxContainer.new()
		var prompt := Label.new()
		var first_open_slot := Appearances.STARTER_COUNT + Run.MAX_RESERVES - _run.roster.size() - _run.bench.size()
		prompt.text = "Replace player for signing %d" % (first_open_slot + replacement_index + 1)
		prompt.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
		row.add_child(prompt)
		var picker := OptionButton.new()
		picker.name = "ReplacePlayer%d" % replacement_index
		picker.custom_minimum_size = Vector2(360, 36)
		picker.add_item("Choose roster player")
		picker.set_item_metadata(0, "")
		for player: Player in _run.roster + _run.bench:
			var role := "Starter" if _run.roster.has(player) else "Bench"
			picker.add_item("%s  ·  %s · %s" % [role, Player.Position.keys()[player.position], player.display_name])
			picker.set_item_metadata(picker.item_count - 1, String(player.id))
		picker.select(-1)
		row.add_child(picker)
		_replacement_rows.add_child(row)
		_replacement_pickers.append(picker)
		if replacement_index < old_ids.size():
			for option: int in picker.item_count:
				if str(picker.get_item_metadata(option)) == old_ids[replacement_index]:
					picker.select(option)
					break
		picker.item_selected.connect(func(_picked: int) -> void:
			_continue.disabled = _selected.is_empty() or not _replacements_valid())


func _replacements_valid() -> bool:
	var selected_ids: Dictionary = {}
	for picker: OptionButton in _replacement_pickers:
		if picker.selected <= 0:
			return false
		var player_id := str(picker.get_item_metadata(picker.selected))
		if selected_ids.has(player_id):
			return false
		selected_ids[player_id] = true
	return true


func _skip_tryouts() -> void:
	var selected: Array[int] = []
	var replacements: Array[String] = []
	decided.emit(selected, replacements)


func _submit() -> void:
	var replacements: Array[String] = []
	for picker: OptionButton in _replacement_pickers:
		replacements.append(str(picker.get_item_metadata(picker.selected)))
	decided.emit(_selected.duplicate(), replacements)


func _offer_overall(candidate: Dictionary) -> int:
	var stats := PlayerStats.new()
	for stat: PlayerStats.Stat in PlayerStats.Stat.values():
		stats.set_value(stat, int(candidate.stats.get(str(stat), PlayerStats.NEUTRAL)))
	return PlayerStats.overall_for(_player_with_stats(stats))


func _player_with_stats(stats: PlayerStats) -> Player:
	var player := Player.new()
	player.stats = stats
	return player


class _Headshot extends Control:
	var _sprite := Sprite.new()
	var _appearance := Appearances.new()

	func configure(appearance: Dictionary) -> void:
		_appearance.reset(0)
		for field: String in appearance:
			_appearance.set_id(0, field, str(appearance[field]))
		_sprite.configure(_appearance, 0, PlayerArt.HOME_KIT)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		draw_arc(center, minf(size.x, size.y) * 0.45, 0.0, TAU, 48,
			Color("#c3a77a36"), 1.5, true)
		_sprite.draw_headshot(self, center, 3.0 if size.y >= 66.0 else 2.5)
