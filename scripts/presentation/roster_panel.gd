class_name RosterPanel
extends Control
## Roster popup in the one card language (issue #161): cream paper, thick
## ink outline, starters first then bench by position in clearly separate
## sections. Each player card shows exactly the locked per-player info
## (questionnaire Q9/Q10, Dec 3): name, position, overall, positional
## ability, heat and exhaustion rings — no flavor text, no raw attribute
## dump. The selected player's 19 attributes appear grouped in the six 2K
## categories. Team heat sits in the heading, next to the players' heat
## rings, displayed the same way as per-player heat (Q4).
##
## Two modes: the quarter-break/timeout flow (substitutions live, closed
## with Continue) and a view-only mode opened from the bracket or the
## in-game Roster button (no substitutions; dismiss by Close, click-off,
## or Esc). The flow mode is never dismissed by click-off or Esc — the
## substitution window it belongs to can only end with Continue.
##
## Follows the DeckViewer pattern: a full-rect Control with its own dimming
## backdrop and a centered cream modal.

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

const IconArt := preload("res://scripts/presentation/icon_art.gd")


signal substitute_requested(starter_index: int, bench_index: int)
signal continue_requested

var match_appearances: StarterAppearances
var match_profiles: Dictionary = {}
var _text := PlaybookTheme.INK
var _muted := PlaybookTheme.PAPER_MUTED
@onready var _icon_sheet := IconArt.load_texture()

## Small ring meter: a track arc, a value arc, and the value as a number.
## Heat rings use the fiery-orange heat color, exhaustion rings the
## lightish-blue exhaustion color (questionnaire Q21).
class RingMeter extends Control:
	var value := 0
	var max_value := 3
	var ring_color: Color = PlaybookTheme.HEAT
	var number_color := PlaybookTheme.INK
	var displayed_value: float = 0.0
	var icon_sheet: Texture2D

	func _ready() -> void:
		if custom_minimum_size == Vector2.ZERO:
			custom_minimum_size = Vector2(28, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_meter(new_value: int, new_max: int, color: Color) -> void:
		value = new_value
		displayed_value = float(new_value)
		max_value = new_max
		ring_color = color
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var fraction := clampf(displayed_value / maxf(max_value, 1.0), 0.0, 1.0) if max_value > 0 else 0.0
		var ring_size := 34 if custom_minimum_size.y == 34 else 28
		if not IconArt.draw_meter(self, icon_sheet, center, ring_size, fraction, ring_color == PlaybookTheme.EXHAUSTION):
			var radius := minf(size.x, size.y) * 0.5 - 2.0
			draw_arc(center, radius, 0.0, TAU, 32, PlaybookTheme.PAPER_BORDER, 2.0, true)
			if fraction > 0.0:
				draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + fraction * TAU, 32, ring_color, 3.0, true)
		var font_size := PlaybookTheme.FONT_SMALL
		draw_string(PlaybookTheme.BODY_FONT, Vector2(0.0, center.y + font_size * 0.35),
			str(roundi(displayed_value)), HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, number_color)


class PlayerBox extends Button:
	signal drop_requested(source_kind: String, source_index: int, target_kind: String, target_index: int)
	var roster_kind := ""
	var roster_index := -1
	var roster_owner_id := 0
	var drag_enabled := true
	var make_preview_card: Callable
	var _saved_hover: StyleBox
	## Plain-text summary for the tooltip. The card
	## itself renders name/meta/ability/rings as child controls.
	var summary_text := ""
	var name_label: Label
	var meta_label: Label
	var ability_label: Label
	var exhausted_label: Label
	var heat_ring: RingMeter
	var exhaustion_ring: RingMeter

	func _get_drag_data(at_position: Vector2) -> Variant:
		if not drag_enabled or disabled:
			return null
		if get_viewport().gui_is_dragging():
			var preview := Control.new()
			preview.name = "RosterDragPreview"
			preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# Build the same card so the scripted portrait and meters keep their data.
			var card: Button = make_preview_card.call()
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.focus_mode = Control.FOCUS_NONE
			card.size = size
			card.position = -at_position
			card.pivot_offset = at_position
			card.rotation_degrees = -3.0
			var style := card.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			style.shadow_size = 9
			style.shadow_offset = Vector2(2, 7)
			style.shadow_color = PlaybookTheme.DRAG_SHADOW
			card.add_theme_stylebox_override("normal", style)
			preview.add_child(card)
			set_drag_preview(preview)
			modulate.a = 0.24
		return {
			"playbook_roster_drag": true,
			"roster_kind": roster_kind,
			"roster_index": roster_index,
			"owner_id": roster_owner_id,
		}

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN and _can_drop_data(Vector2.ZERO, get_viewport().gui_get_drag_data()):
			_saved_hover = get_theme_stylebox("hover")
			add_theme_stylebox_override("hover", get_theme_stylebox("focus"))
		elif what == NOTIFICATION_DRAG_END:
			modulate.a = 1.0
			if _saved_hover != null:
				add_theme_stylebox_override("hover", _saved_hover)
				_saved_hover = null

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return drag_enabled and not disabled and data is Dictionary and data.get("playbook_roster_drag", false) \
			and int(data.get("owner_id", 0)) == roster_owner_id \
			and data.get("roster_kind", "") != roster_kind

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		drop_requested.emit(str(data.roster_kind), int(data.roster_index), roster_kind, roster_index)


# Three uses cost 15 percentage points at the default shot penalty.
const EXHAUSTED_AT := 3
# Positional ability names, in Player.Position order. Mirrors the draft
# screen's ABILITIES list: an ability is positional by design, so the name
# comes from the position rather than the Ability resource (which carries
# no display name).
const ABILITY_NAMES: Array[String] = [
	"Floor General", "Sharpshooter", "Lockdown", "Glass Cleaner", "Rim Protector",
]
const MODAL_MAX_SIZE := Vector2(800, 600)
const MODAL_MIN_SIZE := Vector2(360, 300)
# Player-card height, shared by the card minimum size and the bench
# scroll viewport: one full row of cards must be visible without the
# scroll container clipping the rings/captions off the bottom.
const CARD_MIN_HEIGHT := 150

var is_open: bool = false
var is_view_only: bool = false
var _roster: TeamRoster
var _game: GameState
var _view_starters: Array[Player] = []
var _view_bench: Array[Player] = []
var _previous_focus: Control
var _backdrop: ColorRect
var _modal: PanelContainer
var _title_label: Label
var _team_heat_ring: RingMeter
var _recovery_summary: Label
var _recovered_exhaustion: Dictionary = {}
var _recovery_tween: Tween
var _active_rows: HFlowContainer
var _bench_rows: HFlowContainer
var _player_detail: VBoxContainer
var _player_detail_heading: Label
var _player_detail_grid: GridContainer
var _detail_stat_labels: Array[Label] = []
var _status: Label
var _substitute_button: Button
var _continue_button: Button
var _selected_starter := -1
var _selected_bench := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_backdrop()
	_make_modal()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	hide()
	set_process_input(false)


func open_roster(
	roster: TeamRoster, state: GameState, title: String = "Quarter break · Roster",
	show_timeout_recovery: bool = false, view_only: bool = false,
	recovered_exhaustion: Dictionary = {},
) -> void:
	var newly_opened := not is_open
	_roster = roster
	_game = state
	_view_starters.clear()
	_view_bench.clear()
	is_view_only = view_only
	if _title_label != null:
		_title_label.text = title
	_recovered_exhaustion = recovered_exhaustion if newly_opened else {}
	_recovery_summary.visible = show_timeout_recovery
	if show_timeout_recovery and state != null:
		var recovered := state.get_last_timeout_recovery()
		if newly_opened:
			_recovered_exhaustion = recovered
		var entries := PackedStringArray()
		for player: Player in recovered:
			entries.append("%s (−%d EXH)" % [player.display_name, recovered[player]])
		_recovery_summary.text = "No players recovered exhaustion." if entries.is_empty() \
			else "Recovered exhaustion · " + ", ".join(entries)
	_open_common(newly_opened)


## View-only roster for places with no live match (the bracket): plain
## starter/bench arrays, heat and exhaustion read as 0, no substitutions.
func open_roster_view(
	starters: Array[Player], bench: Array[Player], title: String = "Roster",
) -> void:
	var newly_opened := not is_open
	_roster = null
	_game = null
	_view_starters = starters.duplicate()
	_view_bench = bench.duplicate()
	is_view_only = true
	if _title_label != null:
		_title_label.text = title
	_recovery_summary.visible = false
	_open_common(newly_opened)


func _open_common(newly_opened: bool) -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	is_open = true
	set_process_input(true)
	show()
	_fit_to_viewport()
	_refresh()
	if newly_opened:
		call_deferred("_focus_roster")


func close_roster() -> void:
	stop_recovery_animation()
	if not is_open:
		return
	is_open = false
	set_process_input(false)
	hide()
	if is_view_only and _previous_focus != null and is_instance_valid(_previous_focus) \
		and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree() \
		and _previous_focus.focus_mode != Control.FOCUS_NONE:
		_previous_focus.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_open or not is_view_only or not event is InputEventKey:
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
	# Top-left anchors, sized explicitly in _fit_to_viewport: the panel is
	# created mid-_ready, when the host's size can still be zero, so
	# full-rect anchors never resolve — and setting size on a full-rect
	# control trips the engine's anchor warning, which GUT counts as a
	# failure.
	_backdrop.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)


func _make_modal() -> void:
	if match_appearances != null:
		_text = PlaybookTheme.TEXT_ON_DARK
		_muted = PlaybookTheme.ARENA_MUTED
	_modal = PanelContainer.new()
	_modal.name = "RosterModal"
	_modal.add_theme_stylebox_override("panel", _modal_box())
	add_child(_modal)
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", 8)
	_modal.add_child(frame)
	var heading := HBoxContainer.new()
	heading.name = "Heading"
	heading.add_theme_constant_override("separation", 8)
	frame.add_child(heading)
	_title_label = Label.new()
	_title_label.name = "Title"
	_title_label.text = "ROSTER"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	_title_label.add_theme_color_override("font_color", _text)
	heading.add_child(_title_label)
	var team_heat_caption := Label.new()
	team_heat_caption.name = "TeamHeatCaption"
	team_heat_caption.text = "TEAM HEAT"
	team_heat_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	team_heat_caption.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
	team_heat_caption.add_theme_color_override("font_color", _muted)
	heading.add_child(team_heat_caption)
	_team_heat_ring = RingMeter.new()
	_team_heat_ring.icon_sheet = _icon_sheet
	_team_heat_ring.number_color = _text
	_team_heat_ring.name = "TeamHeatRing"
	_team_heat_ring.custom_minimum_size = Vector2(34, 34)
	heading.add_child(_team_heat_ring)
	var content_scroll := ScrollContainer.new()
	content_scroll.name = "ContentScroll"
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
	_recovery_summary.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	_recovery_summary.add_theme_color_override("font_color", _text)
	_recovery_summary.hide()
	content.add_child(_recovery_summary)
	var active_title := Label.new()
	active_title.name = "StarterHeading"
	active_title.text = "STARTERS"
	active_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	active_title.add_theme_color_override("font_color", _text)
	content.add_child(active_title)
	_active_rows = HFlowContainer.new()
	_active_rows.name = "StarterBoxes"
	_active_rows.add_theme_constant_override("h_separation", 8)
	_active_rows.add_theme_constant_override("v_separation", 8)
	content.add_child(_active_rows)
	var bench_title := Label.new()
	bench_title.name = "BenchHeading"
	bench_title.text = "BENCH"
	bench_title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	bench_title.add_theme_color_override("font_color", _text)
	content.add_child(bench_title)
	var scroll := ScrollContainer.new()
	scroll.name = "BenchScroll"
	scroll.custom_minimum_size = Vector2(0, 164 if match_appearances != null else CARD_MIN_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.add_child(scroll)
	_bench_rows = HFlowContainer.new()
	_bench_rows.name = "BenchBoxes"
	_bench_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench_rows.add_theme_constant_override("h_separation", 8)
	_bench_rows.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_bench_rows)
	_player_detail = VBoxContainer.new()
	_player_detail.name = "PlayerDetail"
	_player_detail.add_theme_constant_override("separation", 4)
	_player_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_player_detail)
	_player_detail_heading = Label.new()
	_player_detail_heading.name = "PlayerDetailHeading"
	_player_detail_heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
	_player_detail_heading.add_theme_color_override("font_color", _muted)
	_player_detail.add_child(_player_detail_heading)
	_player_detail_grid = GridContainer.new()
	_player_detail_grid.name = "PlayerDetailGrid"
	_player_detail_grid.columns = 3
	_player_detail_grid.add_theme_constant_override("h_separation", 12)
	_player_detail_grid.add_theme_constant_override("v_separation", 6)
	_player_detail_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_detail.add_child(_player_detail_grid)
	for group: Array in PlayerStats.STAT_GROUPS:
		var category := VBoxContainer.new()
		category.add_theme_constant_override("separation", 2)
		category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		category.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var category_heading := Label.new()
		category_heading.text = String(group[0]).to_upper()
		category_heading.add_theme_font_size_override("font_size", PlaybookTheme.FONT_CAPTION)
		category_heading.add_theme_color_override("font_color", _muted)
		category_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		category.add_child(category_heading)
		for stat_index: int in group[1]:
			var stat_label := Label.new()
			stat_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
			stat_label.add_theme_color_override("font_color", _text)
			stat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			category.add_child(stat_label)
			_detail_stat_labels.append(stat_label)
		_player_detail_grid.add_child(category)
	var actions := HBoxContainer.new()
	actions.name = "ActionRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	frame.add_child(actions)
	_status = Label.new()
	_status.name = "Status"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
	_status.add_theme_color_override("font_color", _muted)
	actions.add_child(_status)
	_substitute_button = Button.new()
	_substitute_button.name = "SubstituteButton"
	_substitute_button.text = "Substitute"
	_substitute_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_substitute_button.add_theme_color_override("font_color", PlaybookTheme.INK)
	_substitute_button.add_theme_color_override("font_focus_color", PlaybookTheme.INK)
	_substitute_button.add_theme_color_override("font_hover_color", PlaybookTheme.INK)
	_substitute_button.add_theme_color_override("font_pressed_color", PlaybookTheme.INK)
	_substitute_button.add_theme_color_override("font_hover_pressed_color", PlaybookTheme.INK)
	_substitute_button.add_theme_color_override("font_disabled_color", PlaybookTheme.INK)
	_substitute_button.add_theme_stylebox_override("normal", _paper_button_box(PlaybookTheme.PAPER_TILE))
	_substitute_button.add_theme_stylebox_override("hover", _paper_button_box(PlaybookTheme.PAPER_POPUP_HOVER))
	_substitute_button.add_theme_stylebox_override("pressed", _paper_button_box(PlaybookTheme.PAPER_TILE_DEEP))
	_substitute_button.add_theme_stylebox_override("disabled", _paper_button_box(PlaybookTheme.PAPER_DISABLED))
	_substitute_button.pressed.connect(_on_substitute_pressed)
	actions.add_child(_substitute_button)
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "Continue"
	_continue_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_continue_button.add_theme_color_override("font_color", Color.WHITE)
	_continue_button.add_theme_stylebox_override("normal", _accent_button_box(PlaybookTheme.ACCENT))
	_continue_button.add_theme_stylebox_override("hover", _accent_button_box(PlaybookTheme.ACCENT_HOVER))
	_continue_button.add_theme_stylebox_override("pressed", _accent_button_box(PlaybookTheme.ACCENT.darkened(0.11)))
	_continue_button.pressed.connect(_on_continue_pressed)
	actions.add_child(_continue_button)
	_substitute_button.focus_next = _substitute_button.get_path_to(_continue_button)
	_update_action_focus_path()


func _modal_box() -> StyleBoxFlat:
	if match_appearances != null:
		return RosterRecoveryOverlay.roster_modal_box()
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.PAPER
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_MODAL)
	box.shadow_color = PlaybookTheme.SHADOW
	box.shadow_size = 4
	box.shadow_offset = Vector2(2, 2)
	box.content_margin_left = 14
	box.content_margin_top = 12
	box.content_margin_right = 14
	box.content_margin_bottom = 12
	return box


func _card_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	box.content_margin_left = 6
	box.content_margin_top = 4
	box.content_margin_right = 6
	box.content_margin_bottom = 4
	return box


func _paper_button_box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	box.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _accent_button_box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _fit_to_viewport() -> void:
	if not is_inside_tree() or _modal == null:
		return
	var viewport_size := get_viewport_rect().size
	# Sized explicitly (see _make_backdrop): anchor layout never resolves
	# for a panel created mid-_ready.
	_backdrop.position = Vector2.ZERO
	_backdrop.size = viewport_size
	var max_width := 960.0 if match_appearances != null else MODAL_MAX_SIZE.x
	var modal_size := Vector2(minf(viewport_size.x - 32.0, max_width),
		minf(viewport_size.y - 24.0, MODAL_MAX_SIZE.y))
	modal_size.x = maxf(modal_size.x, MODAL_MIN_SIZE.x)
	modal_size.y = maxf(modal_size.y, MODAL_MIN_SIZE.y)
	_modal.size = modal_size
	_modal.position = (viewport_size - modal_size) * 0.5


func _refresh() -> void:
	stop_recovery_animation()
	if _game == null and _view_starters.is_empty() and _roster == null:
		return
	_clear_rows(_active_rows)
	_clear_rows(_bench_rows)
	_selected_starter = -1
	_selected_bench = -1
	_update_team_heat()
	for entry: Array in _display_starters():
		_active_rows.add_child(_make_player_box("starter", int(entry[1]), entry[0]))
	var bench := _display_bench()
	for entry: Array in bench:
		_bench_rows.add_child(_make_player_box("bench", int(entry[1]), entry[0]))
	if bench.is_empty():
		var empty_row := Label.new()
		empty_row.text = "No bench players"
		empty_row.add_theme_font_size_override("font_size", PlaybookTheme.FONT_META)
		empty_row.add_theme_color_override("font_color", _muted)
		_bench_rows.add_child(empty_row)
	_recovered_exhaustion = {}
	_status.text = "Drag a bench player onto a starter to swap, or select both and Substitute." \
		if not is_view_only else ""
	_substitute_button.visible = not is_view_only
	_substitute_button.disabled = true
	_continue_button.text = "Close" if is_view_only else "Continue"
	_reset_player_detail()
	_update_action_focus_path()


## Starters sorted by lineup slot (Q9: starters first, then bench by
## position). Each entry is [player, true roster index] so selection and
## substitution keep using real roster indices, not display positions.
func _display_starters() -> Array:
	var entries: Array = []
	if _game != null:
		for index in _game.roster.size():
			entries.append([_game.roster[index], index])
		entries.sort_custom(_sort_by_lineup_slot)
	else:
		for index in _view_starters.size():
			entries.append([_view_starters[index], index])
		entries.sort_custom(_sort_by_position)
	return entries


func _display_bench() -> Array:
	var entries: Array = []
	var reserves: Array[Player] = _roster.bench_players() if _roster != null else _view_bench
	for index in reserves.size():
		entries.append([reserves[index], index])
	entries.sort_custom(_sort_by_position)
	return entries


func _sort_by_lineup_slot(a: Array, b: Array) -> bool:
	var slot_a := int(_game.get_player_lineup_slot(a[0]))
	var slot_b := int(_game.get_player_lineup_slot(b[0]))
	if slot_a != slot_b:
		return slot_a < slot_b
	return int(a[1]) < int(b[1])


func _sort_by_position(a: Array, b: Array) -> bool:
	var position_a := int(a[0].position)
	var position_b := int(b[0].position)
	if position_a != position_b:
		return position_a < position_b
	return int(a[1]) < int(b[1])


func _heat_for(player: Player) -> int:
	return _game.get_player_heat(player) if _game != null else 0


func _exhaustion_for(player: Player) -> int:
	return _game.get_player_exhaustion(player) if _game != null else 0


func _update_team_heat() -> void:
	var heat := _game.get_team_heat() if _game != null else 0
	_team_heat_ring.set_meter(heat, TeamHeat.MAX_STAGE, PlaybookTheme.HEAT)


func _make_player_box(kind: String, index: int, player: Player) -> PlayerBox:
	var box := PlayerBox.new()
	# Tall enough for the whole card: name + meta + ability + the
	# (sometimes empty) exhausted line + the rings row with its captions.
	# VT323 line heights run past the raw font sizes, so the old 112px
	# card let the HEAT/EXH captions spill past the bottom edge and clip.
	box.custom_minimum_size = Vector2(166, 164) if match_appearances != null else Vector2(140, CARD_MIN_HEIGHT)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.roster_kind = kind
	box.roster_index = index
	box.roster_owner_id = get_instance_id()
	box.drag_enabled = not is_view_only
	box.make_preview_card = _make_player_box.bind(kind, index, player)
	box.focus_mode = Control.FOCUS_ALL
	var heat := _heat_for(player)
	var exhaustion := _exhaustion_for(player)
	var overall := PlayerStats.overall_for(player)
	var position_name: String = Player.Position.keys()[player.position]
	var ability_name: String = ABILITY_NAMES[player.position]
	var exhausted := exhaustion >= EXHAUSTED_AT
	box.summary_text = "%s · %s · OVR %d · %s · HEAT %d/%d · EXH %d" % [
		player.display_name, position_name, overall, ability_name,
		heat, player.heat_cap, exhaustion,
	]
	box.tooltip_text = box.summary_text
	if exhausted:
		var bench := _display_bench()
		if kind == "starter" and not is_view_only and not bench.is_empty():
			box.tooltip_text += "\nExhausted, consider a swap"
		else:
			box.tooltip_text += "\nExhausted"
	var body := VBoxContainer.new()
	body.name = "PlayerBody"
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 6
	body.offset_top = 4
	body.offset_right = -6
	body.offset_bottom = -4
	body.add_theme_constant_override("separation", 1)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(body)
	box.name_label = _card_label(body, player.display_name, PlaybookTheme.FONT_LABEL, _text)
	box.name_label.name = "PlayerName"
	box.name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.meta_label = _card_label(body, "%s · OVR %d" % [position_name, overall],
		PlaybookTheme.FONT_META, _text)
	box.meta_label.name = "PlayerMeta"
	box.ability_label = _card_label(body, ability_name, PlaybookTheme.FONT_META, _muted)
	box.ability_label.name = "PlayerAbility"
	_add_skill_marks(body, box, player.skills)
	var conditions := HBoxContainer.new()
	conditions.alignment = BoxContainer.ALIGNMENT_CENTER
	conditions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(conditions)
	box.exhausted_label = _card_label(conditions, "", PlaybookTheme.FONT_META, PlaybookTheme.WARNING)
	box.exhausted_label.name = "PlayerExhausted"
	if exhausted:
		box.exhausted_label.text = "EXHAUSTED"
	var rings := HBoxContainer.new()
	rings.name = "PlayerRings"
	rings.alignment = BoxContainer.ALIGNMENT_CENTER
	rings.add_theme_constant_override("separation", 16)
	rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(rings)
	if match_appearances != null:
		rings.add_theme_constant_override("separation", 8)
		var portrait := RosterRecoveryOverlay.Portrait.new()
		portrait.name = "PlayerPortrait"
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var profile: Dictionary = match_profiles.get(String(player.id), {})
		portrait.configure(player, match_appearances, int(player.position), profile, heat, exhaustion)
		rings.add_child(portrait)
	box.heat_ring = _ring_with_caption(rings, "HEAT", heat, player.heat_cap, PlaybookTheme.HEAT)
	box.heat_ring.name = "HeatRing"
	box.exhaustion_ring = _ring_with_caption(rings, "EXH", exhaustion, EXHAUSTED_AT, PlaybookTheme.EXHAUSTION)
	box.exhaustion_ring.name = "ExhaustionRing"
	var recovered := int(_recovered_exhaustion.get(player, 0))
	if recovered > 0:
		var recovery_label := _card_label(conditions, "−%d EXH" % recovered,
			PlaybookTheme.FONT_SMALL, _muted)
		recovery_label.name = "RecoveredExhaustion"
		if _recovery_tween == null:
			_recovery_tween = create_tween().set_parallel(true)
		_animate_exhaustion_ring(float(exhaustion + recovered), box.exhaustion_ring)
		_recovery_tween.tween_method(_animate_exhaustion_ring.bind(box.exhaustion_ring),
			float(exhaustion + recovered), float(exhaustion), 0.6)
	box.drop_requested.connect(_on_player_box_drop)
	box.pressed.connect(_on_player_box_selected.bind(kind, index))
	_apply_box_style(box, false)
	if kind == "bench" and _game != null and not _game.can_player_enter(player):
		box.disabled = true
		box.focus_mode = Control.FOCUS_NONE
		box.tooltip_text += "\nDisqualified" if _game.is_player_disqualified(player) else "\nUnavailable this quarter"
		for label: Label in [box.name_label, box.meta_label, box.ability_label]:
			label.add_theme_color_override("font_color", PlaybookTheme.PAPER_FONT_DISABLED)
	return box


func _add_skill_marks(body: VBoxContainer, box: PlayerBox, skills: Array[PlayerSkill]) -> void:
	var names := PackedStringArray()
	var row := HFlowContainer.new()
	row.name = "PlayerSkills"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for skill: PlayerSkill in skills:
		if skill == null:
			continue
		names.append(skill.display_name())
		row.add_child(IconArt.skill_mark(_icon_sheet, skill, _text, _text == PlaybookTheme.TEXT_ON_DARK))
	if names.is_empty():
		row.free()
		return
	body.add_child(row)
	# Fit the added flow rows even for saves carrying more than the draft seed's skills.
	var minimum_rows := ceili(float(names.size()) / 5.0)
	box.custom_minimum_size.y += minimum_rows * 17
	box.tooltip_text += "\nSkills: " + ", ".join(names)


func _animate_exhaustion_ring(value: float, ring: RingMeter) -> void:
	ring.displayed_value = value
	ring.queue_redraw()


func stop_recovery_animation() -> void:
	if _recovery_tween != null and _recovery_tween.is_valid():
		_recovery_tween.kill()
	_recovery_tween = null


func _card_label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _ring_with_caption(parent: Control, caption: String, value: int, max_value: int, color: Color) -> RingMeter:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	var ring := RingMeter.new()
	ring.icon_sheet = _icon_sheet
	ring.number_color = _text
	ring.set_meter(value, max_value, color)
	column.add_child(ring)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_SMALL)
	caption_label.add_theme_color_override("font_color", _muted)
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(caption_label)
	return ring


func _apply_box_style(box: PlayerBox, selected: bool) -> void:
	if match_appearances != null:
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := RosterRecoveryOverlay.roster_card_box()
			if selected or state == "focus":
				style.border_color = PlaybookTheme.ACCENT
				style.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
			if state == "hover" or state == "pressed":
				style.bg_color = style.bg_color.lightened(0.12)
			box.add_theme_stylebox_override(state, style)
		return
	var fill := PlaybookTheme.ROSTER_STARTER if box.roster_kind == "starter" else PlaybookTheme.ROSTER_BENCH
	var border := PlaybookTheme.ACCENT if selected else PlaybookTheme.ROSTER_BORDER
	var width := PlaybookTheme.OUTLINE_THICK if selected else PlaybookTheme.OUTLINE_MEDIUM
	box.add_theme_stylebox_override("normal", _card_box(fill, border, width))
	box.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.PAPER_POPUP_HOVER, border, width))
	box.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.PAPER_TILE_DEEP, border, width))
	box.add_theme_stylebox_override("focus", _card_box(fill, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_THICK))
	box.add_theme_stylebox_override("disabled", _card_box(PlaybookTheme.PAPER_DISABLED, PlaybookTheme.PAPER_DISABLED_BORDER, PlaybookTheme.OUTLINE_MEDIUM))


func _on_player_box_selected(kind: String, index: int) -> void:
	if kind == "starter":
		_selected_starter = index
	else:
		_selected_bench = index
	_update_player_detail(kind, index)
	var reserve_available := false
	if not is_view_only and _game != null and _roster != null:
		var reserves := _roster.bench_players()
		reserve_available = _selected_bench >= 0 and _selected_bench < reserves.size() \
			and _game.can_player_enter(reserves[_selected_bench])
	_substitute_button.disabled = is_view_only or _selected_starter < 0 or not reserve_available
	_refresh_box_selection()
	_update_action_focus_path()


func _refresh_box_selection() -> void:
	for row: Node in _active_rows.get_children() + _bench_rows.get_children():
		if row is PlayerBox:
			var box := row as PlayerBox
			var selected := (box.roster_kind == "starter" and box.roster_index == _selected_starter) \
				or (box.roster_kind == "bench" and box.roster_index == _selected_bench)
			_apply_box_style(box, selected)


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
	if not is_open:
		return
	if is_view_only:
		_continue_button.grab_focus()
		return
	if _active_rows != null and _active_rows.get_child_count() > 0:
		(_active_rows.get_child(0) as Control).grab_focus()


func _player_for(kind: String, index: int) -> Player:
	if kind == "starter":
		if _game != null:
			return _game.roster[index] if index >= 0 and index < _game.roster.size() else null
		return _view_starters[index] if index >= 0 and index < _view_starters.size() else null
	if _roster != null:
		var reserves := _roster.bench_players()
		return reserves[index] if index >= 0 and index < reserves.size() else null
	return _view_bench[index] if index >= 0 and index < _view_bench.size() else null


## Selected player's attributes, grouped in the six 2K categories with
## small-caps headings — never the raw dump the old detail showed.
func _update_player_detail(kind: String, index: int) -> void:
	var player := _player_for(kind, index)
	if player == null:
		_reset_player_detail()
		return
	_player_detail_heading.text = "%s · ATTRIBUTES" % player.display_name.to_upper()
	_player_detail_grid.visible = true
	var label_index := 0
	for group: Array in PlayerStats.STAT_GROUPS:
		for stat_index: int in group[1]:
			var label := _detail_stat_labels[label_index]
			label.text = "%s %d" % [
				PlayerStats.STAT_SHORT_LABELS[stat_index], player.stat_value(stat_index),
			]
			label_index += 1


func _reset_player_detail() -> void:
	_player_detail_heading.text = "Select a player to view attributes."
	_player_detail_grid.visible = false


func _clear_rows(container: Container) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_substitute_pressed() -> void:
	if is_view_only:
		return
	if _selected_starter >= 0 and _selected_bench >= 0:
		substitute_requested.emit(_selected_starter, _selected_bench)


func _on_player_box_drop(source_kind: String, source_index: int, target_kind: String, target_index: int) -> void:
	if is_view_only or _game == null or _roster == null:
		return
	if source_kind == "bench" and target_kind == "starter":
		if source_index >= 0 and source_index < _roster.bench_players().size() \
			and _game.can_player_enter(_roster.bench_players()[source_index]):
			substitute_requested.emit(target_index, source_index)
	elif source_kind == "starter" and target_kind == "bench":
		if target_index >= 0 and target_index < _roster.bench_players().size() \
			and _game.can_player_enter(_roster.bench_players()[target_index]):
			substitute_requested.emit(source_index, target_index)


func _on_continue_pressed() -> void:
	if is_view_only:
		close_roster()
		return
	continue_requested.emit()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			get_viewport().set_input_as_handled()
			_on_continue_pressed()
