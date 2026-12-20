extends GutTest
## Draft screen polish (#163): the screen sits in the arena scene, follows
## the one card language, shows two candidates side by side (Q13), has no
## Cancel Draft button, and completing the draft emits campaign_ready so the
## flow continues to the bracket (Q14). Card contents themselves belong to
## #116 / #193 and are not asserted here.

const Run := preload("res://scripts/campaign_run.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const Skill := preload("res://scripts/player_skill.gd")
const DraftScreen := preload("res://scenes/campaign_draft.tscn")

var _save_directory := ""
var _campaign_ready_count := 0


func before_each() -> void:
	_save_directory = "user://gut_draft_polish_%d" % Time.get_ticks_usec()
	_campaign_ready_count = 0


func after_each() -> void:
	for slot: int in Run.SLOT_COUNT:
		var path := ProjectSettings.globalize_path("%s/slot_%d.json" % [_save_directory, slot + 1])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var directory := ProjectSettings.globalize_path(_save_directory)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)


func test_draft_screen_sits_in_arena_scene_not_a_void() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var draft = DraftScreen.instantiate()
		draft.save_directory = _save_directory
		viewport.add_child(draft)
		await wait_process_frames(3)
		var backdrop: ArenaBackdrop = draft._arena_backdrop
		assert_not_null(backdrop, "Draft screen builds an arena backdrop")
		assert_true(backdrop is ArenaBackdrop, "Backdrop is the shared ArenaBackdrop")
		assert_eq(draft.get_child(0), backdrop, "Backdrop is the first child, behind the content")
		assert_eq(backdrop.mouse_filter, Control.MOUSE_FILTER_IGNORE,
			"Backdrop never eats clicks meant for the screen")
		assert_eq(backdrop.get_global_rect(), Rect2(Vector2.ZERO, viewport_size),
			"Backdrop covers the whole screen at %s" % viewport_size)
		var tint := backdrop.get_node("MenuTint") as ColorRect
		assert_eq(_find_nodes(draft, "ColorRect"), [tint], "One translucent tint over the artwork")
		assert_eq(tint.color, PlaybookTheme.BACKDROP)
		assert_eq(tint.get_global_rect(), backdrop.get_global_rect())
		assert_eq(tint.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_gt(tint.get_index(), backdrop.get_node("SlotConcourse").get_index())
		draft._overwrite_dimmer.show()
		assert_false(tint.visible, "Overwrite supplies its own tint")
		draft._overwrite_dimmer.hide()
		assert_true(tint.visible)
		draft._request_new_slot(0)
		assert_true(tint.is_visible_in_tree(), "Coach selection keeps the same tint")


func test_draft_screen_has_no_cancel_button() -> void:
	var draft = DraftScreen.instantiate()
	draft.save_directory = _save_directory
	add_child_autofree(draft)
	await wait_process_frames(2)
	assert_true(_find_buttons(draft, "Cancel").is_empty(),
		"No Cancel button on the slot screen")
	assert_true(_find_buttons(draft, "Cancel draft").is_empty(),
		"No Cancel Draft button anywhere on the draft screen")
	var back := _find_buttons(draft, "Back")
	assert_eq(back.size(), 1, "The Back button out of the draft flow stays")
	var back_box := back[0].get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(back_box.bg_color, PlaybookTheme.PAPER, "Back follows the card language")
	assert_eq(back_box.border_width_left, PlaybookTheme.OUTLINE_THICK,
		"Back has the thick ink outline")
	draft._start_new_slot(0)
	await wait_process_frames(2)
	assert_true(_find_buttons(draft, "Cancel").is_empty(),
		"No Cancel button on the coach screen: a draft cannot be cancelled once started")
	draft._choose_coach(str(Coaches.offers(draft._run.seed)[0].id))
	await wait_process_frames(2)
	assert_true(_find_buttons(draft, "Cancel").is_empty(),
		"No Cancel button on the pick screen")
	assert_true(_find_buttons(draft, "Cancel draft").is_empty(),
		"No Cancel Draft button on the pick screen")


func test_draft_presents_two_candidates_side_by_side() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var draft = DraftScreen.instantiate()
		draft.save_directory = _save_directory
		viewport.add_child(draft)
		draft._start_new_slot(0)
		# A non-Developer coach offers exactly two candidates per pick (Q13).
		draft._choose_coach(Coaches.MATH_GUY)
		await wait_process_frames(3)
		var columns := _visible_candidate_columns(draft)
		assert_eq(columns.size(), 2, "Two candidates at a time at %s" % viewport_size)
		var first: Rect2 = columns[0].get_global_rect()
		var second: Rect2 = columns[1].get_global_rect()
		assert_almost_eq(first.position.y, second.position.y, 1.0,
			"The two cards share one row at %s" % viewport_size)
		assert_false(first.intersects(second), "The two cards do not overlap")
		assert_true(first.position.x < second.position.x, "Cards read left to right")
		assert_almost_eq(first.merge(second).get_center().x, viewport_size.x * 0.5, 1.0,
			"The two-card row is centered at %s" % viewport_size)
		for column: Control in columns:
			assert_lte(column.get_global_rect().size.x, 361.0,
				"Cards keep their designed width instead of stretching across the arena")
			assert_true(viewport.get_visible_rect().encloses(column.get_global_rect()),
				"Each card fits at %s" % viewport_size)


func test_developer_coach_third_candidate_still_fits_side_by_side() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	add_child_autofree(viewport)
	var draft = DraftScreen.instantiate()
	draft.save_directory = _save_directory
	viewport.add_child(draft)
	draft._start_new_slot(0)
	draft._choose_coach(Coaches.DEVELOPER)
	await wait_process_frames(3)
	var columns := _visible_candidate_columns(draft)
	assert_eq(columns.size(), 3, "The Developer coach still offers three candidates")
	for column: Control in columns:
		assert_true(viewport.get_visible_rect().encloses(column.get_global_rect()),
			"All three cards fit at 960x540")


func test_player_cards_keep_equal_bounds_with_optional_content() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		for coach_id: String in [Coaches.MATH_GUY, Coaches.DEVELOPER]:
			var viewport := SubViewport.new()
			viewport.size = viewport_size
			add_child_autofree(viewport)
			var draft = DraftScreen.instantiate()
			draft.save_directory = _save_directory
			viewport.add_child(draft)
			draft._start_new_slot(0)
			draft._choose_coach(coach_id)
			var candidates: Array = draft._run.draft_candidates[0].candidates
			candidates[0].traits = []
			candidates[0].skills = []
			candidates[1].traits = ["iron_man"]
			candidates[1].skills = [
				{"id": Skill.SkillId.SNIPER, "plus": true},
				{"id": Skill.SkillId.RELOCATOR, "plus": false},
			]
			draft._show_pick()
			await wait_process_frames(3)
			var columns := _visible_candidate_columns(draft)
			assert_eq(columns.size(), 2 if coach_id == Coaches.MATH_GUY else 3)
			var expected_size: Vector2 = columns[0].get_global_rect().size
			var expected_button_height: float = _candidate_button(columns[0]).size.y
			for index: int in columns.size():
				var column := columns[index] as Control
				assert_eq(column.get_global_rect().size, expected_size,
					"Every candidate column has equal bounds at %s" % viewport_size)
				var button := _candidate_button(column)
				assert_eq(button.size.y, expected_button_height,
					"Optional content does not resize the player card at %s" % viewport_size)
				var parts: Dictionary = draft._candidate_card_parts[index]
				assert_true(button.get_global_rect().encloses(parts.trait.get_global_rect()),
					"Trait copy stays inside its reserved row")
				assert_true(button.get_global_rect().encloses(parts.specials.get_global_rect()),
					"Specials stay inside their reserved row")
				assert_true(button.get_global_rect().encloses(parts.skills.get_global_rect()),
					"Skills stay inside their reserved row")


func _candidate_button(column: Control) -> Button:
	return column.get_child(0) as Button

func test_slot_rows_follow_one_card_language() -> void:
	var draft = DraftScreen.instantiate()
	draft.save_directory = _save_directory
	add_child_autofree(draft)
	await wait_process_frames(2)
	assert_eq(draft._slot_screen.get_child_count(), Run.SLOT_COUNT)
	for card: PanelContainer in draft._slot_screen.get_children():
		var box := card.get_theme_stylebox("panel") as StyleBoxFlat
		assert_eq(box.bg_color, PlaybookTheme.PAPER, "Slot rows are cream paper")
		assert_eq(box.border_width_left, PlaybookTheme.OUTLINE_THICK,
			"Slot rows have the thick ink outline")
		assert_eq(box.border_width_top, PlaybookTheme.OUTLINE_THICK,
			"Slot rows have the thick ink outline on every side")
		var row := card.get_child(0) as HBoxContainer
		var label := row.get_child(0) as Label
		assert_eq(label.get_theme_color("font_color"), PlaybookTheme.INK,
			"Slot text is ink on paper")
		for button: Button in _find_buttons(card, ""):
			var button_box := button.get_theme_stylebox("normal") as StyleBoxFlat
			assert_eq(button_box.border_width_left, PlaybookTheme.OUTLINE_THICK,
				"Slot buttons have the thick ink outline")
			assert_true(button_box.bg_color == PlaybookTheme.ACCENT \
				or button_box.bg_color == PlaybookTheme.PAPER_TILE,
				"Slot buttons are ember (primary) or a paper tile (secondary)")


func test_draft_completion_emits_campaign_ready_for_bracket() -> void:
	var draft = DraftScreen.instantiate()
	draft.save_directory = _save_directory
	add_child_autofree(draft)
	draft.campaign_ready.connect(_on_campaign_ready)
	draft._start_new_slot(0)
	draft._choose_coach(Coaches.MATH_GUY)
	for _pick: int in draft._run.draft_candidates.size():
		draft._choose(0)
	assert_eq(_campaign_ready_count, 1,
		"Finishing the draft emits campaign_ready once, so home shows the bracket (Q14)")
	assert_true(FileAccess.file_exists(ProjectSettings.globalize_path(
		"%s/slot_1.json" % _save_directory)), "The drafted roster is saved")
	# The saved slot now offers Continue (ember, primary) and New draft
	# (paper tile, secondary) on its cream card.
	draft._show_slots()
	await wait_process_frames(2)
	var first_card := draft._slot_screen.get_child(0) as PanelContainer
	var saved_buttons := _find_buttons(first_card, "")
	assert_eq(saved_buttons.size(), 2, "Saved slot offers Continue and New draft")
	var continue_box := _find_buttons(first_card, "Continue")[0].get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(continue_box.bg_color, PlaybookTheme.ACCENT, "Continue is the ember primary")
	var new_draft_box := _find_buttons(first_card, "New draft")[0].get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(new_draft_box.bg_color, PlaybookTheme.PAPER_TILE,
		"New draft on a saved slot is a paper tile")


func _on_campaign_ready(_run: CampaignRun) -> void:
	_campaign_ready_count += 1


func _visible_candidate_columns(draft: Control) -> Array:
	var columns: Array = []
	for column: Control in draft._candidate_scroll.get_child(0).get_children():
		if column.visible:
			columns.append(column)
	return columns


func _find_buttons(root: Node, text: String) -> Array[Button]:
	var found: Array[Button] = []
	_collect_buttons(root, text, found)
	return found


func _collect_buttons(node: Node, text: String, found: Array[Button]) -> void:
	if node is CanvasItem and not node.is_visible_in_tree():
		return
	if node is Button and (text.is_empty() or node.text == text):
		found.append(node)
	for child: Node in node.get_children():
		_collect_buttons(child, text, found)


func _find_nodes(root: Node, type_name: String) -> Array:
	var found: Array = []
	_collect_nodes(root, type_name, found)
	return found


func _collect_nodes(node: Node, type_name: String, found: Array) -> void:
	if node is CanvasItem and not node.is_visible_in_tree():
		return
	if node.get_class() == type_name:
		found.append(node)
	for child: Node in node.get_children():
		_collect_nodes(child, type_name, found)
