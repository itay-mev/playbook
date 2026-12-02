class_name RosterPanel
extends PanelContainer
## Small roster view shared by quarter-break and future intermission flows.

signal substitute_requested(starter_index: int, bench_index: int)
signal continue_requested

# Three uses cost 15 percentage points at the default shot penalty.
const EXHAUSTED_AT := 3
const EXHAUSTION_WARNING := Color("#ffbb70")

var is_open: bool = false
var _roster: TeamRoster
var _game: GameState
var _starter_picker: OptionButton
var _bench_picker: OptionButton
var _active_rows: VBoxContainer
var _bench_rows: VBoxContainer
var _status: Label
var _bench_detail: Label
var _substitute_button: Button
var _continue_button: Button


func _ready() -> void:
	custom_minimum_size = Vector2(620, 410)
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", 8)
	add_child(frame)
	var title := Label.new()
	title.text = "Quarter break · Roster"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	frame.add_child(title)
	var content_scroll := ScrollContainer.new()
	content_scroll.name = "ContentScroll"
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.follow_focus = true
	frame.add_child(content_scroll)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.add_child(content)
	var active_title := Label.new()
	active_title.text = "On court"
	content.add_child(active_title)
	_active_rows = VBoxContainer.new()
	_active_rows.add_theme_constant_override("separation", 2)
	content.add_child(_active_rows)
	var bench_title := Label.new()
	bench_title.text = "Bench · position · attributes · exhaustion"
	content.add_child(bench_title)
	var scroll := ScrollContainer.new()
	scroll.name = "BenchScroll"
	scroll.custom_minimum_size = Vector2(0, 92)
	content.add_child(scroll)
	_bench_rows = VBoxContainer.new()
	_bench_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_bench_rows)
	var selectors := HBoxContainer.new()
	selectors.name = "Selectors"
	selectors.add_theme_constant_override("separation", 8)
	content.add_child(selectors)
	_starter_picker = OptionButton.new()
	_starter_picker.name = "StarterPicker"
	_starter_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selectors.add_child(_starter_picker)
	_bench_picker = OptionButton.new()
	_bench_picker.name = "BenchPicker"
	_bench_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench_picker.item_selected.connect(_on_bench_selected)
	selectors.add_child(_bench_picker)
	_bench_detail = Label.new()
	_bench_detail.custom_minimum_size = Vector2(0, 72)
	_bench_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_bench_detail)
	var actions := HBoxContainer.new()
	actions.name = "ActionRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	frame.add_child(actions)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_status)
	_substitute_button = Button.new()
	_substitute_button.name = "SubstituteButton"
	_substitute_button.text = "Substitute"
	_substitute_button.pressed.connect(_on_substitute_pressed)
	actions.add_child(_substitute_button)
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "Continue"
	_continue_button.pressed.connect(_on_continue_pressed)
	actions.add_child(_continue_button)
	_starter_picker.focus_next = _starter_picker.get_path_to(_bench_picker)
	_bench_picker.focus_next = _bench_picker.get_path_to(_substitute_button)
	_substitute_button.focus_next = _substitute_button.get_path_to(_continue_button)
	_update_action_focus_path()


func open_roster(roster: TeamRoster, state: GameState) -> void:
	var newly_opened := not is_open
	_roster = roster
	_game = state
	is_open = true
	visible = true
	_refresh()
	if newly_opened:
		call_deferred("_focus_roster")


func close_roster() -> void:
	is_open = false
	visible = false


func _refresh() -> void:
	if _game == null or _roster == null:
		return
	_clear_rows(_active_rows)
	_clear_rows(_bench_rows)
	_starter_picker.clear()
	_bench_picker.clear()
	var reserves := _roster.bench_players()
	for index in _game.roster.size():
		var player := _game.roster[index]
		var fatigue := _game.get_player_exhaustion(player)
		var row := Label.new()
		row.text = "%s · %s · PF %d · EXH %d" % [
			Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), fatigue,
		]
		if not player.traits.is_empty() and player.traits[0] != null:
			row.text += " · " + player.traits[0].display_name
		if fatigue >= EXHAUSTED_AT:
			row.text += " · Exhausted" if reserves.is_empty() else " · Exhausted, consider a swap"
			row.add_theme_color_override("font_color", EXHAUSTION_WARNING)
		_active_rows.add_child(row)
		_starter_picker.add_item("%s · %s" % [Player.Position.keys()[player.position], player.display_name])
	for index in reserves.size():
		var player := reserves[index]
		var row := Label.new()
		row.text = "%s · %s · PF %d · EXH %d" % [
			Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), _game.get_player_exhaustion(player),
		]
		if not player.traits.is_empty() and player.traits[0] != null:
			row.text += " · " + player.traits[0].display_name
		if not _game.can_player_enter(player):
			row.text += " · Unavailable this quarter" if not _game.is_player_disqualified(player) else " · Disqualified"
		_bench_rows.add_child(row)
		_bench_picker.add_item("%s · %s" % [Player.Position.keys()[player.position], player.display_name])
	if reserves.is_empty():
		var empty_row := Label.new()
		empty_row.text = "No bench players"
		_bench_rows.add_child(empty_row)
		_bench_picker.add_item("No bench players")
		_bench_picker.set_item_disabled(0, true)
	_status.text = ""
	_update_substitute_availability(reserves)
	_update_bench_detail(_bench_picker.selected)


func _update_substitute_availability(reserves: Array[Player]) -> void:
	var selected_reserve: Player
	if _bench_picker.selected >= 0 and _bench_picker.selected < reserves.size():
		selected_reserve = reserves[_bench_picker.selected]
	_substitute_button.disabled = reserves.is_empty() or not _game.can_player_enter(selected_reserve)
	_update_action_focus_path()


func _update_action_focus_path() -> void:
	if _bench_picker == null or _substitute_button == null or _continue_button == null:
		return
	var next_control := _substitute_button if not _substitute_button.disabled else _continue_button
	_bench_picker.focus_next = _bench_picker.get_path_to(next_control)


func _focus_roster() -> void:
	if is_open and _starter_picker != null and _starter_picker.is_visible_in_tree():
		_starter_picker.grab_focus()


func _player_summary(player: Player) -> String:
	if player.stats == null:
		return "Attributes not assigned"
	var pieces: PackedStringArray = []
	for stat: int in PlayerStats.Stat.values():
		var label: String = PlayerStats.Stat.keys()[stat].replace("_", "")
		pieces.append("%s %d" % [label, player.stat_value(stat)])
	var lines := PackedStringArray()
	for start in range(0, pieces.size(), 6):
		lines.append("  ".join(pieces.slice(start, mini(start + 6, pieces.size()))))
	return "\n".join(lines)


func _on_bench_selected(index: int) -> void:
	_update_substitute_availability(_roster.bench_players())
	_update_bench_detail(index)


func _update_bench_detail(index: int) -> void:
	if _bench_detail == null or _roster == null:
		return
	var reserves := _roster.bench_players()
	if index < 0 or index >= reserves.size():
		_bench_detail.text = "Select a bench player to view attributes."
		return
	var player := reserves[index]
	_bench_detail.text = "%s attributes\n%s%s" % [
		player.display_name, _player_summary(player), _trait_summary(player),
	]


func _trait_summary(player: Player) -> String:
	if player == null or player.traits.is_empty() or player.traits[0] == null:
		return "\nNo playstyle trait"
	var player_trait := player.traits[0]
	return "\n%s\n%s" % [player_trait.display_name, player_trait.draft_copy]


func _clear_rows(container: VBoxContainer) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_substitute_pressed() -> void:
	substitute_requested.emit(_starter_picker.selected, _bench_picker.selected)


func _on_continue_pressed() -> void:
	continue_requested.emit()
