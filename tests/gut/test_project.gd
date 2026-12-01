extends GutTest


func test_configured_main_scene_can_be_instantiated() -> void:
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene := load(scene_path) as PackedScene
	assert_not_null(scene, "The project should have a loadable main scene.")
	if scene == null:
		return

	var root := autofree(scene.instantiate()) as Node
	assert_is(root, Control)
	assert_eq(root.name, &"Playbook")
