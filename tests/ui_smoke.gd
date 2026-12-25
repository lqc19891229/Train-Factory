extends SceneTree
const Weather = preload("res://scripts/weather.gd")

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
	scene.action("center_mode", ["map"])
	await process_frame
	assert(scene.center_mode == "map")
	var time = scene.game.clock
	scene.action("map_preview", [3])
	await process_frame
	assert(scene.map_preview == 3 and scene.game.clock == time)
	scene.select_map_node(scene.game.routes[0]["station"]["id"])
	await process_frame
	assert(scene.selected_station_id == scene.game.routes[0]["station"]["id"])
	for mode in ["routes", "goal", "inventory", "station"]:
		scene.action("left_mode", [mode])
		await process_frame
		assert(scene.left_mode == mode)
	scene.resource_group_changed(1, true)
	scene.resource_group_changed(3, false)
	var heater = -1
	for uid in scene.game.production_order():
		if scene.game.role(uid) == "heater":
			heater = uid
			break
	assert(heater > 0)
	scene.select_module(heater)
	scene.action("set_enabled", [heater, false])
	await process_frame
	assert(not scene.game.modules[heater]["enabled"])
	scene.action("set_enabled", [heater, true])
	scene.action("wait_station", [])
	await process_frame
	assert(scene.game.clock == 1)
	scene.select_module(scene.game.production_order()[0])
	scene.recipe_changed(0, scene.selected_module_uid)
	scene.action("left_mode", ["routes"])
	scene.action("depart", [0])
	await process_frame
	assert(scene.game.phase == "travel")
	scene.action("step", [])
	await process_frame
	scene.action("run_to_station", [])
	await process_frame
	assert(scene.game.phase == "station" and scene.game.legs == 1 and scene.left_mode == "station")
	var back = -1
	for i in range(scene.game.routes.size()):
		if scene.game.routes[i]["station"]["id"] == "start":
			back = i
	assert(back >= 0)
	if not scene.game.forecast_route(back)["safe"]:
		scene.action("depart", [back])
		await process_frame
		assert(scene.game.phase == "station")
		# A fixture moves the clock to a safe window to test the return UI.
		scene.game.clock = 0
		scene.refresh()
		await process_frame
	scene.action("depart", [back])
	await process_frame
	assert(scene.game.phase == "travel")
	scene.action("run_to_station", [])
	await process_frame
	assert(scene.game.station["id"] == "start")
	scene.action("end", [false, "UI smoke"])
	await process_frame
	assert(scene.game.phase == "ended")
	scene.action("start", [77])
	await process_frame
	assert(scene.game.legs == 0 and scene.game.initial_draft)
	scene.action("choose_blueprint", [scene.game.draft[0]])
	var found = false
	for id in scene.game.world_stations:
		for t in range(Weather.CYCLE):
			if Weather.at(scene.game.world_stations[id], t)["phase"] == Weather.THAW:
				scene.game.station = scene.game.world_stations[id]
				scene.game.clock = t
				scene.game.generate_routes()
				found = true
				break
		if found:
			break
	assert(found and not scene.game.has_icebreaker())
	scene.action("left_mode", ["station"])
	await process_frame
	scene.action("show_icebreaker", [])
	await process_frame
	assert(scene.center_mode == "build" and scene.module_build_id == "icebreaker")
	scene.action("build_module", ["icebreaker"])
	await process_frame
	var tool_uid = scene.selected_module_uid
	assert(scene.game.place_module(tool_uid, scene.game.cars[1]["uid"], Vector2i(0, 2)))
	scene.refresh()
	await process_frame
	assert(scene.game.has_icebreaker())
	scene.select_module(tool_uid)
	await process_frame
	assert(scene.game.can_collect(scene.game.station["deposits"].keys()[0]))
	print("UI SMOKE PASS")
	quit()
