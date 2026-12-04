extends GutTest

const DraftScreen := preload("res://scenes/campaign_draft.tscn")


func test_draft_root_vbox_centers_its_content_vertically() -> void:
	var draft := DraftScreen.instantiate()
	add_child_autofree(draft)
	var margins: MarginContainer = null
	for child: Node in draft.get_children():
		if child is MarginContainer:
			margins = child
	assert_not_null(margins, "Draft screen builds a full-rect MarginContainer")
	var root := margins.get_child(0) as VBoxContainer
	assert_not_null(root, "MarginContainer holds the root VBox")
	assert_eq(root.alignment, BoxContainer.ALIGNMENT_CENTER,
		"Slots / coach / draft screens sit centered, not top-anchored")


func test_campaign_choices_fit_centered_at_supported_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var draft = DraftScreen.instantiate()
		draft.save_directory = "user://test_centering_unused_slots"
		viewport.add_child(draft)
		await wait_process_frames(3)
		_assert_group_centered(draft._slot_screen, viewport.get_visible_rect())
		draft._start_new_slot(0)
		await wait_process_frames(3)
		_assert_group_centered(draft._coach_screen, viewport.get_visible_rect())
		draft._choose_coach(str(CoachCatalog.offers(draft._run.seed)[0].id))
		await wait_process_frames(3)
		_assert_group_centered(draft._draft_screen, viewport.get_visible_rect())
		var columns: Array = draft._candidate_scroll.get_child(0).get_children()
		var visible_bounds := Rect2()
		for column: Control in columns:
			if column.visible:
				visible_bounds = column.get_global_rect() if not visible_bounds.has_area() \
					else visible_bounds.merge(column.get_global_rect())
		assert_almost_eq(visible_bounds.get_center().x, viewport_size.x * 0.5, 1.0,
			"The visible player columns are balanced around the center.")


func _assert_group_centered(active_screen: Control, viewport: Rect2) -> void:
	var visible_bounds := Rect2()
	for child: Control in active_screen.get_parent().get_children():
		if child.visible:
			var rect := child.get_global_rect()
			assert_true(viewport.encloses(rect), "%s stays within %s." % [rect, viewport])
			visible_bounds = rect if not visible_bounds.has_area() else visible_bounds.merge(rect)
	assert_almost_eq(visible_bounds.get_center().x, viewport.get_center().x, 1.0)
	assert_almost_eq(visible_bounds.get_center().y, viewport.get_center().y, 1.0)
