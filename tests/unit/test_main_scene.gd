extends GutTest
## Ana sahne açılınca varsayılan boyutta bir labirent çizime verilir.


func test_main_scene_shows_a_default_sized_maze() -> void:
	var main: Node = add_child_autofree(load("res://src/game/main.tscn").instantiate())
	await wait_process_frames(2)
	var view := main.get_node_or_null("MazeView") as MazeView
	assert_not_null(view, "MazeView yok")
	if view == null:
		return
	assert_eq(Vector2i(view.walls.width, view.walls.height), Vector2i(12, 7))
	assert_gt(view.walls.count, 0)
	assert_gt(view.scale.x, 1.0, "hücre birimi piksele ölçeklenmeli")
	assert_eq(view.scale.x, view.scale.y, "oran bozulmamalı")
