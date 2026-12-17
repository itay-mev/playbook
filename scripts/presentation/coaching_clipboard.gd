extends Control
## Owns the drawer and the coach's selection from GameState's legal assignments.

signal play_committed(offer: GameState.CallOffer)
signal audible_requested(audible_hand_index: int, discard_hand_index: int)
signal hard_foul_toggle_requested

const Diagram := preload("res://scripts/presentation/play_diagram.gd")
const CallIndicator := preload("res://scripts/presentation/play_call_indicator.gd")
const ART_DIR := "res://assets/sprites/clipboard/"
enum Face { NORMAL, HOVER, SELECTED, HEAT, CHAIN }
const CARD_CELL := Vector2(174, 142)
const PIP_REGION := Rect2(870, 0, 10, 10)
const BOARD_WIDTH := 720.0
const BOARD_HEIGHT := 415.0
const CLOSED_PEEK := 56.0
const OPEN_BOTTOM_GAP := 14.0
# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

@onready var _tab: Button = %ClipboardTab
@onready var _sheet: Control = %Sheet
@onready var _scroll: ScrollContainer = %PlayScroll
@onready var _tiles: HBoxContainer = %PlayTiles
@onready var _detail: Label = %PlayDetail
@onready var _role_rows: VBoxContainer = %RoleRows
@onready var _variant: OptionButton = %VariantPicker
@onready var _submit: Button = %CallPlay
@onready var _audible_discard: OptionButton = %AudibleDiscard
@onready var _hard_foul: Button = %HardFoulToggle

var _groups: Array[Array] = []
var _buttons: Array[Button] = []
var _selected_group := -1
var _offer: GameState.CallOffer
var _player_label: Callable
var _open := false
var _active := false
var _slide: Tween
var _role_row_controls: Array[OptionButton] = []
var _role_row_names: Array[String] = []
var _present_signature := ""
## The hover hint bubble lives on the clipboard root (not on the tile: the
## scroll container would clip anything above the tile). One bubble, reused:
## cream, ink outline, squarer corners, anchored above the hovered card.
const HINT_WIDTH := 296.0
const HINT_GAP := 6.0
const HINT_SCREEN_MARGIN := 8.0
const HINT_PAD_X := 12.0
const HINT_PAD_Y := 10.0
var _hint_bubble: PanelContainer
var _hint_label: Label
var _hint_button: Button
var _tile_offers := {}


var _board := _load_art("board", Vector2(720, 469))
var _cards := _load_art("cards", Vector2(880, 284))

# Downsample the shared artwork once at card size. Nearest sampling directly
# from 102 px skips thin seams, and a solid cost label would hide the center.
var _cost_texture := _make_cost_texture()


static func _make_cost_texture() -> Texture2D:
	var ball := CallIndicator._load_ball_texture(CallIndicator.BALL_TEXTURE_PATH)
	if ball == null:
		return null
	var image := ball.get_image()
	if image == null or image.is_empty():
		return null
	image.resize(28, 28, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


static func _load_art(asset: String, expected: Vector2) -> Texture2D:
	var path := ART_DIR + asset + ".png"
	if OS.has_feature("editor") and not FileAccess.file_exists(path):
		return null
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
	return texture if texture != null and texture.get_size() == expected else null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = _make_theme()
	_hint_bubble = PanelContainer.new()
	_hint_bubble.name = "HintBubble"
	_hint_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_bubble.visible = false
	var hint_style := _box(PlaybookTheme.PAPER, PlaybookTheme.INK,
		PlaybookTheme.OUTLINE_THICK, PlaybookTheme.CORNER_TILE)
	hint_style.shadow_color = PlaybookTheme.SHADOW
	hint_style.shadow_size = 4
	hint_style.shadow_offset = Vector2(2, 2)
	hint_style.content_margin_left = HINT_PAD_X
	hint_style.content_margin_right = HINT_PAD_X
	hint_style.content_margin_top = HINT_PAD_Y
	hint_style.content_margin_bottom = HINT_PAD_Y
	_hint_bubble.add_theme_stylebox_override("panel", hint_style)
	_hint_label = Label.new()
	_hint_label.name = "HintText"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	_hint_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_LABEL)
	_hint_bubble.add_child(_hint_label)
	add_child(_hint_bubble)
	set_process(false)
	_style_scrollbar(_scroll.get_h_scroll_bar(), true)
	_style_scrollbar((get_node("%ContentScroll") as ScrollContainer).get_v_scroll_bar(), false)
	# The drawn clamp is the tab's resting art. Keep hover and focus styling
	# empty so the button adds no perimeter around its hit target.
	var tab_resting_style := _tab.get_theme_stylebox("normal", "Button").duplicate() as StyleBox
	for state: String in ["hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_tab.add_theme_stylebox_override(state, tab_resting_style)
	_tab.pressed.connect(_toggle_open)
	_variant.item_selected.connect(_select_variant)
	_submit.pressed.connect(_commit)
	_audible_discard.hide()
	_hard_foul.pressed.connect(func() -> void: hard_foul_toggle_requested.emit())
	_hard_foul.hide()
	(get_parent() as Control).resized.connect(_fit)
	_sheet.hide()
	hide()
	_fit()


## Click-only drawer: a click anywhere outside the clipboard closes it.
## Clicks on the clipboard itself (including its tab) never reach here, and
## clicks that land on an open picker popup are left alone so the popup
## dismisses without also dismissing the drawer.
func _input(event: InputEvent) -> void:
	if not _open or not _active:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		if _audible_discard.get_popup().visible or _variant.get_popup().visible:
			return
		for row in _role_row_controls:
			if row.get_popup().visible:
				return
		if not get_global_rect().has_point(click.position):
			_set_open(false)


func set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	visible = active
	_tab.disabled = not active
	_submit.disabled = not active or _offer == null
	_set_open(false, false)


## Close the drawer, e.g. when the roster modal takes over the screen.
func close_drawer() -> void:
	_set_open(false)


func focus_entry() -> void:
	if _active and not _open:
		_tab.grab_focus()


func present(
	offers: Array[GameState.CallOffer], selection: int, player_label: Callable,
	hand: Array[Play] = [],
) -> void:
	var signature := _offers_signature(offers, selection, hand)
	if signature == _present_signature:
		return
	_present_signature = signature
	_player_label = player_label
	var old_tiles: Array[Button] = []
	for child in _tiles.get_children():
		if child is Button:
			old_tiles.append(child as Button)
	if not old_tiles.is_empty():
		_animate_discard(old_tiles)
	_audible_discard.clear()
	for hand_index: int in hand.size():
		if hand[hand_index] == null or hand[hand_index].special_effect == &"audible":
			continue
		_audible_discard.add_item("Discard %s" % hand[hand_index].display_name)
		_audible_discard.set_item_metadata(_audible_discard.item_count - 1, hand_index)
	for child in _tiles.get_children():
		_tiles.remove_child(child)
		child.queue_free()
	_groups.clear()
	_buttons.clear()
	_tile_offers.clear()
	_hide_hint()
	_offer = null
	_selected_group = -1
	var group_indices: Dictionary[String, int] = {}
	for offer in offers:
		var key := str(offer.hand_index) if offer.hand_index >= 0 else String(offer.play.id)
		if not group_indices.has(key):
			group_indices[key] = _groups.size()
			_groups.append([])
		_groups[group_indices[key]].append(offer)

	var button_group := ButtonGroup.new()
	for index in _groups.size():
		var first: GameState.CallOffer = _groups[index][0]
		var tile := _make_tile(first, button_group)
		tile.pressed.connect(_select_group.bind(index))
		_tiles.add_child(tile)
		_buttons.append(tile)
		if index > 0 or not offers.is_empty():
			tile.modulate.a = 0.0
			var enter := create_tween()
			enter.tween_property(tile, "modulate:a", 1.0, PlaybookTheme.SLIDE_DURATION)

	_scroll.visible = not _groups.is_empty()
	if _groups.is_empty():
		_detail.text = "No legal calls"
		_detail.tooltip_text = ""
		_offer = null
		_rebuild_role_rows()
		_variant.hide()
		_submit.disabled = true
		return

	var group_index := 0
	for index in _groups.size():
		var first: GameState.CallOffer = _groups[index][0]
		if first.hand_index == selection:
			group_index = index
			break
	_buttons[group_index].set_pressed_no_signal(true)
	_select_group(group_index)


func set_hard_foul_option(available: bool, armed: bool) -> void:
	_hard_foul.visible = available
	_hard_foul.disabled = not _active or not available
	_hard_foul.text = "Disarm Hard Foul" if armed else "Arm Hard Foul"


func _make_tile(offer: GameState.CallOffer, group: ButtonGroup) -> Button:
	var button := Button.new()
	for color_state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(color_state, Color.TRANSPARENT)
	button.custom_minimum_size = Vector2(154, 122)
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.toggle_mode = true
	button.button_group = group
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.focus_entered.connect(_set_card_styles.bind(button, true))
	button.focus_exited.connect(_set_card_styles.bind(button, false))
	# The description lives in the hint bubble above the card, not in a
	# Godot default tooltip: the bubble is square-ish, cream, and anchored
	# on the card itself instead of following the mouse.
	_tile_offers[button] = offer
	button.mouse_entered.connect(_show_hint.bind(button))
	button.mouse_exited.connect(_hide_hint)
	# Diagram, title, cost and chain edge overlay the editable face.
	var diagram := Diagram.new()
	diagram.name = "Diagram"
	diagram.play_id = offer.play.id
	diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagram.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(diagram)
	var title := Label.new()
	title.text = offer.play.display_name
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_left = 6
	title.offset_right = -6
	title.offset_top = 4
	title.offset_bottom = 40
	title.add_theme_color_override("font_color", PlaybookTheme.INK)
	title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_LABEL)
	button.add_child(title)
	var cost_ball: Control
	if _cost_texture != null:
		var icon := TextureRect.new()
		icon.texture = _cost_texture
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_ball = icon
	else:
		var indicator := CallIndicator.new()
		indicator.set_calls(1, 1)
		indicator.get_node("Count").hide()
		cost_ball = indicator
	cost_ball.name = "CostBall"
	cost_ball.custom_minimum_size = Vector2(26, 26)
	cost_ball.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cost_ball.offset_left = -36
	cost_ball.offset_right = -6
	cost_ball.offset_top = -34
	cost_ball.offset_bottom = -4
	button.add_child(cost_ball)
	var cost := Label.new()
	cost.text = str(offer.cost)
	cost.name = "Cost"
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cost.offset_left = -28
	cost.offset_right = -14
	cost.offset_top = -28
	cost.offset_bottom = -10
	cost.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	cost.add_theme_color_override("font_outline_color", PlaybookTheme.PAPER)
	cost.add_theme_constant_override("outline_size", 2)
	cost.add_theme_color_override("font_color", PlaybookTheme.INK)
	cost.add_theme_font_size_override("font_size", PlaybookTheme.FONT_LABEL)
	button.add_child(cost)
	var pips := MakeChancePips.new(_cards)
	pips.name = "MakePips"
	pips.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pips.offset_left = 7
	pips.offset_right = 57
	pips.offset_top = -19
	pips.offset_bottom = -7
	button.add_child(pips)
	_refresh_tile_offer(button, offer)
	return button


func _animate_discard(old_tiles: Array[Button]) -> void:
	for old_tile: Button in old_tiles:
		var ghost := old_tile.duplicate() as Button
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.button_group = null
		ghost.toggle_mode = false
		ghost.disabled = true
		ghost.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		ghost.position = old_tile.global_position - global_position
		ghost.size = old_tile.size
		ghost.modulate = Color.WHITE
		ghost.z_index = 2
		add_child(ghost)
		var exit := create_tween()
		exit.tween_property(ghost, "modulate:a", 0.0, PlaybookTheme.SLIDE_DURATION)
		exit.tween_callback(ghost.queue_free)


func _offers_signature(offers: Array[GameState.CallOffer], selection: int, hand: Array[Play]) -> String:
	var parts := PackedStringArray([str(selection), str(hand.size())])
	for play in hand:
		parts.append("hand:%s" % (String(play.id) if play != null else "empty"))
	for offer: GameState.CallOffer in offers:
		parts.append("%s|%s|%d|%s|%d|%s|%s|%s|%s|%s" % [
			offer.hand_index, String(offer.play.id), offer.cost, offer.description,
			offer.make_percentage, String(offer.special_variant), offer.chain_make_bonus_applied,
		offer._owner_id, offer._revision, _offer_role_identity(offer),
		])
	return "\n".join(parts)


func _offer_role_identity(offer: GameState.CallOffer) -> String:
	var identities := PackedStringArray()
	for slot in _role_slots(offer):
		var player: Player = slot["player"]
		identities.append("%s:%s" % [slot["role"], player.get_instance_id() if player != null else 0])
	return ",".join(identities)


func _offer_has_live_chain_bonus(offer: GameState.CallOffer) -> bool:
	return offer != null and offer.chain_make_bonus_applied


func _select_group(index: int) -> void:
	if not _active or index < 0 or index >= _groups.size() or _selected_group == index:
		return
	_selected_group = index
	_select_offer(_groups[index][0])


## One editable row per role the selected play uses. The role name stays
## fixed; the player holding it is picked right there, in the same field.
## Changing a row re-selects the offer that matches every row's pick.
func _rebuild_role_rows() -> void:
	for child in _role_rows.get_children():
		_role_rows.remove_child(child)
		child.queue_free()
	_role_row_controls.clear()
	_role_row_names.clear()
	if _offer == null or _selected_group < 0:
		return
	var group: Array = _groups[_selected_group]
	var slots := _editable_roles(_offer, group)
	for slot in slots:
		var role: String = slot["role"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_role_rows.add_child(row)
		var label := Label.new()
		label.text = role + ":"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_LABEL)
		row.add_child(label)
		var picker := OptionButton.new()
		picker.custom_minimum_size = Vector2(212, 34)
		picker.fit_to_longest_item = false
		picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		for player in _role_candidates(group, role):
			picker.add_item(_player_choice_label(player))
			picker.set_item_metadata(picker.item_count - 1, player)
		var current: Player = slot["player"]
		var selected := 0
		for i in picker.item_count:
			if picker.get_item_metadata(i) == current:
				selected = i
				break
		picker.select(selected)
		picker.item_selected.connect(_on_role_row_selected.bind(role))
		row.add_child(picker)
		# The whole row band is the picker's click target: a click on the
		# label or the empty space beside the picker opens the popup, so
		# there is no dead strip between rows.
		row.gui_input.connect(_on_role_row_gui_input.bind(picker))
		_role_row_controls.append(picker)
		_role_row_names.append(role)


func _on_role_row_gui_input(event: InputEvent, picker: OptionButton) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			picker.show_popup()


func _rebuild_variant_picker() -> void:
	_variant.clear()
	if _offer == null or _selected_group < 0:
		_variant.hide()
		return
	var wanted := _current_role_selection()
	var variants: Array[StringName] = []
	for offer: GameState.CallOffer in _groups[_selected_group]:
		if _offer_matches(offer, wanted) and offer.special_variant not in variants:
			variants.append(offer.special_variant)
	if variants.size() <= 1:
		_variant.hide()
		return
	for variant in variants:
		_variant.add_item(_variant_label(variant))
		_variant.set_item_metadata(_variant.item_count - 1, variant)
	var selected := 0
	for i in _variant.item_count:
		if _variant.get_item_metadata(i) == _offer.special_variant:
			selected = i
			break
	_variant.select(selected)
	_variant.show()


func _on_role_row_selected(index: int, role: String) -> void:
	if _selected_group < 0 or index < 0:
		return
	var picker := _role_picker_for(role)
	if picker == null:
		return
	var player := picker.get_item_metadata(index) as Player
	var wanted := _current_role_selection()
	wanted[role] = player
	var group: Array = _groups[_selected_group]
	var offer_match := _find_offer_matching(group, wanted)
	if offer_match == null:
		offer_match = _find_offer_matching(group, {role: player})
	if offer_match != null:
		_select_offer(offer_match)


func _select_variant(index: int) -> void:
	if index < 0 or _selected_group < 0:
		return
	var variant := _variant.get_item_metadata(index) as StringName
	var wanted := _current_role_selection()
	for offer: GameState.CallOffer in _groups[_selected_group]:
		if _offer_matches(offer, wanted) and offer.special_variant == variant:
			_select_offer(offer)
			return


func _select_offer(offer: GameState.CallOffer) -> void:
	if offer == null:
		return
	_offer = offer
	if _selected_group >= 0 and _selected_group < _buttons.size():
		_refresh_tile_offer(_buttons[_selected_group], offer)
	var audible := _offer.play.special_effect == &"audible"
	_audible_discard.visible = audible and _audible_discard.item_count > 0
	_submit.text = "Use Audible" if audible else "Call Play"
	_submit.disabled = not _active or (audible and _audible_discard.item_count == 0)
	_detail.text = ""
	_detail.tooltip_text = ""
	# The play description lives in the card's hover hint. Keep only the
	# mechanically distinct next-possession grant in the detail line.
	if _offer.play.grants_next_possession_call:
		_detail.text = "+1 next possession"
	_rebuild_role_rows()
	_rebuild_variant_picker()


# Five 174 × 142 cells, each with 10 px around a 154 × 122 tile.
# The transparent chain overlay is cropped to its inset panel.
func _card_style(face: Face, focused := false) -> StyleBox:
	if _cards == null:
		return _fallback_card_style(face, focused)
	var style := StyleBoxTexture.new()
	style.texture = _cards
	var region := Rect2(Vector2(face * CARD_CELL.x, CARD_CELL.y if focused else 0), CARD_CELL)
	if face == Face.CHAIN:
		style.region_rect = region.grow(-14)
		style.draw_center = false
	else:
		style.region_rect = region
		style.set_expand_margin_all(10)
		style.content_margin_left = 9
		style.content_margin_right = 9
		style.content_margin_top = 4
		style.content_margin_bottom = 4
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, 6 if face == Face.CHAIN else 18)
	return style


func _fallback_card_style(face: Face, focused: bool) -> StyleBoxFlat:
	if face == Face.CHAIN:
		var edge := _box(Color.TRANSPARENT, PlaybookTheme.ACCENT,
			PlaybookTheme.OUTLINE_THICK, PlaybookTheme.CORNER_CARD)
		edge.draw_center = false
		return edge
	var fill := PlaybookTheme.PAPER
	if face == Face.HOVER:
		fill = PlaybookTheme.PAPER_TILE_HIGHLIGHT
	elif face in [Face.SELECTED, Face.HEAT]:
		fill = PlaybookTheme.PAPER_TILE_SHADE
	var border := PlaybookTheme.ACCENT if focused else PlaybookTheme.INK
	var style := _box(fill, border, PlaybookTheme.OUTLINE_THICK, PlaybookTheme.CORNER_CARD)
	style.shadow_color = PlaybookTheme.HEAT if face == Face.HEAT else PlaybookTheme.SHADOW
	style.shadow_size = 9 if face == Face.HEAT else 5
	style.shadow_offset = Vector2.ZERO if face == Face.HEAT else Vector2(2, 3)
	return style


# The second row replaces the whole face on focus, including the corners.
func _set_card_styles(button: Button, focused: bool) -> void:
	var offer := _tile_offers.get(button) as GameState.CallOffer
	if offer == null:
		return
	var heat := offer.play.is_heat_check
	var normal := _card_style(Face.HEAT if heat else Face.NORMAL, focused)
	var selected := normal if heat else _card_style(Face.SELECTED, focused)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("hover", normal if heat else _card_style(Face.HOVER, focused))
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)


func _refresh_tile_offer(button: Button, offer: GameState.CallOffer) -> void:
	(button.get_node("Title") as Label).text = offer.play.display_name
	(button.get_node("Cost") as Label).text = str(offer.cost)
	var pips := button.get_node("MakePips") as MakeChancePips
	pips.visible = offer.make_percentage >= 0
	pips.set_count(roundi(clampf(offer.make_percentage, 0.0, 100.0) / 20.0))
	_tile_offers[button] = offer
	if _hint_button == button and _hint_bubble.visible:
		_show_hint(button)
	var chain_active := _offer_has_live_chain_bonus(offer)
	_set_card_styles(button, button.has_focus())
	var old_edge := button.get_node_or_null("ChainEdge")
	if chain_active and old_edge != null:
		return
	if old_edge != null:
		button.remove_child(old_edge)
		old_edge.queue_free()
	if chain_active:
		var chain_edge := Panel.new()
		chain_edge.name = "ChainEdge"
		chain_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chain_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		chain_edge.offset_left = 4
		chain_edge.offset_right = -4
		chain_edge.offset_top = 4
		chain_edge.offset_bottom = -4
		chain_edge.add_theme_stylebox_override("panel", _card_style(Face.CHAIN))
		var animate_chain := button.is_inside_tree()
		if animate_chain:
			chain_edge.modulate.a = 0.0
		button.add_child(chain_edge)
		if animate_chain:
			var glow := create_tween()
			glow.tween_property(chain_edge, "modulate:a", 1.0, PlaybookTheme.CHAIN_GLOW_DURATION)


## Wrap the sentence at the hint width and reserve space for every line.
func _show_hint(button: Button) -> void:
	var offer: GameState.CallOffer = _tile_offers.get(button)
	if offer == null or not _open:
		return
	_hint_button = button
	var description := offer.play.description.strip_edges()
	var sentence_end := description.find(". ")
	if sentence_end >= 0:
		description = description.left(sentence_end + 1)
	if description.is_empty():
		_hide_hint()
		return
	_hint_label.text = description
	var width := minf(HINT_WIDTH, get_viewport_rect().size.x - HINT_SCREEN_MARGIN * 2.0)
	_hint_label.size.x = width - HINT_PAD_X * 2.0
	var line_count := _hint_label.get_line_count()
	var height := float(_hint_label.get_theme_constant("line_spacing") * (line_count - 1))
	for line in line_count:
		height += _hint_label.get_line_height(line)
	_hint_bubble.size = Vector2(width, height + HINT_PAD_Y * 2.0)
	_position_hint()
	_hint_bubble.show()
	set_process(true)


func _process(_delta: float) -> void:
	_position_hint()


func _position_hint() -> void:
	var tile_rect := _hint_button.get_global_rect()
	var viewport := get_viewport_rect().grow(-HINT_SCREEN_MARGIN)
	var hint_size := _hint_bubble.size
	var above := tile_rect.position.y - hint_size.y - HINT_GAP
	var y := above if above >= viewport.position.y else tile_rect.end.y + HINT_GAP
	_hint_bubble.global_position = Vector2(
		clampf(tile_rect.get_center().x - hint_size.x * 0.5, viewport.position.x,
			maxf(viewport.position.x, viewport.end.x - hint_size.x)),
		clampf(y, viewport.position.y, maxf(viewport.position.y, viewport.end.y - hint_size.y)),
	)


func _hide_hint() -> void:
	set_process(false)
	_hint_button = null
	if _hint_bubble != null:
		_hint_bubble.visible = false


func _role_picker_for(role: String) -> OptionButton:
	for i in _role_row_names.size():
		if _role_row_names[i] == role:
			return _role_row_controls[i]
	return null


func _current_role_selection() -> Dictionary:
	var wanted := {}
	for i in _role_row_names.size():
		var picker := _role_row_controls[i]
		if picker.selected >= 0:
			wanted[_role_row_names[i]] = picker.get_item_metadata(picker.selected)
	return wanted


func _find_offer_matching(group: Array, wanted: Dictionary) -> GameState.CallOffer:
	for offer: GameState.CallOffer in group:
		if _offer_matches(offer, wanted):
			return offer
	return null


func _offer_matches(offer: GameState.CallOffer, wanted: Dictionary) -> bool:
	var slots := _role_slots(offer)
	for role in wanted:
		var found := false
		for slot in slots:
			if slot["role"] == role and slot["player"] == wanted[role]:
				found = true
				break
		if not found:
			return false
	return true


## Prefer the later label (Shooter over Receiver or Screener). Comparing
## assignments across the whole group preserves independent choices even
## when the selected offer happens to give two jobs to one player.
func _editable_roles(selected: GameState.CallOffer, group: Array) -> Array:
	var slots := _role_slots(selected)
	var assignments := {}
	for slot in slots:
		assignments[slot.role] = []
	for offer: GameState.CallOffer in group:
		for slot in _role_slots(offer):
			if assignments.has(slot.role):
				assignments[slot.role].append(slot.player)
	var visible_roles: Array = []
	var seen: Array = []
	slots.reverse()
	for slot in slots:
		var players: Array = assignments[slot.role]
		if players.size() == group.size():
			if players in seen:
				continue
			seen.append(players)
		visible_roles.push_front(slot)
	return visible_roles


## Role slots mirror the engine's role labels for the offer, in the same
## order: passer/receiver, handler, screener or partner, shooter.
func _role_slots(offer: GameState.CallOffer) -> Array:
	var slots: Array = []
	if offer == null or offer.preview == null:
		return slots
	var preview: PlayContext = offer.preview
	if preview.passer != null:
		slots.append({"role": "Passer", "player": preview.passer})
		if preview.receiver != null:
			slots.append({"role": "Receiver", "player": preview.receiver})
	elif preview.handler != null:
		slots.append({"role": "Handler", "player": preview.handler})
	if preview.screener != null:
		slots.append({"role": "Screener", "player": preview.screener})
	elif preview.partner != null:
		slots.append({"role": "Partner", "player": preview.partner})
	if preview.shooter != null and not (
		offer.play.special_effect == &"highlight_reel" and preview.receiver == preview.shooter
	):
		slots.append({"role": "Shooter", "player": preview.shooter})
	return slots


func _role_candidates(group: Array, role: String) -> Array[Player]:
	var candidates: Array[Player] = []
	for offer: GameState.CallOffer in group:
		for slot in _role_slots(offer):
			if slot["role"] == role and slot["player"] != null \
				and slot["player"] not in candidates:
				candidates.append(slot["player"])
	return candidates


func _player_choice_label(player: Player) -> String:
	if player == null:
		return "Current handler"
	return String(_player_label.call(player))


func _variant_label(variant: StringName) -> String:
	match variant:
		&"no_look":
			return "No-look pass"
		&"alley_oop":
			return "Alley-oop"
		&"three":
			return "Three-pointer"
		_:
			return "Standard"


func _commit() -> void:
	if _active and _open and _offer != null:
		if _offer.play.special_effect == &"audible":
			if _audible_discard.item_count == 0:
				return
			audible_requested.emit(
				_offer.hand_index,
				int(_audible_discard.get_item_metadata(_audible_discard.selected)),
			)
			return
		play_committed.emit(_offer)


func _toggle_open() -> void:
	if not _active:
		return
	_set_open(not _open)
	if _open:
		if not _buttons.is_empty():
			_buttons[maxi(0, _selected_group)].grab_focus()
		else:
			_tab.grab_focus()


func _set_open(open: bool, animate := true) -> void:
	_open = open
	_hide_hint()
	_tab.text = "Close playbook" if open else "Open playbook"
	if open:
		_sheet.show()
	else:
		for row in _role_row_controls:
			row.get_popup().hide()
		_variant.get_popup().hide()
		_audible_discard.get_popup().hide()
		if _active:
			_tab.grab_focus()
		else:
			_tab.release_focus()
	if _slide != null:
		_slide.kill()
	var bottom := (get_parent() as Control).size.y
	var target := bottom - (BOARD_HEIGHT + OPEN_BOTTOM_GAP if open else CLOSED_PEEK)
	if animate:
		_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide.tween_property(self, "position:y", target, PlaybookTheme.SLIDE_DURATION)
		if not open:
			_slide.tween_callback(_sheet.hide)
	else:
		position.y = target
		_sheet.visible = open


func _fit() -> void:
	var bounds := (get_parent() as Control).size
	size = Vector2(minf(bounds.x - 32, BOARD_WIDTH), BOARD_HEIGHT)
	position.x = (bounds.x - size.x) * 0.5
	if _slide != null:
		_slide.kill()
	position.y = bounds.y - (BOARD_HEIGHT + OPEN_BOTTOM_GAP if _open else CLOSED_PEEK)
	_sheet.visible = _open
	queue_redraw()


func _draw() -> void:
	# Board and paper occupy the first 415 rows. Center the fixed hardware
	# from the last 54 rows independently on narrower windows.
	if _board != null:
		draw_texture_rect_region(_board, Rect2(Vector2.ZERO, size), Rect2(0, 0, 720, 415))
		draw_texture_rect_region(_board, Rect2(size.x / 2 - 80, 0, 160, 54), Rect2(0, 415, 160, 54))
		return
	var backing := Rect2(0, 15, size.x, size.y - 15)
	draw_style_box(_box(Color("#442921"), Color("#21191b"), 2, 18), backing)
	draw_style_box(_box(Color("#704635"), Color("#85573e"), 2, 14),
		backing.grow(-4).grow_side(SIDE_BOTTOM, -3))
	var top := 27.0
	var width := size.x
	var bottom := size.y - 18
	for grain in range(11):
		var y := top + grain * 31
		draw_line(Vector2(9, y), Vector2(23 - grain % 4, y + 13), Color("#85573e"), 1)
		draw_line(Vector2(width - 10, y + 1), Vector2(width - 21, y + 11), Color("#5c382d"), 1)
	draw_line(Vector2(25, 21), Vector2(width - 25, 21), Color("#a26c4a"), 2)
	draw_line(Vector2(25, bottom + 8), Vector2(width - 25, bottom + 8), Color("#54342b"), 2)

	var edge := width - 24.0
	var paper_top := 38.0
	var paper := PackedVector2Array([Vector2(24, paper_top), Vector2(edge, paper_top),
		Vector2(edge, bottom - 20), Vector2(edge - 20, bottom), Vector2(24, bottom)])
	draw_set_transform(Vector2(1, 3))
	draw_colored_polygon(paper, Color("#3d2824"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(paper, PlaybookTheme.PAPER)
	draw_polyline(PackedVector2Array([paper[4], paper[0], paper[1]]), Color("#faebc5"), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(edge - 20, bottom),
		Vector2(edge - 18, bottom - 18), Vector2(edge, bottom - 20)]), Color("#c9a978"))
	for y in [94, 215, 244, 273, 302, 330]:
		draw_line(Vector2(37, y), Vector2(edge - 13, y), Color(Color("#af8c61"), 0.30), 1)
	draw_line(Vector2(38, paper_top + 1), Vector2(38, bottom - 1), Color(Color("#934d42"), 0.34), 1)
	_draw_clip(width / 2)


func _draw_clip(center: float) -> void:
	var charcoal := Color("#302a2a")
	var steel := Color("#6f7370")
	var light := Color("#b3b2a3")
	var plate := PackedVector2Array([Vector2(-76, 28), Vector2(-67, 18), Vector2(-47, 15),
		Vector2(-37, 4), Vector2(-28, 0), Vector2(28, 0), Vector2(37, 4), Vector2(47, 15),
		Vector2(67, 18), Vector2(76, 28), Vector2(76, 40), Vector2(68, 48), Vector2(-68, 48),
		Vector2(-76, 40)])
	draw_set_transform(Vector2(center, 4))
	draw_colored_polygon(plate, Color("#382823"))
	draw_set_transform(Vector2(center, 1))
	draw_colored_polygon(plate, charcoal)
	draw_rect(Rect2(-68, 28, 136, 11), steel)
	draw_rect(Rect2(-67, 28, 134, 2), light)
	draw_rect(Rect2(-60, 41, 120, 3), Color("#575652"))
	draw_style_box(_box(steel, steel, 2, 7), Rect2(-39, 4, 78, 23))
	draw_style_box(_box(Color("#593b2e"), charcoal, 2, 6), Rect2(-26, 8, 52, 12))
	draw_line(Vector2(-19, 17), Vector2(19, 17), Color("#937052"), 1)
	for x in [-57, 57]:
		draw_circle(Vector2(x, 34), 4, charcoal)
		draw_circle(Vector2(x, 33), 2.3, light)
	draw_set_transform(Vector2.ZERO)


func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = PlaybookTheme.FONT_BODY
	result.set_color("font_color", "Label", PlaybookTheme.INK)
	for control: String in ["Button", "OptionButton"]:
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fill := PlaybookTheme.PAPER
			var border := PlaybookTheme.PAPER_BORDER
			if state in ["pressed", "hover_pressed"]:
				fill = PlaybookTheme.PAPER_TILE
				border = PlaybookTheme.ACCENT
			elif state == "hover":
				fill = PlaybookTheme.PAPER_TILE_ALT
				border = PlaybookTheme.ACCENT
			elif state == "disabled":
				fill = PlaybookTheme.PAPER_TILE_DEEP
			result.set_stylebox(state, control, _box(fill, border, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_TILE))
		result.set_stylebox("focus", control, _box(Color.TRANSPARENT, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_THICK, PlaybookTheme.CORNER_TILE))
		for color_state: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_hover_pressed_color"]:
			result.set_color(color_state, control, PlaybookTheme.INK)
		result.set_color("font_disabled_color", control, PlaybookTheme.PAPER_FONT_DISABLED)
	_submit.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
	_submit.add_theme_stylebox_override("normal", _box(PlaybookTheme.ACCENT, PlaybookTheme.ACCENT_DARK, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_submit.add_theme_stylebox_override("hover", _box(PlaybookTheme.ACCENT.lightened(0.15), PlaybookTheme.ACCENT_DARK, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_submit.add_theme_stylebox_override("pressed", _box(PlaybookTheme.ACCENT.darkened(0.15), PlaybookTheme.ACCENT_DARK, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_submit.add_theme_stylebox_override("disabled", _box(PlaybookTheme.PAPER_DISABLED, PlaybookTheme.PAPER_DISABLED_BORDER, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_submit.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_submit.add_theme_color_override(color_state, PlaybookTheme.INK)
	_submit.add_theme_color_override("font_disabled_color", PlaybookTheme.PAPER_DISABLED_TEXT)

	_hard_foul.add_theme_stylebox_override("normal", _box(PlaybookTheme.DANGER, PlaybookTheme.DANGER_DARK, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_hard_foul.add_theme_stylebox_override("hover", _box(PlaybookTheme.DANGER.lightened(0.16), PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	_hard_foul.add_theme_stylebox_override("pressed", _box(PlaybookTheme.DANGER_DARK, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_BUTTON))
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_hard_foul.add_theme_color_override(color_state, PlaybookTheme.DANGER_TEXT)

	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color",
			"font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		_tab.add_theme_color_override(color_state, Color.TRANSPARENT)
	_tab.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, PlaybookTheme.ACCENT.lightened(0.4), PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_TAB))
	result.set_constant("modulate_arrow", "OptionButton", 1)
	result.set_stylebox("panel", "PopupMenu", _box(PlaybookTheme.PAPER, PlaybookTheme.INK, PlaybookTheme.OUTLINE_MEDIUM, PlaybookTheme.CORNER_TILE))
	result.set_stylebox("hover", "PopupMenu", _box(PlaybookTheme.PAPER_POPUP_HOVER, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_SMALL))
	result.set_color("font_color", "PopupMenu", PlaybookTheme.INK)
	result.set_color("font_hover_color", "PopupMenu", PlaybookTheme.INK)
	result.set_stylebox("scroll", "HScrollBar", _box(PlaybookTheme.PAPER_SCROLL, PlaybookTheme.PAPER_SCROLL_EDGE, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_SMALL))
	# Thin ink grabber, not the old thick ember bar: no orange, no amber.
	result.set_stylebox("grabber", "HScrollBar", _box(PlaybookTheme.INK, PlaybookTheme.INK, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_SMALL))
	result.set_stylebox("grabber_highlight", "HScrollBar", _box(PlaybookTheme.ARENA_HOVER, PlaybookTheme.INK, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_SMALL))
	result.set_stylebox("background", "ProgressBar", _box(PlaybookTheme.PAPER_TILE_DEEP, PlaybookTheme.PAPER_BORDER, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_TILE))
	result.set_stylebox("fill", "ProgressBar", _box(PlaybookTheme.ACCENT, PlaybookTheme.ACCENT_DARK, PlaybookTheme.OUTLINE_FINE, PlaybookTheme.CORNER_TILE))
	return result


func _style_scrollbar(bar: ScrollBar, horizontal: bool) -> void:
	bar.custom_minimum_size = Vector2(0, 7) if horizontal else Vector2(7, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(PlaybookTheme.INK, 0.18)
	track.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("scroll", track)
	for style_name: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = PlaybookTheme.INK
		grabber.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(style_name, grabber)


class MakeChancePips extends Control:
	var count := 0

	@export_storage var _texture: Texture2D

	func _init(texture: Texture2D = null) -> void:
		_texture = texture
		custom_minimum_size = Vector2(50, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_count(value: int) -> void:
		count = clampi(value, 0, 5)
		queue_redraw()

	func _draw() -> void:
		for index in count:
			var center := Vector2(5.0 + index * 9.0, size.y * 0.5)
			if _texture != null:
				draw_texture_rect_region(_texture, Rect2(center - Vector2(5, 5), PIP_REGION.size), PIP_REGION)
			else:
				draw_circle(center, 3.0, PlaybookTheme.INK)


func _box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box
