extends Control

const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")

signal campaign_ready(run: CampaignRun)
signal back_requested

const Run := preload("res://scripts/campaign_run.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")
const FrameArt := preload("res://scripts/presentation/frame_art.gd")
const IconArt := preload("res://scripts/presentation/icon_art.gd")
# Four 56px tiles, ordered normal, hover, pressed and keyboard focus.
const CARD_FRAME_SIZE := Vector2i(56, 56)
const CARD_FRAME_GUTTER := 8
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
	"Ball speed", "Interior", "Perimeter", "Steal", "Block", "Off. reb.", "Def. reb.",
	"Speed", "Strength", "Vertical", "Stamina", "Aggression"]

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

class _Headshot extends Control:
	const Sprite := preload("res://scripts/presentation/player_sprite.gd")
	const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
	var sprite := Sprite.new()
	var frame := FrameArt.load_texture("draft_portrait", Vector2i(50, 50))

	func configure(appearances) -> void:
		sprite.configure(appearances, 0, PlayerArt.HOME_KIT)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		if not FrameArt.draw_portrait(self, frame, center.floor()):
			var portrait := Rect2(center - Vector2(24, 24), Vector2(48, 48))
			draw_rect(portrait, PlaybookTheme.PAPER, true)
			draw_rect(portrait, PlaybookTheme.INK, false, 2.0)
		sprite.draw_headshot(self, center, 2.5)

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
var _checkpoint_title: Label
var _candidate_scroll: ScrollContainer
var _candidate_buttons: Array[Button] = []
var _candidate_columns: Array[VBoxContainer] = []
var _candidate_card_parts: Array[Dictionary] = []
var _overwrite_dimmer: ColorRect
var _overwrite_warning: Label
var _overwrite_cancel: Button
var _overwrite_focus: Control
var _button_state_feedback: ButtonStateFeedback


@onready var _icon_sheet := IconArt.load_texture()


func _ready() -> void:
	anchors_preset = Control.PRESET_FULL_RECT
	theme = _make_theme()
	_build_screens()
	_show_slots()
	_button_state_feedback = ButtonStateFeedbackScript.new()
	_button_state_feedback.name = "ButtonStateFeedback"
	add_child(_button_state_feedback)
	_configure_button_states()
	_build_overwrite_overlay()
	var tint := PlaybookTheme.add_menu_tint(_arena_backdrop)
	_overwrite_dimmer.visibility_changed.connect(func() -> void:
		tint.visible = not _overwrite_dimmer.visible)


func _input(event: InputEvent) -> void:
	if _pending_overwrite >= 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_overwrite()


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
	_campaign_heading.add_theme_font_size_override("font_size", 15)
	_campaign_heading.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	root.add_child(_campaign_heading)
	_screen_title = Label.new()
	_screen_title.text = "Choose your roster"
	_screen_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_title.add_theme_font_size_override("font_size", 34)
	root.add_child(_screen_title)
	_slot_screen = VBoxContainer.new()
	_slot_screen.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_slot_screen.add_theme_constant_override("separation", 12)
	root.add_child(_slot_screen)
	_build_slots_backdrop()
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
	_checkpoint_title = Label.new()
	_checkpoint_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_checkpoint_title.add_theme_font_size_override("font_size", 24)
	_checkpoint_title.hide()
	_draft_screen.add_child(_checkpoint_title)
	_candidate_scroll = ScrollContainer.new()
	_candidate_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_candidate_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_candidate_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_draft_screen.add_child(_candidate_scroll)
	var candidates := HBoxContainer.new()
	candidates.alignment = BoxContainer.ALIGNMENT_CENTER
	candidates.add_theme_constant_override("separation", 12)
	candidates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_candidate_scroll.add_child(candidates)
	for index: int in 3:
		var card := VBoxContainer.new()
		# Q13: two candidates side by side. The columns keep their
		# designed 260px card width instead of stretching across the arena,
		# and the centered row leaves the arena visible on both sides. The
		# third column only shows for the Developer coach's three-candidate pick.
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		candidates.add_child(card)
		_candidate_columns.append(card)
		var button := Button.new()
		button.custom_minimum_size = Vector2(248, 280)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose.bind(index))
		_build_candidate_card(button)
		card.add_child(button)
		var stats_panel := PanelContainer.new()
		stats_panel.name = "AttributeBox"
		var stats_style := _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK)
		stats_style.content_margin_left = 4.0
		stats_style.content_margin_right = 4.0
		stats_style.content_margin_top = 4.0
		stats_style.content_margin_bottom = 4.0
		var stats_frame := FrameArt.load_texture("draft_stats", CARD_FRAME_SIZE)
		stats_panel.add_theme_stylebox_override("panel", FrameArt.panel(stats_frame, stats_style, CARD_FRAME_GUTTER))
		stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(stats_panel)
		var stats_margins := MarginContainer.new()
		for side: String in ["left", "right", "top", "bottom"]:
			stats_margins.add_theme_constant_override("margin_" + side, 5)
		stats_panel.add_child(stats_margins)
		var stats_content := VBoxContainer.new()
		stats_content.name = "AttributeContent"
		stats_margins.add_child(stats_content)
		var parts: Dictionary = _candidate_card_parts[index]
		parts["attribute_content"] = stats_content
		_candidate_card_parts[index] = parts
		var grid: GridContainer = parts.grid
		stats_content.add_child(grid)
		_candidate_buttons.append(button)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", PlaybookTheme.PAPER)
	root.add_child(_status)


func _build_overwrite_overlay() -> void:
	_overwrite_dimmer = ColorRect.new()
	_overwrite_dimmer.name = "OverwriteDimmer"
	_overwrite_dimmer.color = PlaybookTheme.BACKDROP
	_overwrite_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_overwrite_dimmer.gui_input.connect(_on_overwrite_dimmer_input)
	_overwrite_dimmer.hide()
	add_child(_overwrite_dimmer)
	_overwrite_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overwrite_dimmer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.name = "OverwritePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_box(0.0, 0.0))
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	panel.add_child(content)

	var title := Label.new()
	title.name = "Title"
	title.text = "Replace campaign slot?"
	title.custom_minimum_size.y = 62
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	title.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	content.add_child(title)

	var divider := ColorRect.new()
	divider.name = "Divider"
	divider.color = PlaybookTheme.PANEL_EDGE
	divider.custom_minimum_size.y = PlaybookTheme.OUTLINE_MEDIUM
	content.add_child(divider)

	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 42)
	margins.add_theme_constant_override("margin_right", 42)
	margins.add_theme_constant_override("margin_top", 18)
	margins.add_theme_constant_override("margin_bottom", 22)
	content.add_child(margins)

	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 16)
	margins.add_child(details)

	_overwrite_warning = Label.new()
	_overwrite_warning.name = "Warning"
	_overwrite_warning.custom_minimum_size.x = 365
	_overwrite_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overwrite_warning.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_overwrite_warning.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	details.add_child(_overwrite_warning)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	details.add_child(actions)

	_overwrite_cancel = Button.new()
	_overwrite_cancel.name = "Cancel"
	_overwrite_cancel.text = "Back"
	_overwrite_cancel.custom_minimum_size = Vector2(110, 40)
	_overwrite_cancel.pressed.connect(_cancel_overwrite)
	actions.add_child(_overwrite_cancel)

	var replace := Button.new()
	replace.name = "Replace"
	replace.text = "Replace run"
	replace.custom_minimum_size = Vector2(130, 40)
	replace.pressed.connect(_confirm_overwrite)
	actions.add_child(replace)

	_configure_overwrite_action(_overwrite_cancel, replace, false)
	_configure_overwrite_action(replace, _overwrite_cancel, true)


func _configure_overwrite_action(button: Button, other: Button, primary: bool) -> void:
	PlaybookTheme.style_dark_modal_button(button, primary)
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.09)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.13)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var other_path := button.get_path_to(other)
	button.focus_next = other_path
	button.focus_previous = other_path
	button.focus_neighbor_left = other_path
	button.focus_neighbor_right = other_path
	button.focus_neighbor_top = NodePath(".")
	button.focus_neighbor_bottom = NodePath(".")


func _on_overwrite_dimmer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_overwrite_dimmer.accept_event()
		_cancel_overwrite()


func _build_slots_backdrop() -> void:
	var concourse := TextureRect.new()
	concourse.name = "SlotConcourse"
	concourse.texture = OptionalSpriteSheet.load_texture(
		"res://assets/sprites/backdrops/concourse.png", Vector2i(1152, 648))
	concourse.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	concourse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_backdrop.add_child(concourse)
	concourse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot_screen.visibility_changed.connect(func() -> void:
		concourse.visible = _slot_screen.visible)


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
	_configure_button_states()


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
	if _pending_overwrite >= 0:
		return
	if _slot_exists(slot):
		_pending_overwrite = slot
		_overwrite_focus = get_viewport().gui_get_focus_owner()
		var slot_number := slot + 1
		_overwrite_warning.text = (
			"This replaces the saved run in Slot %d. All progress made in Slot %d will be lost."
			% [slot_number, slot_number])
		_overwrite_dimmer.show()
		_overwrite_cancel.grab_focus()
		return
	_start_new_slot(slot)


func _confirm_overwrite() -> void:
	if _pending_overwrite < 0:
		return
	var slot := _pending_overwrite
	_pending_overwrite = -1
	_overwrite_focus = null
	_overwrite_dimmer.hide()
	_start_new_slot(slot)


func _cancel_overwrite() -> void:
	_pending_overwrite = -1
	_overwrite_dimmer.hide()
	if is_instance_valid(_overwrite_focus) and _overwrite_focus.is_visible_in_tree():
		_overwrite_focus.grab_focus()
	_overwrite_focus = null


func _start_new_slot(slot: int) -> void:
	_slot = slot
	_run = Run.new()
	_run.save_directory = save_directory
	_show_coach_pick()


func _show_coach_pick() -> void:
	_arena_backdrop.backdrop_scene = ArenaBackdrop.Scene.FILM_ROOM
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
	title.add_theme_font_size_override("font_size", 34)
	_coach_screen.add_child(title)
	var intro := Label.new()
	intro.text = "Pick one system-level edge for the whole run."
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coach_screen.add_child(intro)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 12)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_coach_screen.add_child(cards)
	for coach: Dictionary in Coaches.offers(_run.seed):
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 248.0
		var coach_frame := FrameArt.load_texture("coach_card", CARD_FRAME_SIZE)
		card.add_theme_stylebox_override("panel", FrameArt.panel(coach_frame,
			_card_box(PlaybookTheme.PAPER, PlaybookTheme.INK), CARD_FRAME_GUTTER))
		cards.add_child(card)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 5)
		card.add_child(details)
		var name_label := Label.new()
		name_label.text = coach.name
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
		name_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		details.add_child(name_label)
		var effect_label := Label.new()
		effect_label.text = coach.effect
		effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
		effect_label.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
		details.add_child(effect_label)
		var description_label := Label.new()
		description_label.text = coach.description
		description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		description_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		details.add_child(description_label)
		var portrait := TextureRect.new()
		portrait.name = "CoachPortrait"
		portrait.texture = FrameArt.load_texture("coaches/%s" % coach.id)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.custom_minimum_size.y = 64.0
		details.add_child(portrait)
		var button := Button.new()
		button.name = "ChooseCoach"
		button.text = "Choose Coach"
		_style_accent_button(button)
		button.pressed.connect(_choose_coach.bind(str(coach.id)))
		details.add_child(button)
	_configure_button_states()


func _choose_coach(selected_id: String) -> void:
	if not Coaches.has_id(selected_id) or _run == null:
		return
	_run.coach_id = selected_id
	_coach_screen.hide()
	_run.begin_new_campaign()
	_checkpoint_title.hide()
	_candidate_scroll.show()
	_arena_backdrop.backdrop_scene = ArenaBackdrop.Scene.DRAFT_STAGE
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
	var candidates: Array = pick.get("candidates", [])
	for index: int in _candidate_buttons.size():
		var available := index < candidates.size()
		_candidate_columns[index].visible = available
		if not available:
			continue
		var candidate: Dictionary = candidates[index]
		_update_candidate_card(_candidate_buttons[index], candidate)
		_candidate_buttons[index].disabled = false
	_status.text = ""


func _show_checkpoint() -> void:
	_slot_screen.hide()
	_back.hide()
	_campaign_heading.hide()
	_screen_title.hide()
	_draft_screen.show()
	_checkpoint_title.text = "Pre-match checkpoint saved  ·  Slot %d" % (_slot + 1)
	_checkpoint_title.show()
	_candidate_scroll.hide()
	for button: Button in _candidate_buttons:
		button.disabled = true
	_status.text = "Your full roster, appearances, and seed are saved. Continue will reload this checkpoint."
	_configure_button_states()
	campaign_ready.emit(_run)


func _configure_button_states() -> void:
	if _button_state_feedback == null:
		return
	_button_state_feedback.configure_tree(_slot_screen)
	_button_state_feedback.configure_tree(_coach_screen)
	_button_state_feedback.configure_tree(_draft_screen)
	_button_state_feedback.configure_buttons([_back])


func _choose(candidate_index: int) -> void:
	get_viewport().call_deferred("gui_release_focus")
	var result := _run.choose_draft_candidate(candidate_index)
	if result != OK:
		_status.text = "That player could not be added to the roster."
		return
	_show_pick()


## Abandon the in-progress draft and return to the slot screen. No UI
## button wires to this anymore (Cancel was removed Dec 3); it stays as the
## draft screen's reset path, covered by test_home_settings.
func _cancel_draft() -> void:
	_arena_backdrop.backdrop_scene = ArenaBackdrop.Scene.ARENA
	_run = null
	_slot = -1
	_show_slots()


func _build_candidate_card(button: Button) -> void:
	_style_card_button(button)
	var frames := FrameArt.load_texture("draft_candidate", Vector2i(4 * CARD_FRAME_SIZE.x, CARD_FRAME_SIZE.y))
	if frames != null:
		var states := ["normal", "hover", "pressed", "focus"]
		for index: int in states.size():
			var tile := AtlasTexture.new()
			tile.atlas = frames
			tile.region = Rect2(Vector2(index * CARD_FRAME_SIZE.x, 0), CARD_FRAME_SIZE)
			tile.filter_clip = true
			var state: String = states[index]
			var fallback := button.get_theme_stylebox(state) as StyleBoxFlat
			button.add_theme_stylebox_override(state, FrameArt.panel(tile, fallback, CARD_FRAME_GUTTER))
	var margins := MarginContainer.new()
	margins.name = "CardMargins"
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margins)
	for side: String in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 7)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.add_theme_constant_override("separation", 3)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margins.add_child(content)
	var headshot := _Headshot.new()
	headshot.name = "Headshot"
	headshot.custom_minimum_size = Vector2(48, 48)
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
	player_name_label.add_theme_font_size_override("font_size", 21)
	overall_label.add_theme_font_size_override("font_size", 17)
	overall_label.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	var details_row := HBoxContainer.new()
	details_row.name = "DetailsRow"
	details_row.add_theme_constant_override("separation", 12)
	details_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(details_row)
	var details_label := Label.new()
	details_label.name = "Details"
	details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	details_row.add_child(details_label)
	var trait_label := Label.new()
	trait_label.name = "Trait"
	trait_label.custom_minimum_size.y = 56
	trait_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trait_label.add_theme_font_size_override("font_size", 16)
	trait_label.add_theme_color_override("font_color", PlaybookTheme.INK)
	trait_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(trait_label)
	var specials_label := Label.new()
	specials_label.name = "Specials"
	specials_label.custom_minimum_size.y = 40
	specials_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	specials_label.add_theme_font_size_override("font_size", 15)
	specials_label.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
	specials_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(specials_label)
	var skills_box := VBoxContainer.new()
	skills_box.name = "Skills"
	skills_box.custom_minimum_size.y = 32
	skills_box.add_theme_constant_override("separation", 0)
	skills_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(skills_box)
	var grid := GridContainer.new()
	grid.name = "StatGrid"
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stat_labels: Array[Label] = []
	for stat_index: int in STAT_LABELS.size():
		var stat_label := Label.new()
		stat_label.name = "Stat_%d" % stat_index
		stat_label.add_theme_font_size_override("font_size", 16)
		stat_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		stat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(stat_label)
		stat_labels.append(stat_label)
	_candidate_card_parts.append({"name": player_name_label, "details": details_label,
		"trait": trait_label, "specials": specials_label, "overall": overall_label,
		"headshot": headshot, "skills": skills_box, "grid": grid, "stats": stat_labels})


func _update_candidate_card(button: Button, candidate: Dictionary) -> void:
	var position := int(candidate.get("position", 0))
	var stats: Dictionary = candidate.get("stats", {})
	var parts: Dictionary = _candidate_card_parts[_candidate_buttons.find(button)]
	var overall := 0
	for stat_index: int in STAT_LABELS.size():
		overall += int(stats.get(str(stat_index), PlayerStats.NEUTRAL))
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
		var skill_row := HBoxContainer.new()
		skill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_row.add_child(IconArt.skill_mark(_icon_sheet, skill, PlaybookTheme.INK, false))
		var skill_label := Label.new()
		skill_label.text = skill.display_name()
		skill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skill_label.add_theme_font_size_override("font_size", 13)
		skill_label.add_theme_color_override("font_color", PlaybookTheme.INK)
		skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_row.add_child(skill_label)
		skills_box.add_child(skill_row)
	# Overall is the rounded arithmetic mean of all displayed 0–99 attributes.
	(parts.overall as Label).text = "OVERALL  %d" % roundi(float(overall) / STAT_LABELS.size())
	var stat_labels: Array = parts.stats
	for stat_index: int in STAT_LABELS.size():
		stat_labels[stat_index].text = "%s %d" % [STAT_SHORT_LABELS[stat_index], int(stats.get(str(stat_index), 50))]
	(parts.grid as GridContainer).show()
	(parts.skills as VBoxContainer).visible = not skill_data.is_empty()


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
