extends Control

signal campaign_ready(run: CampaignRun)
signal back_requested

const Run := preload("res://scripts/campaign_run.gd")
const POSITIONS := ["PG", "SG", "SF", "PF", "C"]
const ABILITIES := ["Floor General", "Sharpshooter", "Lockdown", "Glass Cleaner", "Rim Protector"]
const STAT_LABELS := ["Close shot", "Driving layup", "Mid range", "Three point", "Free throw",
	"Pass accuracy", "Ball handle", "Speed with ball", "Interior defense", "Perimeter defense",
	"Steal", "Block", "Offensive rebound", "Defensive rebound", "Speed", "Strength", "Vertical", "Stamina"]
const STAT_GROUPS := [
	["Shooting", [0, 1, 2, 3, 4]], ["Playmaking", [5, 6, 7]],
	["Defense", [8, 9, 10, 11]], ["Rebounding", [12, 13]],
	["Athleticism", [14, 15, 16]], ["Stamina", [17]],
]
const STAT_SHORT_LABELS := ["Close", "Layup", "Mid", "3PT", "FT", "Pass", "Handle",
	"Speed w/ball", "Interior", "Perimeter", "Steal", "Block", "Off. reb.", "Def. reb.",
	"Speed", "Strength", "Vertical", "Stamina"]

const BG := Color("#17191b")
const PANEL := Color("#242528")
const LINE := Color("#494446")
const INK := Color("#f4e8d5")
const MUTED := Color("#b9aaaa")
const ACCENT := Color("#ef987d")

var _run: CampaignRun
var _slot := -1
var _pending_overwrite := -1
var save_directory := Run.SAVE_DIRECTORY
var _slot_screen: VBoxContainer
var _draft_screen: VBoxContainer
var _status: Label
var _back: Button
var _pick_title: Label
var _candidate_scroll: ScrollContainer
var _candidate_buttons: Array[Button] = []
var _candidate_card_parts: Array[Dictionary] = []
var _overwrite_dialog: ConfirmationDialog


func _ready() -> void:
	anchors_preset = Control.PRESET_FULL_RECT
	theme = _make_theme()
	_build_screens()
	_show_slots()


func _build_screens() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 56)
	margins.add_theme_constant_override("margin_top", 32)
	margins.add_theme_constant_override("margin_right", 56)
	margins.add_theme_constant_override("margin_bottom", 32)
	add_child(margins)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margins.add_child(root)
	var heading := Label.new()
	heading.text = "CAMPAIGN"
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", ACCENT)
	root.add_child(heading)
	var title := Label.new()
	title.text = "Choose your roster"
	title.add_theme_font_size_override("font_size", 34)
	root.add_child(title)
	_slot_screen = VBoxContainer.new()
	_slot_screen.add_theme_constant_override("separation", 12)
	root.add_child(_slot_screen)
	_back = Button.new()
	_back.text = "Back"
	_back.pressed.connect(func() -> void: back_requested.emit())
	root.add_child(_back)
	_draft_screen = VBoxContainer.new()
	_draft_screen.add_theme_constant_override("separation", 12)
	_draft_screen.visible = false
	root.add_child(_draft_screen)
	_pick_title = Label.new()
	_pick_title.add_theme_font_size_override("font_size", 24)
	_draft_screen.add_child(_pick_title)
	_candidate_scroll = ScrollContainer.new()
	_candidate_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_candidate_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_candidate_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_draft_screen.add_child(_candidate_scroll)
	var candidates := HBoxContainer.new()
	candidates.add_theme_constant_override("separation", 18)
	candidates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_candidate_scroll.add_child(candidates)
	for index: int in 2:
		var button := Button.new()
		button.custom_minimum_size = Vector2(380, 320)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose.bind(index))
		_build_candidate_card(button)
		candidates.add_child(button)
		_candidate_buttons.append(button)
	var cancel := Button.new()
	cancel.text = "Cancel draft"
	cancel.pressed.connect(_cancel_draft)
	_draft_screen.add_child(cancel)
	_status = Label.new()
	_status.add_theme_color_override("font_color", MUTED)
	root.add_child(_status)
	_overwrite_dialog = ConfirmationDialog.new()
	_overwrite_dialog.title = "Replace campaign slot?"
	_overwrite_dialog.dialog_text = "This will replace the saved roster in this slot."
	_overwrite_dialog.confirmed.connect(_confirm_overwrite)
	_overwrite_dialog.canceled.connect(_cancel_overwrite)
	add_child(_overwrite_dialog)


func _show_slots() -> void:
	_slot_screen.show()
	_back.show()
	_draft_screen.hide()
	_status.text = "Pick a saved roster to continue, or start a new draft."
	for child: Node in _slot_screen.get_children():
		_slot_screen.remove_child(child)
		child.queue_free()
	for slot: int in Run.SLOT_COUNT:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_slot_screen.add_child(row)
		var label := Label.new()
		label.text = "SLOT %d  ·  %s" % [slot + 1, "Saved roster" if _slot_exists(slot) else "Empty"]
		label.custom_minimum_size = Vector2(360, 54)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		if _slot_exists(slot):
			var resume := Button.new()
			resume.text = "Continue"
			resume.pressed.connect(_continue_slot.bind(slot))
			row.add_child(resume)
		var new_run := Button.new()
		new_run.text = "New draft"
		new_run.pressed.connect(_request_new_slot.bind(slot))
		row.add_child(new_run)


func _slot_exists(slot: int) -> bool:
	var run := Run.new(null, 1)
	run.save_directory = save_directory
	return run.load_from_slot(slot) == OK


func _continue_slot(slot: int) -> void:
	var run := Run.new(null, 1)
	run.save_directory = save_directory
	var result := run.load_from_slot(slot)
	if result != OK:
		_status.text = "That campaign could not be loaded."
		return
	_slot = slot
	_run = run
	_show_checkpoint()


func _request_new_slot(slot: int) -> void:
	if _slot_exists(slot):
		_pending_overwrite = slot
		_overwrite_dialog.dialog_text = "Replace the saved roster in slot %d with a new draft?" % (slot + 1)
		_overwrite_dialog.popup_centered()
		return
	_start_new_slot(slot)


func _confirm_overwrite() -> void:
	if _pending_overwrite >= 0:
		_start_new_slot(_pending_overwrite)
	_pending_overwrite = -1


func _cancel_overwrite() -> void:
	_pending_overwrite = -1


func _start_new_slot(slot: int) -> void:
	_slot = slot
	_run = Run.new()
	_run.save_directory = save_directory
	_run.begin_draft()
	_slot_screen.hide()
	_back.hide()
	_draft_screen.show()
	_show_pick()


func _show_pick() -> void:
	if _run.draft_pick_index >= _run.draft_candidates.size():
		var result := _run.save_to_slot(_slot, true)
		if result != OK:
			_status.text = "The campaign checkpoint could not be saved (error %d)." % result
			return
		_show_checkpoint()
		return
	var pick: Dictionary = _run.draft_candidates[_run.draft_pick_index]
	var is_starter: bool = pick.get("role", "starter") == "starter"
	var position_label: String = POSITIONS[int(pick.position)] if is_starter else "Any position"
	var pick_number := _run.draft_pick_index + 1
	_pick_title.text = "%s pick %d of %d  ·  %s" % ["Starter" if is_starter else "Bench", pick_number,
		_run.draft_candidates.size(), position_label]
	var candidates: Array = pick.get("candidates", [])
	for index: int in 2:
		var candidate: Dictionary = candidates[index]
		_update_candidate_card(_candidate_buttons[index], candidate)
		_candidate_buttons[index].disabled = false
	_status.text = "Choose one player."


func _show_checkpoint() -> void:
	_slot_screen.hide()
	_back.hide()
	_draft_screen.show()
	_pick_title.text = "Pre-match checkpoint saved  ·  Slot %d" % (_slot + 1)
	_candidate_scroll.hide()
	for button: Button in _candidate_buttons:
		button.disabled = true
	_status.text = "Your full roster, appearances, and seed are saved. Continue will reload this checkpoint."
	campaign_ready.emit(_run)


func _choose(candidate_index: int) -> void:
	var result := _run.choose_draft_candidate(candidate_index)
	if result != OK:
		_status.text = "That player could not be added to the roster."
		return
	_show_pick()


func _cancel_draft() -> void:
	_run = null
	_slot = -1
	_show_slots()


func _build_candidate_card(button: Button) -> void:
	var margins := MarginContainer.new()
	margins.name = "CardMargins"
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margins)
	for side: String in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 2)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.add_theme_constant_override("separation", 3)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margins.add_child(content)
	for child: String in ["PlayerName", "Details", "Ability", "Overall", "Look"]:
		var label := Label.new()
		label.name = child
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		content.add_child(label)
	var player_name_label: Label = content.get_node("PlayerName")
	player_name_label.add_theme_font_size_override("font_size", 21)
	var overall_label: Label = content.get_node("Overall")
	overall_label.add_theme_font_size_override("font_size", 17)
	overall_label.add_theme_color_override("font_color", ACCENT)
	var grid := GridContainer.new()
	grid.name = "StatGrid"
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(grid)
	for group: Array in STAT_GROUPS:
		var group_label := Label.new()
		group_label.custom_minimum_size.x = 160
		group_label.clip_text = true
		group_label.add_theme_color_override("font_color", INK)
		group_label.add_theme_font_size_override("font_size", 12)
		group_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(group_label)
		group_label = Label.new()
		group_label.custom_minimum_size.x = 160
		group_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		group_label.add_theme_font_size_override("font_size", 12)
		group_label.add_theme_color_override("font_color", MUTED)
		group_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(group_label)
	_candidate_card_parts.append({"name": player_name_label, "details": content.get_node("Details"),
		"ability": content.get_node("Ability"), "overall": overall_label,
		"look": content.get_node("Look"), "grid": grid})


func _update_candidate_card(button: Button, candidate: Dictionary) -> void:
	var position := int(candidate.get("position", 0))
	var stats: Dictionary = candidate.get("stats", {})
	var parts: Dictionary = _candidate_card_parts[_candidate_buttons.find(button)]
	var overall := 0
	for value: Variant in stats.values():
		overall += int(value)
	(parts.name as Label).text = str(candidate.get("display_name", "Player"))
	(parts.details as Label).text = "Position  %s" % POSITIONS[position]
	(parts.ability as Label).text = "Ability  %s" % ABILITIES[position]
	var look: Dictionary = candidate.get("appearance", {})
	(parts.look as Label).text = "Look  %s / %s / %s" % [look.get("skin", ""),
		look.get("hair", ""), look.get("shoes", "")]
	# Overall is the rounded arithmetic mean of these 18 displayed 0–99 attributes.
	(parts.overall as Label).text = "OVERALL  %d" % roundi(float(overall) / STAT_LABELS.size())
	var grid: GridContainer = parts.grid
	for group_index: int in STAT_GROUPS.size():
		var group: Array = STAT_GROUPS[group_index]
		var values := PackedStringArray()
		for stat_index: int in group[1]:
			values.append("%s %d" % [STAT_SHORT_LABELS[stat_index], int(stats.get(str(stat_index), 50))])
		grid.get_child(group_index * 2).text = str(group[0])
		grid.get_child(group_index * 2 + 1).text = " · ".join(values)


func _make_theme() -> Theme:
	var ui_theme := Theme.new()
	ui_theme.default_font_size = 18
	ui_theme.set_color("font_color", "Label", INK)
	for type: String in ["Button"]:
		ui_theme.set_color("font_color", type, INK)
		ui_theme.set_color("font_hover_color", type, BG)
		ui_theme.set_color("font_pressed_color", type, BG)
		ui_theme.set_stylebox("normal", type, _box(PANEL, LINE))
		ui_theme.set_stylebox("hover", type, _box(ACCENT, ACCENT))
		ui_theme.set_stylebox("pressed", type, _box(ACCENT.darkened(0.1), ACCENT))
		ui_theme.set_stylebox("focus", type, _box(Color.TRANSPARENT, INK))
	return ui_theme


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style
