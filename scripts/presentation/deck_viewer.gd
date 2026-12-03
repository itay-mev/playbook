class_name DeckViewer
extends Control
## Read-only view of the current playbook (the match deck): every play with
## its name, Play Call cost, points, and effect. Opened from the roster modal.
## Follows the "Arena at night" style guide: cream paper, thick ink outline,
## Deep Ember accent for the primary action, no blue chrome. Click-only,
## opaque, dismiss by click-off or Esc.

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

var _deck: Array[Play] = []
var _open := false
var _previous_focus: Control
var _backdrop: ColorRect
var _modal: PanelContainer
var _title: Label
var _close_button: Button
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_backdrop()
	_make_modal()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	hide()
	set_process_input(false)


func is_open() -> bool:
	return _open


func open_deck(deck: Array[Play]) -> void:
	_deck = deck.duplicate()
	_refresh_rows()
	_previous_focus = get_viewport().gui_get_focus_owner()
	_open = true
	set_process_input(true)
	show()
	_close_button.grab_focus()


func close_deck() -> void:
	if not _open:
		return
	_open = false
	hide()
	set_process_input(false)
	if _previous_focus != null and is_instance_valid(_previous_focus) \
		and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree() \
		and _previous_focus.focus_mode != Control.FOCUS_NONE:
		_previous_focus.grab_focus()


func row_count() -> int:
	if _rows == null:
		return 0
	return _rows.get_child_count()


func _input(event: InputEvent) -> void:
	if not _open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("ui_cancel"):
		close_deck()
		get_viewport().set_input_as_handled()


func _make_backdrop() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "DeckBackdrop"
	_backdrop.color = PlaybookTheme.BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)


func _make_modal() -> void:
	_modal = PanelContainer.new()
	_modal.name = "DeckModal"
	_modal.add_theme_stylebox_override("panel", _modal_box())
	add_child(_modal)
	var frame := VBoxContainer.new()
	frame.name = "DeckFrame"
	frame.add_theme_constant_override("separation", 8)
	_modal.add_child(frame)
	var heading := HBoxContainer.new()
	heading.name = "DeckHeading"
	frame.add_child(heading)
	_title = Label.new()
	_title.name = "DeckTitle"
	_title.text = "PLAYBOOK"
	_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_HEADING)
	_title.add_theme_color_override("font_color", PlaybookTheme.INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_close_button = Button.new()
	_close_button.name = "DeckClose"
	_close_button.text = "Close"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_close_button.add_theme_color_override("font_color", Color.WHITE)
	_close_button.add_theme_stylebox_override("normal", _accent_box(PlaybookTheme.ACCENT))
	_close_button.add_theme_stylebox_override("hover", _accent_box(PlaybookTheme.ACCENT_HOVER))
	_close_button.add_theme_stylebox_override("pressed", _accent_box(PlaybookTheme.ACCENT.darkened(0.11)))
	_close_button.pressed.connect(close_deck)
	heading.add_child(_close_button)
	var rows_scroll := ScrollContainer.new()
	rows_scroll.name = "DeckRowsScroll"
	rows_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.add_child(rows_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "DeckRows"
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
	var modal_size := Vector2(minf(viewport_size.x - 32.0, 860.0), minf(viewport_size.y - 152.0, 520.0))
	modal_size.x = maxf(modal_size.x, 360.0)
	modal_size.y = maxf(modal_size.y, 300.0)
	_modal.size = modal_size
	_modal.position = (viewport_size - modal_size) * 0.5


func _refresh_rows() -> void:
	if _rows == null:
		return
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_title.text = "PLAYBOOK · %d %s" % [_deck.size(), "PLAY" if _deck.size() == 1 else "PLAYS"]
	if _deck.is_empty():
		var empty := Label.new()
		empty.name = "DeckEmpty"
		empty.text = "No plays in the playbook yet."
		empty.add_theme_color_override("font_color", PlaybookTheme.INK)
		empty.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
		_rows.add_child(empty)
		return
	for play: Play in _deck:
		_rows.add_child(_make_row(play))


func _make_row(play: Play) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "DeckRow"
	card.add_theme_stylebox_override("panel", _row_box())
	var row := VBoxContainer.new()
	row.name = "DeckRowBody"
	row.add_theme_constant_override("separation", 2)
	card.add_child(row)
	var top := HBoxContainer.new()
	top.name = "DeckRowTop"
	top.add_theme_constant_override("separation", 8)
	row.add_child(top)
	var name_label := Label.new()
	name_label.name = "DeckRowName"
	name_label.text = play.display_name if not play.display_name.is_empty() else "Unnamed play"
	name_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	name_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var meta := Label.new()
	meta.name = "DeckRowMeta"
	meta.text = "%d %s · %d %s" % [
		play.call_cost, "CALL" if play.call_cost == 1 else "CALLS",
		play.points, "PT" if play.points == 1 else "PTS",
	]
	meta.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	meta.add_theme_color_override("font_color", PlaybookTheme.INK)
	top.add_child(meta)
	if play.is_heat_check:
		var tag := Label.new()
		tag.name = "DeckRowTag"
		tag.text = "HEAT CHECK"
		tag.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
		tag.add_theme_color_override("font_color", PlaybookTheme.HEAT)
		top.add_child(tag)
	var effect := Label.new()
	effect.name = "DeckRowEffect"
	effect.text = play.description if not play.description.is_empty() else "—"
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	effect.add_theme_color_override("font_color", PlaybookTheme.INK)
	row.add_child(effect)
	return card


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			close_deck()
			get_viewport().set_input_as_handled()
