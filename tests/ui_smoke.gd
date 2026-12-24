extends SceneTree
const State = preload("res://scripts/run_state.gd")

func _initialize():
	call_deferred("run")

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.game.persist_archive = false
	scene.game.archive = {"runs": 0, "wins": 0, "best_rep": 0}
	scene.action("start", [36])
	await process_frame
	assert(scene.game.initial_draft and is_instance_valid(scene.left_content))
	scene.action("choose_blueprint", [scene.game.draft[0]])
	await process_frame
	assert(scene.game.routes.size() == 3)
	scene.resource_group_changed(1, true)
	scene.resource_group_changed(3, false)
	scene.select_module(scene.game.production_order()[0])
	scene.recipe_changed(0, scene.selected_module_uid)
	scene.action("depart", [0])
	await process_frame
	assert(scene.game.phase == "travel")
	scene.action("step", [])
	await process_frame
	scene.action("run_to_station", [])
	await process_frame
	assert(scene.game.phase == "station" and scene.game.legs == 1)
	scene.action("end", [false, "UI smoke"])
	await process_frame
	assert(scene.game.phase == "ended")
	scene.action("start", [77])
	await process_frame
	assert(scene.game.legs == 0 and scene.game.initial_draft)
	print("UI SMOKE PASS")
	quit()
