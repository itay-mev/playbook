class_name RosterRecoveryOverlay
extends Control
## Viewport-aligned roster controls for the live match.

signal opened

const IconArt := preload("res://scripts/presentation/icon_art.gd")
const Portrait := preload("res://scripts/presentation/roster_recovery_portrait.gd")
const STAT_GROUPS: Array[Dictionary] = [
	{"label": "Finishing", "stats": [PlayerStats.Stat.CLOSE_SHOT, PlayerStats.Stat.DRIVING_LAYUP]},
	{"label": "Shooting", "stats": [PlayerStats.Stat.MID_RANGE_SHOT, PlayerStats.Stat.THREE_POINT_SHOT, PlayerStats.Stat.FREE_THROW]},
	{"label": "Playmaking", "stats": [PlayerStats.Stat.PASS_ACCURACY, PlayerStats.Stat.BALL_HANDLE, PlayerStats.Stat.SPEED_WITH_BALL]},
	{"label": "Defense", "stats": [PlayerStats.Stat.INTERIOR_DEFENSE, PlayerStats.Stat.PERIMETER_DEFENSE, PlayerStats.Stat.STEAL, PlayerStats.Stat.BLOCK, PlayerStats.Stat.AGGRESSION]},
	{"label": "Rebounding", "stats": [PlayerStats.Stat.OFFENSIVE_REBOUND, PlayerStats.Stat.DEFENSIVE_REBOUND]},
	{"label": "Physicals", "stats": [PlayerStats.Stat.SPEED, PlayerStats.Stat.STRENGTH, PlayerStats.Stat.VERTICAL, PlayerStats.Stat.STAMINA]},
]
const STAT_SHORT_LABELS := ["FIN", "SHT", "PLY", "DEF", "REB", "PHY"]
const SECONDARY_HOVER_OPACITY := 0.85
const KEYBOARD_FOCUS_ACTIONS := [
	"ui_accept", "ui_focus_next", "ui_focus_prev",
	"ui_up", "ui_down", "ui_left", "ui_right",
]
# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

var _game: GameState
var _appearances: StarterAppearances
var _drafted_appearances: Dictionary = {}
var _open := false
var _bench_button: Button
var _deck_viewer: DeckViewer
var _playbook_button: Button
var _backdrop: ColorRect
var _modal: PanelContainer
var _close_button: Button
var _roster_columns: HBoxContainer
var _previous_focus: Control
var _show_keyboard_focus := true
var _pointer_focus_style := StyleBoxEmpty.new()

@onready var _icon_sheet := IconArt.load_texture()


class BenchGlyph extends Control:
	@onready var _icon_sheet := IconArt.load_texture()

	func _draw() -> void:
		if IconArt.draw_mark(self, _icon_sheet, IconArt.BENCH, Vector2(size.x * 0.5, 13)):
			return
		var seat_width := 30.0
		var gap := 4.0
		var left := (size.x - seat_width * 3.0 - gap * 2.0) * 0.5
		draw_line(Vector2(left - 2.0, 19.0), Vector2(left + seat_width * 3.0 + gap * 2.0 + 2.0, 19.0), Color("#8b6549"), 3.0)
		for seat in 3:
			var x := left + seat * (seat_width + gap)
			var back := Rect2(x + 2.0, 1.0, seat_width - 4.0, 8.0)
			var cushion := Rect2(x, 10.0, seat_width, 8.0)
			draw_rect(back, Color("#d19a62"))
			draw_rect(back, Color("#573c2d"), false, 1.0)
			draw_rect(cushion, Color("#b77e4e"))
			draw_rect(cushion, Color("#573c2d"), false, 1.0)
			for leg_x in [x + 3.0, x + seat_width - 4.0]:
				draw_line(Vector2(leg_x, 18.0), Vector2(leg_x - 1.0, 24.0), Color("#8b6549"), 2.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_bench_button()
	_make_modal()
	_deck_viewer = DeckViewer.new()
	_deck_viewer.name = "DeckViewer"
	add_child(_deck_viewer)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func set_roster(state: GameState, appearances: StarterAppearances, profiles: Dictionary) -> void:
	_game = state
	_appearances = appearances
	_drafted_appearances = profiles
	if _open:
		_refresh_rows()


func set_view_enabled(enabled: bool) -> void:
	if _bench_button == null:
		return
	_bench_button.visible = enabled
	_bench_button.disabled = not enabled
	if not enabled and _open:
		_close_modal(false)


func is_open() -> bool:
	return _open


static func category_rating(player: Player, group_index: int) -> int:
	if player == null or group_index < 0 or group_index >= STAT_GROUPS.size():
		return PlayerStats.NEUTRAL
	var group: Dictionary = STAT_GROUPS[group_index]
	var stats: Array = group["stats"]
	var total := 0
	for stat: PlayerStats.Stat in stats:
		total += player.stat_value(stat)
	return roundi(float(total) / float(stats.size()))


func _make_bench_button() -> void:
	_bench_button = Button.new()
	_bench_button.name = "RosterBenchToggle"
	_bench_button.text = "Roster"
	_bench_button.tooltip_text = "Open player roster"
	_bench_button.focus_mode = Control.FOCUS_ALL
	_bench_button.z_index = 3
	_bench_button.custom_minimum_size = Vector2(136, 62)
	_bench_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_bench_button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_bench_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_bench_button.add_theme_stylebox_override("normal", _button_box(PlaybookTheme.ROSTER_BUTTON))
	_bench_button.add_theme_stylebox_override("hover", _button_box(PlaybookTheme.ROSTER_BUTTON_HOVER))
	_bench_button.add_theme_stylebox_override("pressed", _button_box(PlaybookTheme.ROSTER_BUTTON_PRESSED))
	_bench_button.pressed.connect(_toggle_open)
	add_child(_bench_button)
	var glyph := BenchGlyph.new()
	glyph.name = "ConnectedBenchSeats"
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glyph.offset_left = 10.0
	glyph.offset_top = 2.0
	glyph.offset_right = -10.0
	glyph.offset_bottom = 29.0
	_bench_button.add_child(glyph)


## One card language (#159): the bottom-left Roster button is a secondary
## button — dark fill, thick ink border like every other button.
func _button_box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_MEDIUM)
	box.content_margin_top = 30
	box.content_margin_bottom = 4
	return box


func _make_modal() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "RosterBackdrop"
	_backdrop.color = PlaybookTheme.BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.hide()
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_modal = PanelContainer.new()
	_modal.name = "RosterModal"
	_modal.add_theme_stylebox_override("panel", roster_modal_box())
	_modal.hide()
	add_child(_modal)
	var frame := VBoxContainer.new()
	frame.name = "RosterFrame"
	frame.add_theme_constant_override("separation", 8)
	_modal.add_child(frame)
	var heading := HBoxContainer.new()
	heading.name = "RosterHeading"
	frame.add_child(heading)
	var title := Label.new()
	title.text = "TEAM ROSTER"
	title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_HEADING)
	title.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_close_button = Button.new()
	_close_button.name = "RosterClose"
	_close_button.text = "Close"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.pressed.connect(_close_modal)
	heading.add_child(_close_button)
	_playbook_button = Button.new()
	_playbook_button.name = "RosterPlaybook"
	_playbook_button.text = "Playbook"
	_playbook_button.tooltip_text = "View the full playbook"
	_playbook_button.focus_mode = Control.FOCUS_ALL
	_playbook_button.pressed.connect(_open_deck_viewer)
	heading.add_child(_playbook_button)
	_style_secondary_hover(_close_button)
	_style_secondary_hover(_playbook_button)
	_close_button.focus_next = _close_button.get_path_to(_bench_button)
	_close_button.focus_previous = _close_button.get_path_to(_playbook_button)
	_playbook_button.focus_next = _playbook_button.get_path_to(_close_button)
	_playbook_button.focus_previous = _playbook_button.get_path_to(_bench_button)
	_bench_button.focus_next = _bench_button.get_path_to(_playbook_button)
	_bench_button.focus_previous = _bench_button.get_path_to(_close_button)
	var roster_scroll := ScrollContainer.new()
	roster_scroll.name = "RosterRowsScroll"
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.add_child(roster_scroll)
	_roster_columns = HBoxContainer.new()
	_roster_columns.add_theme_constant_override("separation", 14)
	_roster_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(_roster_columns)
	_modal.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# The modal's interactive containers are added after the toggle. Keep the
	# toggle last so it remains a real close target above the modal surface.
	_bench_button.move_to_front()


func _style_secondary_hover(button: Button) -> void:
	var hover := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	hover.bg_color.a *= SECONDARY_HOVER_OPACITY
	hover.border_color.a *= SECONDARY_HOVER_OPACITY
	button.add_theme_stylebox_override("hover", hover)
	var hover_text := button.get_theme_color("font_color")
	hover_text.a *= SECONDARY_HOVER_OPACITY
	button.add_theme_color_override("font_hover_color", hover_text)


static func roster_modal_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.ARENA_PANEL
	box.border_color = PlaybookTheme.PANEL_EDGE
	box.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	box.set_corner_radius_all(PlaybookTheme.CORNER_MODAL)
	box.content_margin_left = 14
	box.content_margin_top = 12
	box.content_margin_right = 14
	box.content_margin_bottom = 12
	return box


func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var viewport_size := get_viewport_rect().size
	size = viewport_size
	if _bench_button != null:
		_bench_button.position = Vector2(16.0,
			viewport_size.y - maxf(_bench_button.size.y, 62.0) - 5.0)
	if _modal != null:
		var modal_size := Vector2(minf(viewport_size.x - 32.0, 940.0), minf(viewport_size.y - 152.0, 458.0))
		modal_size.x = maxf(modal_size.x, 360.0)
		modal_size.y = maxf(modal_size.y, 300.0)
		_modal.size = modal_size
		_modal.position = (viewport_size - modal_size) * 0.5


func _toggle_open() -> void:
	if _open:
		_close_modal()
	else:
		_open_modal()


func _open_modal() -> void:
	_refresh_rows()
	_previous_focus = get_viewport().gui_get_focus_owner()
	_open = true
	_backdrop.show()
	_modal.show()
	opened.emit()
	_close_button.grab_focus()


func _close_modal(restore_focus: bool = true) -> void:
	if _deck_viewer != null:
		_deck_viewer.close_deck()
	_open = false
	_modal.hide()
	_backdrop.hide()
	if not restore_focus:
		return
	if _previous_focus != null and is_instance_valid(_previous_focus) \
		and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree() \
		and _previous_focus.focus_mode != Control.FOCUS_NONE:
		_previous_focus.grab_focus()
	else:
		_bench_button.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_set_keyboard_focus_visible(false)
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	for action: String in KEYBOARD_FOCUS_ACTIONS:
		if event.is_action_pressed(action):
			_set_keyboard_focus_visible(true)
			break
	if not _open or _deck_viewer.is_open():
		return
	var key_event := event as InputEventKey
	if key_event.is_action_pressed("ui_cancel"):
		_close_modal()
		get_viewport().set_input_as_handled()
		return
	if key_event.is_action_pressed("ui_accept") or key_event.is_action_pressed("ui_focus_next") \
		or key_event.is_action_pressed("ui_focus_prev"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused not in [_bench_button, _close_button, _playbook_button]:
			_close_button.grab_focus()
			get_viewport().set_input_as_handled()


func _set_keyboard_focus_visible(show_focus: bool) -> void:
	if _show_keyboard_focus == show_focus:
		return
	_show_keyboard_focus = show_focus
	# Keep focus transfers intact, including DeckViewer restoring Playbook.
	for button: Button in [_bench_button, _close_button, _playbook_button]:
		if show_focus:
			button.remove_theme_stylebox_override("focus")
		else:
			button.add_theme_stylebox_override("focus", _pointer_focus_style)


func _open_deck_viewer() -> void:
	if _game == null or _deck_viewer == null:
		return
	_deck_viewer.open_deck(_game.deck)


func _refresh_rows() -> void:
	if _roster_columns == null:
		return
	for child: Node in _roster_columns.get_children():
		_roster_columns.remove_child(child)
		child.queue_free()
	if _game == null:
		return
	var starters: Array[Player] = _game.roster.duplicate()
	var reserves := _game.get_bench_roster()
	_add_roster_column("ON COURT", starters)
	_add_roster_column("BENCH", reserves)


func _add_roster_column(title_text: String, players: Array[Player]) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	_roster_columns.add_child(column)
	var heading := Label.new()
	heading.text = title_text
	heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	heading.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
	column.add_child(heading)
	if players.is_empty():
		var empty := Label.new()
		empty.text = "No bench players"
		empty.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
		column.add_child(empty)
		return
	for index in players.size():
		_add_player_row(column, players[index])


func _add_player_row(parent: Control, player: Player) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 70)
	card.add_theme_stylebox_override("panel", roster_card_box())
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var portrait := Portrait.new()
	portrait.custom_minimum_size = Vector2(54, 60)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var profile: Dictionary = _drafted_appearances.get(String(player.id), {})
	portrait.configure(
		player, _appearances, int(player.position), profile,
		_game.get_player_heat(player), _game.get_player_exhaustion(player),
	)
	row.add_child(portrait)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 0)
	row.add_child(details)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 5)
	details.add_child(name_row)
	var name_label := Label.new()
	name_label.text = "%s  ·  %s" % [Player.Position.keys()[player.position], player.display_name]
	name_label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	name_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_NAME)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	var condition := Label.new()
	condition.text = "Heat %d/%d · Exhaustion %d" % [
		_game.get_player_heat(player), player.heat_cap, _game.get_player_exhaustion(player),
	]
	condition.tooltip_text = "Heat and exhaustion"
	condition.add_theme_color_override(
		"font_color", PlaybookTheme.HEAT if _game.has_full_heat(player) else PlaybookTheme.ARENA_MUTED,
	)
	condition.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	name_row.add_child(condition)
	var ratings := HBoxContainer.new()
	ratings.add_theme_constant_override("separation", 6)
	details.add_child(ratings)
	for group_index in STAT_GROUPS.size():
		var group: Dictionary = STAT_GROUPS[group_index]
		var label := Label.new()
		label.text = "%s %d" % [STAT_SHORT_LABELS[group_index], category_rating(player, group_index)]
		label.tooltip_text = "%s: %d" % [group.label, category_rating(player, group_index)]
		label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_SMALL)
		label.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
		ratings.add_child(label)
	var extras_row := HBoxContainer.new()
	extras_row.name = "PlaystyleRow"
	details.add_child(extras_row)
	# The existing playstyle label carries the skill names if the texture is absent.
	if _icon_sheet != null:
		for skill: PlayerSkill in player.skills:
			if skill != null:
				extras_row.add_child(IconArt.skill_mark(_icon_sheet, skill, PlaybookTheme.TEXT_ON_DARK, true))
	var extras := _player_styles_and_traits(player)
	var extras_label := Label.new()
	extras_label.text = extras
	extras_label.tooltip_text = extras
	extras_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_SMALL)
	extras_label.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
	extras_label.clip_text = true
	extras_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extras_row.add_child(extras_label)


func _player_styles_and_traits(player: Player) -> String:
	var styles := PackedStringArray()
	for skill: PlayerSkill in player.skills:
		if skill != null:
			styles.append(skill.display_name())
	var traits := PackedStringArray()
	for player_trait: PlayerTrait in player.traits:
		if player_trait != null:
			traits.append(player_trait.display_name)
	return "PLAYSTYLE %s   TRAITS %s" % [
		", ".join(styles) if not styles.is_empty() else "—",
		", ".join(traits) if not traits.is_empty() else "—",
	]


static func roster_card_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.CARD_DARK
	box.border_color = PlaybookTheme.ARENA_LINE
	box.set_border_width_all(PlaybookTheme.OUTLINE_FINE)
	box.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box
