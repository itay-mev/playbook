class_name RosterPanel
extends PanelContainer
## Small roster view shared by quarter-break and future intermission flows.

signal substitute_requested(starter_index: int, bench_index: int)
signal continue_requested

class PlayerBox extends Button:
	signal drop_requested(source_kind: String, source_index: int, target_kind: String, target_index: int)
	var roster_kind := ""
	var roster_index := -1
	var roster_owner_id := 0

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if get_viewport().gui_is_dragging():
			var preview := Label.new()
			preview.text = text
			set_drag_preview(preview)
		return {
			"playbook_roster_drag": true,
			"roster_kind": roster_kind,
			"roster_index": roster_index,
			"owner_id": roster_owner_id,
		}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("playbook_roster_drag", false) \
			and int(data.get("owner_id", 0)) == roster_owner_id \
			and data.get("roster_kind", "") != roster_kind

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		drop_requested.emit(str(data.roster_kind), int(data.roster_index), roster_kind, roster_index)

# Three uses cost 15 percentage points at the default shot penalty.
const EXHAUSTED_AT := 3
# Exhaustion warning lives in PlaybookTheme (scripts/theme.gd).

var is_open: bool = false
var _roster: TeamRoster
var _game: GameState
var _title_label: Label
var _recovery_summary: Label
var _active_rows: HFlowContainer
var _bench_rows: HFlowContainer
var _status: Label
var _bench_detail: Label
var _substitute_button: Button
var _continue_button: Button
var _selected_starter := -1
var _selected_bench := -1


func _ready() -> void:
	custom_minimum_size = Vector2(620, 410)
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", 8)
	add_child(frame)
	var title := Label.new()
	title.name = "Title"
	title.text = "Quarter break · Roster"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	frame.add_child(title)
	_title_label = title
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
	_recovery_summary = Label.new()
	_recovery_summary.name = "TimeoutRecovery"
	_recovery_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_recovery_summary.hide()
	content.add_child(_recovery_summary)
	var active_title := Label.new()
	active_title.text = "On court"
	content.add_child(active_title)
	_active_rows = HFlowContainer.new()
	_active_rows.name = "StarterBoxes"
	_active_rows.add_theme_constant_override("separation", 2)
	content.add_child(_active_rows)
	var bench_title := Label.new()
	bench_title.text = "Bench · drag onto a starter to swap"
	content.add_child(bench_title)
	var scroll := ScrollContainer.new()
	scroll.name = "BenchScroll"
	scroll.custom_minimum_size = Vector2(0, 92)
	content.add_child(scroll)
	_bench_rows = HFlowContainer.new()
	_bench_rows.name = "BenchBoxes"
	_bench_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_bench_rows)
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
	_substitute_button.focus_next = _substitute_button.get_path_to(_continue_button)
	_update_action_focus_path()


func open_roster(
	roster: TeamRoster, state: GameState, title: String = "Quarter break · Roster",
	show_timeout_recovery: bool = false,
) -> void:
	var newly_opened := not is_open
	_roster = roster
	_game = state
	if _title_label != null:
		_title_label.text = title
	_recovery_summary.visible = show_timeout_recovery
	if show_timeout_recovery:
		var recovered := state.get_last_timeout_recovery()
		var entries := PackedStringArray()
		for player: Player in recovered:
			entries.append("%s (−%d EXH)" % [player.display_name, recovered[player]])
		_recovery_summary.text = "No players recovered exhaustion." if entries.is_empty() \
			else "Recovered exhaustion · " + ", ".join(entries)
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
	_selected_starter = -1
	_selected_bench = -1
	var reserves := _roster.bench_players()
	for index in _game.roster.size():
		var player := _game.roster[index]
		var fatigue := _game.get_player_exhaustion(player)
		var row := _make_player_box("starter", index, "%s slot · %s\n%s\nPF %d · EXH %d%s" % [
			Player.Position.keys()[_game.get_player_lineup_slot(player)], Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), fatigue,
			" !" if fatigue >= EXHAUSTED_AT else "",
		])
		if not player.traits.is_empty() and player.traits[0] != null:
			row.text += " · " + player.traits[0].display_name
		row.tooltip_text = row.text
		if fatigue >= EXHAUSTED_AT:
			row.text += "\nExhausted"
			row.add_theme_color_override("font_color", PlaybookTheme.WARNING)
			row.tooltip_text += "\nExhausted, consider a swap" if not reserves.is_empty() else "\nExhausted"
		_active_rows.add_child(row)
	for index in reserves.size():
		var player := reserves[index]
		var row := _make_player_box("bench", index, "%s\n%s\nPF %d · EXH %d" % [
			Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), _game.get_player_exhaustion(player),
		])
		if not player.traits.is_empty() and player.traits[0] != null:
			row.text += " · " + player.traits[0].display_name
		row.tooltip_text = row.text
		if not _game.can_player_enter(player):
			row.disabled = true
			row.focus_mode = Control.FOCUS_NONE
			row.tooltip_text += "\nDisqualified" if _game.is_player_disqualified(player) else "\nUnavailable this quarter"
		_bench_rows.add_child(row)
	if reserves.is_empty():
		var empty_row := Label.new()
		empty_row.text = "No bench players"
		_bench_rows.add_child(empty_row)
	_status.text = ""
	_substitute_button.disabled = true
	_bench_detail.text = "Select players, then Substitute, or drag a bench player onto a starter."
	_update_action_focus_path()


func _make_player_box(kind: String, index: int, label_text: String) -> PlayerBox:
	var box := PlayerBox.new()
	box.custom_minimum_size = Vector2(108, 72)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.text = label_text
	box.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.clip_text = true
	box.roster_kind = kind
	box.roster_index = index
	box.roster_owner_id = get_instance_id()
	box.focus_mode = Control.FOCUS_ALL
	var style := StyleBoxFlat.new()
	style.bg_color = PlaybookTheme.ROSTER_STARTER if kind == "starter" else PlaybookTheme.ROSTER_BENCH
	style.set_corner_radius_all(PlaybookTheme.CORNER_PANEL)
	style.set_border_width_all(PlaybookTheme.OUTLINE_FINE)
	style.border_color = PlaybookTheme.ROSTER_BORDER
	box.add_theme_stylebox_override("normal", style)
	box.add_theme_stylebox_override("hover", style.duplicate())
	box.add_theme_stylebox_override("pressed", style.duplicate())
	box.drop_requested.connect(_on_player_box_drop)
	box.pressed.connect(_on_player_box_selected.bind(kind, index))
	return box


func _on_player_box_selected(kind: String, index: int) -> void:
	if kind == "starter":
		_selected_starter = index
	else:
		_selected_bench = index
		_update_bench_detail(index)
	var reserves := _roster.bench_players()
	var reserve_available := _selected_bench >= 0 and _selected_bench < reserves.size() \
		and _game.can_player_enter(reserves[_selected_bench])
	_substitute_button.disabled = _selected_starter < 0 or not reserve_available
	_update_action_focus_path()


func _update_action_focus_path() -> void:
	if _active_rows == null or _bench_rows == null or _substitute_button == null or _continue_button == null:
		return
	var player_boxes: Array[Control] = []
	for row: Node in _active_rows.get_children() + _bench_rows.get_children():
		if row is PlayerBox and (row as PlayerBox).focus_mode != Control.FOCUS_NONE:
			player_boxes.append(row)
	for index in player_boxes.size() - 1:
		player_boxes[index].focus_next = player_boxes[index].get_path_to(player_boxes[index + 1])
	if not player_boxes.is_empty():
		var last := player_boxes[-1]
		var next_control := _substitute_button if not _substitute_button.disabled else _continue_button
		last.focus_next = last.get_path_to(next_control)
	if not _substitute_button.disabled:
		_substitute_button.focus_next = _substitute_button.get_path_to(_continue_button)


func _focus_roster() -> void:
	if is_open and _active_rows != null and _active_rows.get_child_count() > 0:
		(_active_rows.get_child(0) as Control).grab_focus()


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


func _clear_rows(container: Container) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_substitute_pressed() -> void:
	if _selected_starter >= 0 and _selected_bench >= 0:
		substitute_requested.emit(_selected_starter, _selected_bench)


func _on_player_box_drop(source_kind: String, source_index: int, target_kind: String, target_index: int) -> void:
	if source_kind == "bench" and target_kind == "starter":
		if source_index >= 0 and source_index < _roster.bench_players().size() \
			and _game.can_player_enter(_roster.bench_players()[source_index]):
			substitute_requested.emit(target_index, source_index)
	elif source_kind == "starter" and target_kind == "bench":
		if target_index >= 0 and target_index < _roster.bench_players().size() \
			and _game.can_player_enter(_roster.bench_players()[target_index]):
			substitute_requested.emit(source_index, target_index)


func _on_continue_pressed() -> void:
	continue_requested.emit()
