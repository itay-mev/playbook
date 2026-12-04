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
