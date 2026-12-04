extends Control

signal campaign_ready(run: CampaignRun)
signal back_requested

const Run := preload("res://scripts/campaign_run.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const POSITIONS := ["PG", "SG", "SF", "PF", "C"]
const ABILITIES := ["Floor General", "Sharpshooter", "Lockdown", "Glass Cleaner", "Rim Protector"]
const STAT_LABELS := ["Close shot", "Driving layup", "Mid range", "Three point", "Free throw",
	"Pass accuracy", "Ball handle", "Speed with ball", "Interior defense", "Perimeter defense",
	"Steal", "Block", "Offensive rebound", "Defensive rebound", "Speed", "Strength", "Vertical", "Stamina", "Aggression"]
const STAT_GROUPS := [
	["Shooting", [0, 1, 2, 3, 4]], ["Playmaking", [5, 6, 7]],
	["Defense", [8, 9, 10, 11, 18]], ["Rebounding", [12, 13]],
	["Athleticism", [14, 15, 16]], ["Stamina", [17]],
]
const STAT_SHORT_LABELS := ["Close", "Layup", "Mid", "3PT", "FT", "Pass", "Handle",
	"Speed w/ball", "Interior", "Perimeter", "Steal", "Block", "Off. reb.", "Def. reb.",
	"Speed", "Strength", "Vertical", "Stamina", "Aggression"]

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

class _Headshot extends Control:
	const Sprite := preload("res://scripts/presentation/player_sprite.gd")
	const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
	var sprite := Sprite.new()

	func configure(appearances) -> void:
		sprite.configure(appearances, 0, PlayerArt.HOME_KIT)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var portrait := Rect2(center - Vector2(36, 36), Vector2(72, 72))
		draw_rect(portrait, PlaybookTheme.PAPER, true)
		draw_rect(portrait, PlaybookTheme.INK, false, 2.0)
		sprite.draw_headshot(self, center, 3.5)

var _run: CampaignRun
var _slot := -1
var _pending_overwrite := -1
var save_directory := Run.SAVE_DIRECTORY
var _arena_backdrop: ArenaBackdrop
var _slot_screen: VBoxContainer
var _coach_screen: VBoxContainer
var _draft_screen: VBoxContainer
var _status: Label
var _back: Button
var _campaign_heading: Label
var _screen_title: Label
var _pick_title: Label
var _candidate_scroll: ScrollContainer
var _candidate_buttons: Array[Button] = []
var _candidate_card_parts: Array[Dictionary] = []
var _candidate_stats_toggles: Array[Button] = []
var _overwrite_dialog: ConfirmationDialog
var _stats_popup: PopupPanel
var _stats_heading: Label
var _stats_scroll: ScrollContainer
var _stats_list: VBoxContainer
var _stats_grids: Array[GridContainer] = []
var _stats_origin_toggle: Button
var _stats_close_button: Button


func _ready() -> void:
	PlaybookTheme.apply_default_font()
	anchors_preset = Control.PRESET_FULL_RECT
	theme = _make_theme()
	_build_screens()
	_show_slots()


func _build_screens() -> void:
	_arena_backdrop = ArenaBackdrop.new()
	add_child(_arena_backdrop)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 56)
	margins.add_theme_constant_override("margin_top", 32)
	margins.add_theme_constant_override("margin_right", 56)
	margins.add_theme_constant_override("margin_bottom", 32)
	add_child(margins)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	margins.add_child(root)
	_campaign_heading = Label.new()
	_campaign_heading.text = "CAMPAIGN"
	_campaign_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_campaign_heading.add_theme_font_size_override("font_size", 21)
	_campaign_heading.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	root.add_child(_campaign_heading)
	_screen_title = Label.new()
	_screen_title.text = "Choose your roster"
	_screen_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_title.add_theme_font_size_override("font_size", 48)
	root.add_child(_screen_title)
	_slot_screen = VBoxContainer.new()
	_slot_screen.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_slot_screen.add_theme_constant_override("separation", 12)
	root.add_child(_slot_screen)
	_coach_screen = VBoxContainer.new()
	_coach_screen.add_theme_constant_override("separation", 12)
	_coach_screen.visible = false
	root.add_child(_coach_screen)
	_back = Button.new()
	_back.text = "Back"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(func() -> void: back_requested.emit())
	_style_card_button(_back)
	root.add_child(_back)
	_draft_screen = VBoxContainer.new()
	_draft_screen.add_theme_constant_override("separation", 12)
	_draft_screen.visible = false
	root.add_child(_draft_screen)
	_pick_title = Label.new()
	_pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pick_title.add_theme_font_size_override("font_size", 34)
	_draft_screen.add_child(_pick_title)
	_candidate_scroll = ScrollContainer.new()
	_candidate_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_candidate_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_candidate_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_draft_screen.add_child(_candidate_scroll)
	_build_stats_popup()
	var candidates := HBoxContainer.new()
	candidates.alignment = BoxContainer.ALIGNMENT_CENTER
	candidates.add_theme_constant_override("separation", 18)
	candidates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_candidate_scroll.add_child(candidates)
	for index: int in 3:
		var card := VBoxContainer.new()
		# Q13: two candidates side by side. The columns keep their
		# designed 260px card width instead of stretching across the arena,
		# and the centered row leaves the arena visible on both sides. The
		# third column only shows for the Developer coach's three-candidate pick.
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		candidates.add_child(card)
		var button := Button.new()
		button.custom_minimum_size = Vector2(260, 285)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose.bind(index))
		_build_candidate_card(button)
		card.add_child(button)
		var stats_toggle := Button.new()
		stats_toggle.text = "Show all 19 attributes"
		stats_toggle.pressed.connect(_show_candidate_stats.bind(index))
		_style_card_button(stats_toggle)
		card.add_child(stats_toggle)
		_candidate_stats_toggles.append(stats_toggle)
		_candidate_buttons.append(button)
	# No Cancel Draft button (locked Dec 3): there is no way to cancel a
	# draft once started. Esc still returns to the home menu via home.gd.
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", PlaybookTheme.PAPER)
	root.add_child(_status)
	_overwrite_dialog = ConfirmationDialog.new()
	_overwrite_dialog.title = "Replace campaign slot?"
	_overwrite_dialog.dialog_text = "This will replace the saved roster in this slot."
	_overwrite_dialog.confirmed.connect(_confirm_overwrite)
	_overwrite_dialog.canceled.connect(_cancel_overwrite)
	add_child(_overwrite_dialog)


func _build_stats_popup() -> void:
	_stats_popup = PopupPanel.new()
	_stats_popup.exclusive = true
	_stats_popup.size = Vector2i(760, 480)
	_stats_popup.popup_hide.connect(_on_stats_popup_hidden)
	add_child(_stats_popup)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK))
	_stats_popup.add_child(panel)
	var margins := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margins)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margins.add_child(content)
	_stats_heading = Label.new()
	_stats_heading.add_theme_font_size_override("font_size", 34)
	_stats_heading.add_theme_color_override("font_color", PlaybookTheme.INK)
	content.add_child(_stats_heading)
	_stats_scroll = ScrollContainer.new()
	_stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stats_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(_stats_scroll)
	_stats_list = VBoxContainer.new()
	_stats_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_list.add_theme_constant_override("separation", 10)
	_stats_scroll.add_child(_stats_list)
	_stats_close_button = Button.new()
	_stats_close_button.text = "Close  ·  Esc"
	_stats_close_button.pressed.connect(_stats_popup.hide)
	_style_card_button(_stats_close_button)
	content.add_child(_stats_close_button)


func _unhandled_key_input(event: InputEvent) -> void:
	if _stats_popup != null and _stats_popup.visible and event is InputEventKey \
			and event.pressed and event.keycode == KEY_ESCAPE:
		_stats_popup.hide()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _stats_popup == null or not _stats_popup.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not Rect2(_stats_popup.position, _stats_popup.size).has_point(event.position):
		_stats_popup.hide()
		get_viewport().set_input_as_handled()


func _on_stats_popup_hidden() -> void:
	for grid: GridContainer in _stats_grids:
		grid.hide()
	if is_instance_valid(_stats_origin_toggle) and _stats_origin_toggle.visible:
		_stats_origin_toggle.grab_focus()


func _show_slots() -> void:
	_campaign_heading.show()
	_screen_title.show()
	_slot_screen.show()
	_coach_screen.hide()
	_back.show()
	_draft_screen.hide()
	_status.text = "Pick a saved roster to continue, or start a new draft."
	for child: Node in _slot_screen.get_children():
		_slot_screen.remove_child(child)
		child.queue_free()
	for slot: int in Run.SLOT_COUNT:
		var saved := _slot_exists(slot)
		# One card language: each slot is a cream card with ink text; the
		# primary action on the card is ember, the secondary a paper tile.
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(600, 0)
		card.add_theme_stylebox_override("panel", _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK))
		_slot_screen.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var label := Label.new()
		label.text = "SLOT %d  ·  %s" % [slot + 1, "Saved roster" if saved else "Empty"]
		label.custom_minimum_size = Vector2(360, 54)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", PlaybookTheme.INK)
		row.add_child(label)
		if saved:
			var resume := Button.new()
			resume.text = "Continue"
			_style_accent_button(resume)
			resume.pressed.connect(_continue_slot.bind(slot))
			row.add_child(resume)
		var new_run := Button.new()
		new_run.text = "New draft"
		if saved:
			_style_tile_button(new_run)
		else:
			_style_accent_button(new_run)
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
	_show_coach_pick()


func _show_coach_pick() -> void:
	_slot_screen.hide()
	_draft_screen.hide()
	_coach_screen.show()
	_back.hide()
	_campaign_heading.hide()
	_screen_title.hide()
	_status.text = ""
	for child: Node in _coach_screen.get_children():
		_coach_screen.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "Choose your coach"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	_coach_screen.add_child(title)
	var intro := Label.new()
	intro.text = "Pick one system-level edge for the whole run."
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coach_screen.add_child(intro)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 16)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_coach_screen.add_child(cards)
	var first_choice: Button
	for coach: Dictionary in Coaches.offers(_run.seed):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(260, 210)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK))
		cards.add_child(card)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 10)
		card.add_child(details)
		var name_label := Label.new()
		name_label.text = coach.name
		# 26px keeps the longest coach name ("The Old-School Grinder")
		# inside its 260px card at 960x540; 31px (FONT_TITLE) pushed the
		# card past the viewport's right edge.
		name_label.add_theme_font_size_override("font_size", 26)
		name_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		details.add_child(name_label)
		var effect_label := Label.new()
		effect_label.text = coach.effect
		effect_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
		effect_label.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
		details.add_child(effect_label)
		var description_label := Label.new()
		description_label.text = coach.description
		description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		description_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		details.add_child(description_label)
		var button := Button.new()
		button.text = "Choose Coach"
		_style_accent_button(button)
		button.pressed.connect(_choose_coach.bind(str(coach.id)))
		details.add_child(button)
		if first_choice == null:
			first_choice = button
	if first_choice != null:
		first_choice.grab_focus()


func _choose_coach(selected_id: String) -> void:
	if not Coaches.has_id(selected_id) or _run == null:
		return
	_run.coach_id = selected_id
	_coach_screen.hide()
	_run.begin_draft()
	_draft_screen.show()
	_show_pick()
	_candidate_buttons[0].grab_focus()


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
	for index: int in _candidate_buttons.size():
		var available := index < candidates.size()
		(_candidate_buttons[index].get_parent() as Control).visible = available
		_candidate_buttons[index].visible = available
		_candidate_stats_toggles[index].visible = available
		if not available:
			continue
		var candidate: Dictionary = candidates[index]
		_update_candidate_card(_candidate_buttons[index], candidate)
		_candidate_buttons[index].disabled = false
	_status.text = "Choose one player."


func _show_checkpoint() -> void:
	_slot_screen.hide()
	_back.hide()
	_campaign_heading.hide()
	_screen_title.hide()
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


## Abandon the in-progress draft and return to the slot screen. No UI
## button wires to this anymore (Cancel was removed Dec 3); it stays as the
## draft screen's reset path, covered by test_home_settings.
func _cancel_draft() -> void:
	_run = null
	_slot = -1
	_show_slots()


func _build_candidate_card(button: Button) -> void:
	_style_card_button(button)
	var margins := MarginContainer.new()
	margins.name = "CardMargins"
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margins)
	for side: String in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 5)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.add_theme_constant_override("separation", 2)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margins.add_child(content)
	var headshot := _Headshot.new()
	headshot.name = "Headshot"
	headshot.custom_minimum_size = Vector2(72, 72)
	headshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(headshot)
	var identity := HBoxContainer.new()
	identity.name = "Identity"
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(identity)
	var player_name_label := Label.new()
	player_name_label.name = "PlayerName"
	player_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_name_label.clip_text = true
	player_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_name_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	identity.add_child(player_name_label)
	var overall_label := Label.new()
	overall_label.name = "Overall"
	overall_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(overall_label)
	player_name_label.add_theme_font_size_override("font_size", 24)
	overall_label.add_theme_font_size_override("font_size", 20)
	overall_label.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	var details_row := HBoxContainer.new()
	details_row.name = "DetailsRow"
	details_row.add_theme_constant_override("separation", 12)
	details_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(details_row)
	var details_label := Label.new()
	details_label.name = "Details"
	details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details_label.add_theme_font_size_override("font_size", 15)
	details_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	details_row.add_child(details_label)
	var trait_label := Label.new()
	trait_label.name = "Trait"
	trait_label.custom_minimum_size.y = 18
	trait_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 13px keeps even the longest trait line ("Iron Man · Plays every
	# minute. Never gets tired. Never gets hot.") to two lines, so the
	# card content fits its 285px height at 960x540; 17px wrapped it to
	# three and pushed the skills off the card.
	trait_label.add_theme_font_size_override("font_size", 13)
	trait_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	trait_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(trait_label)
	var specials_label := Label.new()
	specials_label.name = "Specials"
	specials_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	specials_label.add_theme_font_size_override("font_size", 15)
	specials_label.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
	specials_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(specials_label)
	var skills_box := VBoxContainer.new()
	skills_box.name = "Skills"
	skills_box.add_theme_constant_override("separation", 0)
	skills_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(skills_box)
	var grid := GridContainer.new()
	grid.name = "StatGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.visible = false
	_stats_list.add_child(grid)
	_stats_grids.append(grid)
	var stat_labels: Array[Label] = []
	for group: Array in STAT_GROUPS:
		var category := VBoxContainer.new()
		category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		category.add_theme_constant_override("separation", 4)
		category.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var heading := Label.new()
		heading.text = str(group[0]).to_upper()
		heading.add_theme_font_size_override("font_size", 20)
		heading.add_theme_color_override("font_color", PlaybookTheme.INK)
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		category.add_child(heading)
		var values := HFlowContainer.new()
		values.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		values.add_theme_constant_override("h_separation", 12)
		values.add_theme_constant_override("v_separation", 4)
		values.mouse_filter = Control.MOUSE_FILTER_IGNORE
		category.add_child(values)
		grid.add_child(category)
		for stat_index: int in group[1]:
			var stat_label := Label.new()
			stat_label.name = "Stat_%d" % stat_index
			stat_label.add_theme_font_size_override("font_size", 18)
			stat_label.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
			stat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			values.add_child(stat_label)
			stat_labels.append(stat_label)
	_candidate_card_parts.append({"name": player_name_label, "details": details_label,
		"trait": trait_label, "specials": specials_label, "overall": overall_label,
		"headshot": headshot, "skills": skills_box, "grid": grid, "stats": stat_labels})


func _update_candidate_card(button: Button, candidate: Dictionary) -> void:
	var position := int(candidate.get("position", 0))
	var stats: Dictionary = candidate.get("stats", {})
	var parts: Dictionary = _candidate_card_parts[_candidate_buttons.find(button)]
	var overall := 0
	for value: Variant in stats.values():
		overall += int(value)
	(parts.name as Label).text = str(candidate.get("display_name", "Player"))
	(parts.details as Label).text = "%s  ·  %s" % [POSITIONS[position], ABILITIES[position]]
	var trait_ids: Array = candidate.get("traits", [])
	var trait_label := parts.trait as Label
	var specials_label := parts.specials as Label
	if not trait_ids.is_empty():
		var player_trait := TraitRules.find_trait(StringName(str(trait_ids[0])))
		if player_trait != null:
			trait_label.text = "%s  ·  %s" % [player_trait.display_name, player_trait.draft_copy]
			specials_label.text = "Specials: %s" % ", ".join(player_trait.unlocked_play_names) \
				if not player_trait.unlocked_play_names.is_empty() else ""
		else:
			trait_label.text = "No trait assigned"
			specials_label.text = ""
	else:
		trait_label.text = "No trait assigned"
		specials_label.text = ""
	var look: Dictionary = candidate.get("appearance", {})
	var appearance := Appearances.new()
	for field: String in ["skin", "hair", "hair_color", "build", "socks", "shoes"]:
		if look.has(field):
			appearance.set_id(0, field, str(look[field]))
	(parts.headshot as _Headshot).configure(appearance)
	var skills_box := parts.skills as VBoxContainer
	for child: Node in skills_box.get_children():
		skills_box.remove_child(child)
		child.queue_free()
	var skill_data: Array = candidate.get("skills", [])
	for skill_record: Variant in skill_data:
		if not skill_record is Dictionary:
			continue
		var skill := PlayerSkill.create(int(skill_record.get("id", 0)),
			bool(skill_record.get("plus", false)))
		var skill_label := Label.new()
		skill_label.text = "%s  %s" % [skill.icon(), skill.display_name()]
		skill_label.add_theme_font_size_override("font_size", 16)
		skill_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skills_box.add_child(skill_label)
	# Overall is the rounded arithmetic mean of all displayed 0–99 attributes.
	(parts.overall as Label).text = "OVERALL  %d" % roundi(float(overall) / STAT_LABELS.size())
	var stat_labels: Array = parts.stats
	var label_index := 0
	for group_index: int in STAT_GROUPS.size():
		var group: Array = STAT_GROUPS[group_index]
		for stat_index: int in group[1]:
			stat_labels[label_index].text = "%s %d" % [STAT_SHORT_LABELS[stat_index], int(stats.get(str(stat_index), 50))]
			label_index += 1
	(parts.grid as GridContainer).visible = false
	(parts.skills as VBoxContainer).visible = not skill_data.is_empty()
	_candidate_stats_toggles[_candidate_buttons.find(button)].text = "Show all 19 attributes"


func _show_candidate_stats(index: int) -> void:
	var parts: Dictionary = _candidate_card_parts[index]
	for grid_index: int in _stats_grids.size():
		_stats_grids[grid_index].visible = grid_index == index
	_stats_heading.text = "%s  ·  %s  ·  %s" % [parts.name.text, parts.details.text, parts.overall.text]
	_stats_scroll.scroll_vertical = 0
	_stats_origin_toggle = _candidate_stats_toggles[index]
	_stats_popup.popup_centered(Vector2i(760, 480))


func _make_theme() -> Theme:
	var ui_theme := Theme.new()
	ui_theme.default_font = PlaybookTheme.DISPLAY_FONT
	ui_theme.default_font_size = 18
	ui_theme.set_color("font_color", "Label", PlaybookTheme.PAPER)
	for type: String in ["Button"]:
		ui_theme.set_color("font_color", type, PlaybookTheme.PAPER)
		ui_theme.set_color("font_hover_color", type, PlaybookTheme.PAPER)
		ui_theme.set_color("font_pressed_color", type, PlaybookTheme.PAPER)
		ui_theme.set_stylebox("normal", type, _box(PlaybookTheme.ARENA_PANEL, PlaybookTheme.ARENA_LINE))
		ui_theme.set_stylebox("hover", type, _box(PlaybookTheme.ACCENT, PlaybookTheme.ACCENT))
		ui_theme.set_stylebox("pressed", type, _box(PlaybookTheme.ACCENT.darkened(0.1), PlaybookTheme.ACCENT))
		ui_theme.set_stylebox("focus", type, _box(Color.TRANSPARENT, PlaybookTheme.INK))
	return ui_theme


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(PlaybookTheme.OUTLINE_FINE)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _style_card_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK))
	button.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.PAPER.lightened(0.035), PlaybookTheme.ACCENT))
	button.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.PAPER.darkened(0.04), PlaybookTheme.ACCENT))
	button.add_theme_color_override("font_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_hover_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_pressed_color", PlaybookTheme.INK)
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT))


## Secondary action sitting ON a cream card: a slightly lighter paper tile
## with the same thick ink outline, so it reads as a button on the card.
func _style_tile_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _card_box(PlaybookTheme.PAPER_TILE, PlaybookTheme.INK))
	button.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.PAPER_TILE.lightened(0.03), PlaybookTheme.INK))
	button.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.PAPER_TILE.darkened(0.05), PlaybookTheme.INK))
	button.add_theme_color_override("font_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_hover_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_pressed_color", PlaybookTheme.INK)
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT))


## Primary action on a cream card: ember fill, ink outline, cream text.
func _style_accent_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _card_box(PlaybookTheme.ACCENT, PlaybookTheme.INK))
	button.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.ACCENT_HOVER, PlaybookTheme.INK))
	button.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.ACCENT.darkened(0.11), PlaybookTheme.INK))
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT))


func _card_box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := _box(fill, border)
	style.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	style.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	style.shadow_color = PlaybookTheme.SHADOW
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style
