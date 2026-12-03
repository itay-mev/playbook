extends Control
## Owns the drawer and the coach's selection from GameState's legal assignments.

signal play_committed(offer: GameState.CallOffer)
signal audible_requested(audible_hand_index: int, discard_hand_index: int)
signal hard_foul_toggle_requested

const Diagram := preload("res://scripts/presentation/play_diagram.gd")
const BOARD_WIDTH := 720.0
const BOARD_HEIGHT := 391.0
const CLOSED_PEEK := 56.0
const OPEN_BOTTOM_GAP := 14.0
const HOVER_GRACE := 0.22
const PAPER := Color("#ead7ad")
const INK := Color("#493730")
const RED := Color("#934d42")
const BLUE := Color("#315775")
const GOLD := Color("#c08a4b")

@onready var _tab: Button = %ClipboardTab
@onready var _sheet: Control = %Sheet
@onready var _scroll: ScrollContainer = %PlayScroll
@onready var _tiles: HBoxContainer = %PlayTiles
@onready var _detail: Label = %PlayDetail
@onready var _cost: Label = %CallCost
@onready var _role_summary: Label = %RoleSummary
@onready var _participant: OptionButton = %ClipboardParticipant
@onready var _partner: OptionButton = %ClipboardPartner
@onready var _submit: Button = %CallPlay
@onready var _audible_discard: OptionButton = %AudibleDiscard
@onready var _hard_foul: Button = %HardFoulToggle

var _groups: Array[Array] = []
var _buttons: Array[Button] = []
var _selected_group := -1
var _offer: GameState.CallOffer
var _player_label: Callable
var _open := false
var _pinned := false
var _active := false
var _slide: Tween
var _hover_grace := HOVER_GRACE
var _clip_hovered := false
var _external_open_hold := false


func _ready() -> void:
	theme = _make_theme()
	_tab.mouse_entered.connect(_open_on_hover)
	_tab.mouse_exited.connect(_clear_clip_hover)
	_tab.pressed.connect(_toggle_pin)
	_participant.item_selected.connect(_select_participant)
	_partner.item_selected.connect(_select_partner)
	_submit.pressed.connect(_commit)
	_audible_discard.hide()
	_hard_foul.pressed.connect(func() -> void: hard_foul_toggle_requested.emit())
	_hard_foul.hide()
	(get_parent() as Control).resized.connect(_fit)
	_sheet.hide()
	hide()
	_fit()
	set_process(false)


func _process(delta: float) -> void:
	var viewport := get_viewport()
	var hovered := viewport.gui_get_hovered_control()
	var focused := viewport.gui_get_focus_owner()
	if _external_open_hold or hovered == self or (hovered != null and is_ancestor_of(hovered)) or (
		focused != null and _sheet.is_ancestor_of(focused)
	) or _participant.get_popup().visible or _partner.get_popup().visible:
		_hover_grace = HOVER_GRACE
	else:
		_hover_grace -= delta
		if _hover_grace <= 0.0:
			_set_open(false)


## Keep a child modal from dismissing the hovered clipboard beneath it.
func set_external_open_hold(held: bool) -> void:
	_external_open_hold = held
	if held:
		_hover_grace = HOVER_GRACE


func set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	visible = active
	_tab.disabled = not active
	_submit.disabled = not active or _offer == null
	_pinned = false
	_set_open(false, false)


func focus_entry() -> void:
	if _active and not _open:
		_tab.grab_focus()


func present(
	offers: Array[GameState.CallOffer], selection: int, player_label: Callable,
	hand: Array[Play] = [],
) -> void:
	_player_label = player_label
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

	_scroll.visible = not _groups.is_empty()
	if _groups.is_empty():
		_detail.text = "No legal calls"
		_cost.text = ""
		_role_summary.text = ""
		_participant.hide()
		_partner.hide()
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
	button.text = offer.play.display_name
	button.custom_minimum_size = Vector2(120, 99)
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.toggle_mode = true
	button.button_group = group
	button.add_theme_font_size_override("font_size", 14)
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var fill := Color.TRANSPARENT
		var border := Color.TRANSPARENT
		if style_name in ["pressed", "hover_pressed"]:
			fill = Color(Color("#e5c999"), 0.55)
			border = BLUE
		elif style_name == "hover":
			fill = Color(Color("#f7ecc9"), 0.72)
		var tile_style := _box(fill, border, 2, 3)
		tile_style.content_margin_top = 68
		tile_style.content_margin_bottom = 4
		button.add_theme_stylebox_override(style_name, tile_style)
	var diagram := Diagram.new()
	diagram.play_id = offer.play.id
	diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(diagram)
	diagram.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	diagram.offset_left = 10
	diagram.offset_right = -10
	diagram.offset_top = 2
	diagram.offset_bottom = 68
	return button


func _select_group(index: int) -> void:
	if not _active or index < 0 or index >= _groups.size() or _selected_group == index:
		return
	_selected_group = index
	_participant.clear()
	var participants: Array[Player] = []
	for offer: GameState.CallOffer in _groups[index]:
		if offer.participant not in participants:
			participants.append(offer.participant)
	var first: GameState.CallOffer = _groups[index][0]
	var role := _participant_role(first)
	for player in participants:
		var player_offer := first
		for offer: GameState.CallOffer in _groups[index]:
			if offer.participant == player:
				player_offer = offer
				break
		var resolved_role := _roles_for_player(player_offer.preview, player)
		_participant.add_item(_choice_label(resolved_role if not resolved_role.is_empty() else role, player))
		_participant.set_item_metadata(_participant.item_count - 1, player)
	_participant.visible = participants.size() > 1
	_participant.select(0)
	_select_participant(0)


func _select_participant(index: int) -> void:
	if _selected_group < 0 or index < 0:
		return
	var player := _participant.get_item_metadata(index) as Player
	_partner.clear()
	for offer: GameState.CallOffer in _groups[_selected_group]:
		if offer.participant == player:
			var assigned_player := offer.partner if offer.partner != null else offer.participant
			var role := _roles_for_player(offer.preview, assigned_player)
			if role.is_empty():
				role = _participant_role(offer) if offer.partner == null else "Partner"
			var label := _choice_label(role, assigned_player)
			if offer.special_variant == &"no_look":
				label += " · No-look pass"
			elif offer.special_variant == &"alley_oop":
				label += " · Alley-oop"
			elif offer.special_variant == &"three":
				label += " · Three-pointer"
			_partner.add_item(label)
			_partner.set_item_metadata(_partner.item_count - 1, offer)
	_partner.visible = _partner.item_count > 1
	_partner.select(0)
	_select_partner(0)


func _select_partner(index: int) -> void:
	if index < 0:
		return
	_offer = _partner.get_item_metadata(index) as GameState.CallOffer
	if _offer == null:
		return
	var audible := _offer.play.special_effect == &"audible"
	_audible_discard.visible = audible and _audible_discard.item_count > 0
	_submit.text = "Use Audible" if audible else "Call Play"
	_submit.disabled = not _active or (audible and _audible_discard.item_count == 0)
	_detail.text = _offer.description + _trait_play_annotation(_offer)
	_detail.tooltip_text = _trait_play_details(_offer)
	_cost.text = "%d Play Call%s" % [_offer.cost, "" if _offer.cost == 1 else "s"]
	if _offer.make_percentage >= 0:
		_cost.text += "  ·  %d%% make chance" % _offer.make_percentage
	if _offer.play.grants_next_possession_call:
		_cost.text += "  ·  +1 next possession"
	_role_summary.text = "\n".join(_offer.role_labels)
	_submit.disabled = not _active or (audible and _audible_discard.item_count == 0)


func _participant_role(offer: GameState.CallOffer) -> String:
	if offer.play.court_roles == Play.CourtRoles.RESET:
		return "New handler"
	if offer.play.court_roles == Play.CourtRoles.PASS:
		return "Receiver"
	if offer.play.special_effect == &"captains_huddle":
		return "Leader"
	if offer.participant == offer.preview.handler and offer.play.supports_partner():
		return "Handler"
	return "Shooter"


func _roles_for_player(preview: PlayContext, player: Player) -> String:
	if preview == null or player == null:
		return ""
	var roles := PackedStringArray()
	if preview.passer == player:
		roles.append("Passer")
	if preview.screener == player:
		roles.append("Screener")
	if preview.receiver == player:
		roles.append("Receiver")
	if preview.shooter == player:
		roles.append("Shooter")
	if roles.is_empty() and preview.handler == player:
		roles.append("Handler")
	if roles.is_empty() and preview.partner == player:
		roles.append("Partner")
	return " / ".join(roles)


func _choice_label(role: String, player: Player) -> String:
	if player == null:
		return "Current handler"
	var label := "%s · %s" % [role, _player_label.call(player)]
	if not player.traits.is_empty() and player.traits[0] != null:
		label += " · " + player.traits[0].display_name
	return label


func _trait_play_annotation(offer: GameState.CallOffer) -> String:
	if offer == null or offer.participant == null:
		return ""
	var trait_names := PackedStringArray()
	var unlocked := false
	for player_trait: PlayerTrait in offer.participant.traits:
		if player_trait == null:
			continue
		trait_names.append(player_trait.display_name)
		unlocked = unlocked or offer.play.id in player_trait.unlocked_play_ids
	if trait_names.is_empty():
		return ""
	var annotation := "\nTraits: " + ", ".join(trait_names)
	if unlocked:
		annotation += " · Special unlocked"
	return annotation


func _trait_play_details(offer: GameState.CallOffer) -> String:
	if offer == null or offer.play == null or offer.participant == null:
		return ""
	var notes := PackedStringArray()
	if offer.preview != null and not offer.preview.trait_effect_notes.is_empty():
		notes.append("Active trait effects: " + "; ".join(offer.preview.trait_effect_notes))
	for player_trait: PlayerTrait in offer.participant.traits:
		if player_trait == null:
			continue
		var unlocked_names: PackedStringArray = []
		var reactions: PackedStringArray = []
		var passives: PackedStringArray = []
		for play_id: StringName in player_trait.unlocked_play_ids:
			var special := SpecialPlayCatalog.find_play(play_id)
			if special == null and play_id == SpecialPlayCatalog.LOGO_THREE_UNLOCK:
				special = load("res://resources/plays/logo_three.tres") as Play
			if special == null:
				continue
			match special.special_mode:
				"reaction": reactions.append(special.display_name)
				"passive": passives.append(special.display_name)
				_: unlocked_names.append(special.display_name)
		var locked_names: PackedStringArray = []
		for special_name: String in TraitRules.all_special_play_names():
			if special_name not in unlocked_names and special_name not in reactions \
				and special_name not in passives:
				locked_names.append(special_name)
		notes.append("%s: %s" % [player_trait.display_name, player_trait.draft_copy])
		if not unlocked_names.is_empty():
			notes.append("Unlocked special cards: %s" % ", ".join(unlocked_names))
		if not reactions.is_empty():
			notes.append("Defensive reactions: %s" % ", ".join(reactions))
		if not passives.is_empty():
			notes.append("Active passives: %s" % ", ".join(passives))
		if not locked_names.is_empty():
			notes.append("Other locked specials: %s" % ", ".join(locked_names))
		if offer.play.id in player_trait.unlocked_play_ids:
			notes.append("This planned special belongs to %s." % player_trait.display_name)
		elif not offer.play.trait_unlock_ids.is_empty() and player_trait.id not in offer.play.trait_unlock_ids:
			var required := TraitRules.find_trait(offer.play.trait_unlock_ids[0])
			if required != null:
				notes.append("Requires an active %s player." % required.display_name)
		for tag: StringName in offer.play.tags:
			for effect: Dictionary in player_trait.drawback_effects:
				if effect.get("trigger", &"") == tag:
					notes.append("%s drawback: %s" % [player_trait.display_name, player_trait.drawback_description])
	return "\n" + "\n".join(notes) if not notes.is_empty() else ""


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


func _open_on_hover() -> void:
	_clip_hovered = true
	queue_redraw()
	if _active and not _open and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_set_open(true)


func _clear_clip_hover() -> void:
	_clip_hovered = false
	queue_redraw()


func _toggle_pin() -> void:
	if not _active:
		return
	if _pinned:
		_pinned = false
		_set_open(false)
	else:
		_pinned = true
		_set_open(true)
		if not _buttons.is_empty():
			_buttons[maxi(0, _selected_group)].grab_focus()
		else:
			_tab.grab_focus()


func _set_open(open: bool, animate := true) -> void:
	_open = open
	_hover_grace = HOVER_GRACE
	set_process(open and not _pinned)
	_tab.text = "Close playbook" if _pinned else ("Keep playbook open" if open else "Open playbook")
	if open:
		_sheet.show()
	else:
		_participant.get_popup().hide()
		_partner.get_popup().hide()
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
		_slide.tween_property(self, "position:y", target, 0.23)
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
	draw_colored_polygon(paper, PAPER)
	draw_polyline(PackedVector2Array([paper[4], paper[0], paper[1]]), Color("#faebc5"), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(edge - 20, bottom),
		Vector2(edge - 18, bottom - 18), Vector2(edge, bottom - 20)]), Color("#c9a978"))
	for y in [94, 215, 244, 273, 302, 330]:
		draw_line(Vector2(37, y), Vector2(edge - 13, y), Color(Color("#af8c61"), 0.30), 1)
	draw_line(Vector2(38, paper_top + 1), Vector2(38, bottom - 1), Color(Color("#934d42"), 0.34), 1)
	_draw_clip(width / 2)


func _draw_clip(center: float) -> void:
	var charcoal := Color("#302a2a")
	var steel := Color("#6f7370").lightened(0.14) if _clip_hovered else Color("#6f7370")
	var light := Color("#b3b2a3")
	var plate := PackedVector2Array([Vector2(-76, 28), Vector2(-67, 18), Vector2(-47, 15),
		Vector2(-37, 4), Vector2(-28, 0), Vector2(28, 0), Vector2(37, 4), Vector2(47, 15),
		Vector2(67, 18), Vector2(76, 28), Vector2(76, 40), Vector2(68, 48), Vector2(-68, 48),
		Vector2(-76, 40)])
	draw_set_transform(Vector2(center, 4))
	draw_colored_polygon(plate, Color("#382823"))
	draw_set_transform(Vector2(center, 1))
	draw_colored_polygon(plate, charcoal)
	draw_polyline(PackedVector2Array(plate.slice(0, 10)), light, 2)
	draw_rect(Rect2(-68, 28, 136, 11), steel)
	draw_rect(Rect2(-67, 28, 134, 2), light)
	draw_rect(Rect2(-60, 41, 120, 3), Color("#575652"))
	draw_style_box(_box(steel, light, 2, 7), Rect2(-39, 4, 78, 23))
	draw_style_box(_box(Color("#593b2e"), charcoal, 2, 6), Rect2(-26, 8, 52, 12))
	draw_line(Vector2(-19, 17), Vector2(19, 17), Color("#937052"), 1)
	for x in [-57, 57]:
		draw_circle(Vector2(x, 34), 4, charcoal)
		draw_circle(Vector2(x, 33), 2.3, light)
	draw_set_transform(Vector2.ZERO)


func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 16
	result.set_color("font_color", "Label", INK)
	for control: String in ["Button", "OptionButton"]:
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fill := PAPER
			var border := Color("#a5805e")
			if state in ["pressed", "hover_pressed"]:
				fill = Color("#f3e7c7")
				border = BLUE
			elif state == "hover":
				fill = Color("#f0dfb7")
				border = GOLD
			elif state == "disabled":
				fill = Color("#ddc89d")
			result.set_stylebox(state, control, _box(fill, border, 2, 3))
		result.set_stylebox("focus", control, _box(Color.TRANSPARENT, BLUE, 3, 3))
		for color_state: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_hover_pressed_color"]:
			result.set_color(color_state, control, INK)
		result.set_color("font_disabled_color", control, Color("#806958"))
	_submit.add_theme_font_size_override("font_size", 17)
	_submit.add_theme_stylebox_override("normal", _box(BLUE, Color("#213e57"), 2, 4))
	_submit.add_theme_stylebox_override("hover", _box(Color("#406e90"), GOLD, 2, 4))
	_submit.add_theme_stylebox_override("pressed", _box(GOLD, Color("#8e6237"), 2, 4))
	_submit.add_theme_stylebox_override("disabled", _box(Color("#9b927f"), Color("#786f60"), 2, 4))
	_submit.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD, 2, 4))
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_submit.add_theme_color_override(color_state, Color("#fff4db"))
	_submit.add_theme_color_override("font_disabled_color", Color("#dfd1b6"))

	for selector: OptionButton in [_participant, _partner, _audible_discard]:
		selector.add_theme_stylebox_override("normal", _box(BLUE, Color("#213e57"), 2, 4))
		selector.add_theme_stylebox_override("hover", _box(Color("#406e90"), GOLD, 2, 4))
		selector.add_theme_stylebox_override("pressed", _box(Color("#274763"), GOLD, 2, 4))
		selector.add_theme_stylebox_override("disabled", _box(Color("#777f82"), Color("#5e6567"), 2, 4))
		selector.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD, 2, 4))
		for color_state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			selector.add_theme_color_override(color_state, Color("#fff4db"))
		selector.add_theme_color_override("font_disabled_color", Color("#d4cbb9"))

	_hard_foul.add_theme_stylebox_override("normal", _box(RED, Color("#653c36"), 2, 4))
	_hard_foul.add_theme_stylebox_override("hover", _box(RED.lightened(0.16), GOLD, 2, 4))
	_hard_foul.add_theme_stylebox_override("pressed", _box(Color("#653c36"), GOLD, 2, 4))
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_hard_foul.add_theme_color_override(color_state, Color("#fff4db"))

	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for color_state: String in ["font_color", "font_hover_color", "font_focus_color",
			"font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		_tab.add_theme_color_override(color_state, Color.TRANSPARENT)
	_tab.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, GOLD.lightened(0.4), 1, 12))
	result.set_constant("modulate_arrow", "OptionButton", 1)
	result.set_stylebox("panel", "PopupMenu", _box(PAPER, INK, 2, 3))
	result.set_stylebox("hover", "PopupMenu", _box(Color("#f7ebcb"), GOLD, 1, 2))
	result.set_color("font_color", "PopupMenu", INK)
	result.set_color("font_hover_color", "PopupMenu", BLUE)
	result.set_stylebox("scroll", "HScrollBar", _box(Color("#dfc398"), Color("#c9aa7b"), 1, 2))
	result.set_stylebox("grabber", "HScrollBar", _box(GOLD, RED, 1, 2))
	result.set_stylebox("grabber_highlight", "HScrollBar", _box(GOLD.lightened(0.15), RED, 1, 2))
	_cost.add_theme_color_override("font_color", BLUE)
	return result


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
