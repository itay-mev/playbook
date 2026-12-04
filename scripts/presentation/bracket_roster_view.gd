class_name BracketRosterView
extends Control
## Read-only roster view for the bracket (issue #164): starters then bench,
## each player with name, position, overall, and positional ability. The
## bracket has no GameState — heat and exhaustion live in match conditions —
## so those rings are not shown here; the full roster popup (#161) owns them.
## Follows the "Arena at night" style guide: cream paper, thick ink outline,
## Deep Ember accent for the primary action, no blue chrome. Click-only,
## opaque, dismiss by click-off or Esc.

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).
const DraftScript := preload("res://scenes/campaign_draft.gd")

var _open := false
var _previous_focus: Control
var _backdrop: ColorRect
var _modal: PanelContainer
var _title: Label
var _close_button: Button
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_backdrop()
	_make_modal()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	hide()
	set_process_input(false)


func is_open() -> bool:
	return _open


func row_count() -> int:
	if _rows == null:
		return 0
	var count := 0
	for child: Node in _rows.get_children():
		if child is PanelContainer:
			count += 1
	return count


func open_roster(starters: Array[Player], bench: Array[Player]) -> void:
	_refresh_rows(starters, bench)
	_previous_focus = get_viewport().gui_get_focus_owner()
	_open = true
	set_process_input(true)
	show()
	_close_button.grab_focus()


func close_roster() -> void:
	if not _open:
		return
	_open = false
	hide()
	set_process_input(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) \
			and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree() \
			and _previous_focus.focus_mode != Control.FOCUS_NONE:
		_previous_focus.grab_focus()


## Overall is the rounded arithmetic mean of all 19 attributes, same formula
## as the draft card.
static func overall_of(player: Player) -> int:
	var total := 0
	for stat: int in PlayerStats.Stat.values():
		total += player.stat_value(stat)
	return roundi(float(total) / PlayerStats.Stat.values().size())


func _input(event: InputEvent) -> void:
	if not _open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("ui_cancel"):
		close_roster()
		get_viewport().set_input_as_handled()


func _make_backdrop() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "RosterBackdrop"
	_backdrop.color = PlaybookTheme.BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)


func _make_modal() -> void:
	_modal = PanelContainer.new()
	_modal.name = "RosterModal"
	_modal.add_theme_stylebox_override("panel", _modal_box())
	add_child(_modal)
	var frame := VBoxContainer.new()
	frame.name = "RosterFrame"
	frame.add_theme_constant_override("separation", 8)
	_modal.add_child(frame)
	var heading := HBoxContainer.new()
	heading.name = "RosterHeading"
	frame.add_child(heading)
	_title = Label.new()
	_title.name = "RosterTitle"
	_title.text = "ROSTER"
	_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_HEADING)
	_title.add_theme_color_override("font_color", PlaybookTheme.INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_close_button = Button.new()
	_close_button.name = "RosterClose"
	_close_button.text = "Close"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_close_button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_close_button.add_theme_color_override("font_hover_color", PlaybookTheme.TEXT_ON_DARK)
	_close_button.add_theme_color_override("font_pressed_color", PlaybookTheme.TEXT_ON_DARK)
	_close_button.add_theme_stylebox_override("normal", _accent_box(PlaybookTheme.ACCENT))
	_close_button.add_theme_stylebox_override("hover", _accent_box(PlaybookTheme.ACCENT_HOVER))
	_close_button.add_theme_stylebox_override("pressed", _accent_box(PlaybookTheme.ACCENT.darkened(0.11)))
	_close_button.pressed.connect(close_roster)
	heading.add_child(_close_button)
	var rows_scroll := ScrollContainer.new()
	rows_scroll.name = "RosterRowsScroll"
	rows_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.add_child(rows_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "RosterRows"
	_rows.add_theme_constant_override("separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_scroll.add_child(_rows)


func _modal_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.PAPER
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_MODAL)
	box.content_margin_left = 14
	box.content_margin_top = 12
	box.content_margin_right = 14
	box.content_margin_bottom = 12
	return box


func _row_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.PAPER_DEEP
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	box.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	box.content_margin_left = 10
	box.content_margin_top = 6
	box.content_margin_right = 10
	box.content_margin_bottom = 6
	return box


func _accent_box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _fit_to_viewport() -> void:
	if not is_inside_tree() or _modal == null:
		return
	var viewport_size := get_viewport_rect().size
	var modal_size := Vector2(minf(viewport_size.x - 32.0, 620.0), minf(viewport_size.y - 152.0, 480.0))
	modal_size.x = maxf(modal_size.x, 360.0)
	modal_size.y = maxf(modal_size.y, 300.0)
	_modal.size = modal_size
	_modal.position = (viewport_size - modal_size) * 0.5


func _refresh_rows(starters: Array[Player], bench: Array[Player]) -> void:
	if _rows == null:
		return
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_title.text = "ROSTER · %d PLAYERS" % (starters.size() + bench.size())
	_add_section("STARTERS")
	for player: Player in starters:
		_rows.add_child(_make_row(player))
	_add_section("BENCH")
	if bench.is_empty():
		var empty := Label.new()
		empty.name = "RosterEmpty"
		empty.text = "No bench players yet."
		empty.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
		empty.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
		_rows.add_child(empty)
	else:
		for player: Player in bench:
			_rows.add_child(_make_row(player))


func _add_section(heading_text: String) -> void:
	var heading := Label.new()
	heading.name = "RosterSection"
	heading.text = heading_text
	heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	heading.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	_rows.add_child(heading)


func _make_row(player: Player) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "RosterRow"
	card.add_theme_stylebox_override("panel", _row_box())
	var row := HBoxContainer.new()
	row.name = "RosterRowBody"
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var player_name := Label.new()
	player_name.name = "RosterName"
	player_name.text = player.display_name
	player_name.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	player_name.add_theme_color_override("font_color", PlaybookTheme.INK)
	player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(player_name)
	var position := Label.new()
	position.name = "RosterPosition"
	position.text = DraftScript.POSITIONS[int(player.position)]
	position.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	position.add_theme_color_override("font_color", PlaybookTheme.INK)
	row.add_child(position)
	var overall := Label.new()
	overall.name = "RosterOverall"
	overall.text = "OVR %d" % overall_of(player)
	overall.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	overall.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	row.add_child(overall)
	var ability := Label.new()
	ability.name = "RosterAbility"
	ability.text = DraftScript.ABILITIES[int(player.position)]
	ability.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	ability.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
	row.add_child(ability)
	return card


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			close_roster()
