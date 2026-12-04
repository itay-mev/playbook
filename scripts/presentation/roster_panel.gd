class_name RosterPanel
extends PanelContainer
## Quarter-break / timeout roster panel (#162): the one card language —
## cream paper, thick ink outline, opaque — with mini player profiles for
## the starters (face, name, position, overall, positional ability, heat
## and exhaustion pips) and compact bench boxes. Drag-and-drop subs kept
## (#119). Recovery (#181) shows per player: the exhaustion pips tick down
## from the pre-recovery value and a "-1 EXH" badge marks who recovered.
## Dismiss by Continue, click-off (backdrop, owned by the match scene), or
## Esc (also routed to Continue by the match scene).

signal substitute_requested(starter_index: int, bench_index: int)
signal continue_requested

const Portrait := preload("res://scripts/presentation/roster_recovery_portrait.gd")

class PlayerBox extends Button:
	signal drop_requested(source_kind: String, source_index: int, target_kind: String, target_index: int)
	var roster_kind := ""
	var roster_index := -1
	var roster_owner_id := 0
	var player_name := ""

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if get_viewport().gui_is_dragging():
			var preview := Label.new()
			preview.text = player_name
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


## Small pip row: filled circles for the current value, hollow circles for
## the rest. Heat uses the fiery-orange signal, exhaustion the lightish blue
## (questionnaire Q21). Drawn, not text, so VT323 never has to render a
## glyph it does not have.
class PipRow extends Control:
	var pip_count := 0
	var filled := 0
	var pip_color := PlaybookTheme.HEAT

	func configure(count: int, value: int, color: Color) -> void:
		pip_count = maxi(count, 0)
		filled = clampi(value, 0, pip_count)
		pip_color = color
		custom_minimum_size = Vector2(pip_count * 10.0 + 4.0, 11.0)
		queue_redraw()

	func set_filled(value: int) -> void:
		filled = clampi(value, 0, pip_count)
		queue_redraw()

	func _draw() -> void:
		var radius := 3.5
		for index in pip_count:
			var center := Vector2(radius + 2.0 + index * (radius * 2.0 + 3.0), size.y * 0.5)
			if index < filled:
				draw_circle(center, radius, pip_color)
			else:
				draw_arc(center, radius, 0.0, TAU, 12, pip_color, 1.5, true)


## Positional ability names by position index. Mirrors the ABILITIES list in
## scenes/campaign_draft.gd; the Ability resource itself carries no name.
const POSITIONAL_ABILITIES := ["Floor General", "Sharpshooter", "Lockdown", "Glass Cleaner", "Rim Protector"]
# Three uses cost 15 percentage points at the default shot penalty.
const EXHAUSTED_AT := 3
## Exhaustion pips shown even at zero, so the row reads the same every open.
const EXHAUSTION_PIP_FLOOR := 6

var is_open: bool = false
var _roster: TeamRoster
var _game: GameState
var _title_label: Label
var _active_rows: HFlowContainer
var _bench_rows: HFlowContainer
var _status: Label
var _bench_detail: Label
var _substitute_button: Button
var _continue_button: Button
var _selected_starter := -1
var _selected_bench := -1
## Recovery applied by the timeout / quarter break that opened this panel:
## {Player: pips recovered}. Drives the badges and the pip tick-down.
var _recovery: Dictionary = {}
var _appearances: StarterAppearances
var _drafted_appearances: Dictionary = {}
var _animate_recovery := false
var _exhaustion_pips: Dictionary = {}
var _recovery_tweens: Array[Tween] = []


func _ready() -> void:
	custom_minimum_size = Vector2(860, 520)
	add_theme_stylebox_override("panel", PlaybookTheme.paper_panel_box())
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", 8)
	add_child(frame)
	var title := Label.new()
	title.name = "Title"
	title.text = "Quarter break · Roster"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	title.add_theme_color_override("font_color", PlaybookTheme.INK)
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
	var active_title := Label.new()
	active_title.text = "On court"
	active_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_HEADING)
	active_title.add_theme_color_override("font_color", PlaybookTheme.INK)
	content.add_child(active_title)
	_active_rows = HFlowContainer.new()
	_active_rows.name = "StarterBoxes"
	_active_rows.add_theme_constant_override("separation", 2)
	content.add_child(_active_rows)
	var bench_title := Label.new()
	bench_title.text = "Bench · drag onto a starter to swap"
	bench_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_HEADING)
	bench_title.add_theme_color_override("font_color", PlaybookTheme.INK)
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
	_bench_detail.name = "BenchDetail"
	_bench_detail.custom_minimum_size = Vector2(0, 72)
	_bench_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bench_detail.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	_bench_detail.add_theme_color_override("font_color", PlaybookTheme.INK)
	content.add_child(_bench_detail)
	var actions := HBoxContainer.new()
	actions.name = "ActionRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	frame.add_child(actions)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	_status.add_theme_color_override("font_color", PlaybookTheme.INK)
	actions.add_child(_status)
	_substitute_button = Button.new()
	_substitute_button.name = "SubstituteButton"
	_substitute_button.text = "Substitute"
	_substitute_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
	_substitute_button.add_theme_color_override("font_color", PlaybookTheme.INK)
	_substitute_button.add_theme_stylebox_override("normal", PlaybookTheme.secondary_button_box())
	_substitute_button.add_theme_stylebox_override("hover", PlaybookTheme.secondary_button_box())
	_substitute_button.add_theme_stylebox_override("pressed", PlaybookTheme.secondary_button_box())
	_substitute_button.add_theme_stylebox_override("disabled", _disabled_button_box())
	_substitute_button.pressed.connect(_on_substitute_pressed)
	actions.add_child(_substitute_button)
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "Continue"
	_continue_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
	_continue_button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_continue_button.add_theme_color_override("font_hover_color", PlaybookTheme.TEXT_ON_DARK)
	_continue_button.add_theme_stylebox_override("normal", PlaybookTheme.primary_button_box())
	_continue_button.add_theme_stylebox_override("hover", PlaybookTheme.primary_button_hover_box())
	_continue_button.add_theme_stylebox_override("pressed", PlaybookTheme.primary_button_box())
	_continue_button.pressed.connect(_on_continue_pressed)
	actions.add_child(_continue_button)
	_substitute_button.focus_next = _substitute_button.get_path_to(_continue_button)
	_update_action_focus_path()


func open_roster(
	roster: TeamRoster, state: GameState, title: String = "Quarter break · Roster",
	recovery: Dictionary = {}, appearances: StarterAppearances = null,
	drafted_appearances: Dictionary = {},
) -> void:
	var newly_opened := not is_open
	_roster = roster
	_game = state
	_recovery = recovery.duplicate()
	_appearances = appearances
	_drafted_appearances = drafted_appearances.duplicate()
	if _title_label != null:
		_title_label.text = title
	_animate_recovery = newly_opened and not _recovery.is_empty()
	is_open = true
	visible = true
	_refresh()
	if newly_opened:
		call_deferred("_focus_roster")


func close_roster() -> void:
	_kill_recovery_tweens()
	is_open = false
	visible = false


## Rebuild the rows after a substitution without touching the stored
## recovery, appearances, or animation state.
func reopen_roster(title: String) -> void:
	if _title_label != null:
		_title_label.text = title
	_animate_recovery = false
	_refresh()


## Overall is the rounded mean of all 0–99 attributes — the same definition
## the draft screen and free-agent offer use.
static func overall_rating(player: Player) -> int:
	if player == null:
		return 0
	var total := 0
	for stat: int in PlayerStats.Stat.values():
		total += player.stat_value(stat)
	return roundi(float(total) / float(PlayerStats.Stat.values().size()))


static func ability_name(player: Player) -> String:
	if player == null or player.position < 0 or player.position >= POSITIONAL_ABILITIES.size():
		return ""
	return POSITIONAL_ABILITIES[player.position]


func _refresh() -> void:
	if _game == null or _roster == null:
		return
	_kill_recovery_tweens()
	_clear_rows(_active_rows)
	_clear_rows(_bench_rows)
	_exhaustion_pips.clear()
	_selected_starter = -1
	_selected_bench = -1
	var reserves := _roster.bench_players()
	for index in _game.roster.size():
		var player := _game.roster[index]
		var fatigue := _game.get_player_exhaustion(player)
		var box := _make_player_box("starter", index, player)
		box.player_name = player.display_name
		box.tooltip_text = "%s slot · %s\n%s\nPF %d · EXH %d%s" % [
			Player.Position.keys()[_game.get_player_lineup_slot(player)], Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), fatigue,
			" !" if fatigue >= EXHAUSTED_AT else "",
		]
		if not player.traits.is_empty() and player.traits[0] != null:
			box.tooltip_text += " · " + player.traits[0].display_name
		if fatigue >= EXHAUSTED_AT:
			box.tooltip_text += "\nExhausted, consider a swap" if not reserves.is_empty() else "\nExhausted"
		_active_rows.add_child(box)
	for index in reserves.size():
		var player := reserves[index]
		var recovered := int(_recovery.get(player, 0))
		var row := _make_player_box("bench", index, player)
		row.player_name = player.display_name
		row.text = "%s\n%s\nPF %d · EXH %d%s" % [
			Player.Position.keys()[player.position], player.display_name,
			_game.get_player_personal_fouls(player), _game.get_player_exhaustion(player),
			" · -%d EXH" % recovered if recovered > 0 else "",
		]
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
		empty_row.add_theme_color_override("font_color", PlaybookTheme.INK)
		_bench_rows.add_child(empty_row)
	_status.text = ""
	_substitute_button.disabled = true
	_bench_detail.text = "Select players, then Substitute, or drag a bench player onto a starter."
	_update_action_focus_path()
	_update_selection_styles()
	_play_recovery_animation()


func _make_player_box(kind: String, index: int, player: Player) -> PlayerBox:
	var box := PlayerBox.new()
	box.focus_mode = Control.FOCUS_ALL
	box.roster_kind = kind
	box.roster_index = index
	box.roster_owner_id = get_instance_id()
	box.add_theme_stylebox_override("normal", _player_box_style(kind, false))
	box.add_theme_stylebox_override("hover", _player_box_style(kind, false))
	box.add_theme_stylebox_override("pressed", _player_box_style(kind, false))
	box.add_theme_stylebox_override("disabled", _disabled_button_box())
	box.drop_requested.connect(_on_player_box_drop)
	box.pressed.connect(_on_player_box_selected.bind(kind, index))
	if kind == "starter":
		box.custom_minimum_size = Vector2(160, 148)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_build_mini_profile(box, player)
	else:
		box.custom_minimum_size = Vector2(108, 72)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
		box.add_theme_color_override("font_color", PlaybookTheme.INK)
		box.alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.clip_text = true
	return box


## Mini player profile (questionnaire Q10, timeout revamp): face with heat /
## exhaustion rings, name, position + overall, positional ability, heat and
## exhaustion pips, recovery badge. The profile is display-only — the
## PlayerBox underneath keeps the click-select and drag-and-drop behavior.
func _build_mini_profile(box: PlayerBox, player: Player) -> void:
	var profile := VBoxContainer.new()
	profile.name = "Profile"
	profile.set_anchors_preset(Control.PRESET_FULL_RECT)
	profile.offset_left = 4.0
	profile.offset_top = 4.0
	profile.offset_right = -4.0
	profile.offset_bottom = -4.0
	profile.add_theme_constant_override("separation", 2)
	profile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(profile)
	var top := HBoxContainer.new()
	top.name = "Top"
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile.add_child(top)
	var portrait := Portrait.new()
	portrait.name = "Portrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var appearance_profile: Dictionary = _drafted_appearances.get(String(player.id), {})
	portrait.configure(
		player, _appearances, int(player.position), appearance_profile,
		_game.get_player_heat(player), _game.get_player_exhaustion(player),
	)
	top.add_child(portrait)
	var identity := VBoxContainer.new()
	identity.name = "Identity"
	identity.add_theme_constant_override("separation", 0)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(identity)
	var name_label := _profile_label(identity, "Name", player.display_name, PlaybookTheme.FONT_NAME, PlaybookTheme.INK)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_profile_label(identity, "PositionOverall", "%s · OVR %d" % [
		Player.Position.keys()[player.position], overall_rating(player),
	], PlaybookTheme.FONT_META, PlaybookTheme.PAPER_MUTED)
	_profile_label(identity, "Ability", ability_name(player), PlaybookTheme.FONT_META, PlaybookTheme.PAPER_MUTED)
	_pip_row(profile, "HeatRow", "HEAT", player.heat_cap,
		_game.get_player_heat(player), PlaybookTheme.HEAT)
	var exhaustion := _game.get_player_exhaustion(player)
	var recovered := int(_recovery.get(player, 0))
	var exh_row := _pip_row(profile, "ExhRow", "EXH", maxi(EXHAUSTION_PIP_FLOOR, exhaustion),
		exhaustion, PlaybookTheme.EXHAUSTION)
	var pips: PipRow = exh_row.get_node("Pips")
	_exhaustion_pips[player] = pips
	var badge := Label.new()
	badge.name = "RecoveryBadge"
	badge.text = "-%d EXH" % recovered
	badge.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	badge.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = recovered > 0
	exh_row.add_child(badge)
	var status := Label.new()
	status.name = "Status"
	status.text = "Exhausted" if exhaustion >= EXHAUSTED_AT else ""
	status.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	status.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.visible = exhaustion >= EXHAUSTED_AT
	profile.add_child(status)


func _profile_label(parent: Control, node_name: String, text: String, font_size: int, font_color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _pip_row(parent: Control, node_name: String, caption: String, count: int, value: int, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
	caption_label.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption_label)
	var pips := PipRow.new()
	pips.name = "Pips"
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.configure(count, value, color)
	row.add_child(pips)
	return row


func _player_box_style(kind: String, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PlaybookTheme.PAPER_DEEP if kind == "starter" else PlaybookTheme.PAPER_TILE
	style.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	style.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	style.border_color = PlaybookTheme.ACCENT if selected else PlaybookTheme.INK
	style.content_margin_left = 4
	style.content_margin_top = 4
	style.content_margin_right = 4
	style.content_margin_bottom = 4
	return style


func _disabled_button_box() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PlaybookTheme.PAPER_DISABLED
	style.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	style.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	style.border_color = PlaybookTheme.PAPER_DISABLED_BORDER
	return style


## On a fresh open, recovered players' exhaustion pips tick down from the
## pre-recovery value to the current one over one slide duration.
func _play_recovery_animation() -> void:
	if not _animate_recovery:
		return
	_animate_recovery = false
	for player: Player in _recovery:
		var pips: PipRow = _exhaustion_pips.get(player)
		var recovered := int(_recovery[player])
		if pips == null or recovered <= 0 or _game == null:
			continue
		var current := _game.get_player_exhaustion(player)
		pips.set_filled(current + recovered)
		var tween := create_tween()
		tween.tween_method(_set_pip_filled.bind(pips), float(current + recovered), float(current), PlaybookTheme.SLIDE_DURATION)
		_recovery_tweens.append(tween)


func _set_pip_filled(value: float, pips: PipRow) -> void:
	if pips != null and is_instance_valid(pips):
		pips.set_filled(roundi(value))


func _kill_recovery_tweens() -> void:
	for tween: Tween in _recovery_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_recovery_tweens.clear()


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
	_update_selection_styles()


func _update_selection_styles() -> void:
	for row: Node in _active_rows.get_children() + _bench_rows.get_children():
		if row is PlayerBox:
			var box := row as PlayerBox
			var selected := (box.roster_kind == "starter" and box.roster_index == _selected_starter) \
				or (box.roster_kind == "bench" and box.roster_index == _selected_bench)
			var style := _player_box_style(box.roster_kind, selected)
			box.add_theme_stylebox_override("normal", style)
			box.add_theme_stylebox_override("hover", style)
			box.add_theme_stylebox_override("pressed", style)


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
