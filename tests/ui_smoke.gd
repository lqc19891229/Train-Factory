extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.game.persist_archive = false
	scene.action("start", [36])
	await process_frame
	assert(scene.game.routes.size() == 3 and scene.game.draft.is_empty())
	for mode in ["map", "orders", "research", "module", "logistics"]:
		scene.action("center_mode", [mode])
		await process_frame
		assert(scene.center_mode == mode)
	var contract_id = scene.game.station["order"]["id"]
	scene.action("open_plan", ["start", contract_id])
	await process_frame
	assert(scene.center_mode == "plan")
	scene.action("accept_contract", ["start", contract_id])
	await process_frame
	assert(scene.game.contract("start", contract_id)["state"] == "accepted")
	scene.action("queue_contract", ["start", contract_id, "train"])
	await process_frame
	assert(scene.game.plan_contract("start", contract_id)["queued"])
	scene.action("open_base", ["start"])
	await process_frame
	assert(scene.center_mode == "base")
	scene.action("buy_outpost", [])
	await process_frame
	assert(scene.game.outposts.has("start"))
	scene.action("transfer", ["start", "steel", 2, true])
	scene.action("transfer", ["start", "scrap", 4, true])
	scene.action("transfer", ["start", "power", 10, true])
	await process_frame
	scene.action("build_outpost_module", ["start", "material"])
	await process_frame
	var uid = scene.selected_base_uid
	assert(uid > 0)
	scene.base_module_placed(uid, 1, Vector2i.ZERO)
	await process_frame
	assert(scene.game.get_outpost("start").modules[uid]["car_uid"] == 1)
	scene.base_material_changed(2, uid)
	await process_frame
	scene.action("wait_station", [])
	await process_frame
	assert(scene.game.get_outpost("start").stock("steel") == 2)
	scene.action("center_mode", ["map"])
	await process_frame
	scene.action("map_preview", [3])
	await process_frame
	assert(scene.map_preview == 3 and scene.game.clock == 1)
	scene.action("depart", [0])
	await process_frame
	assert(scene.game.phase == "travel")
	scene.action("run_to_station", [])
	await process_frame
	assert(scene.game.phase == "station")
	scene.action("open_base", ["start"])
	await process_frame
	assert(not scene.game.can_edit_outpost("start") and scene.game.get_outpost("start").stock("steel") == 4)
	var here = scene.game.station["id"]
	scene.action("open_base", [here])
	await process_frame
	scene.action("buy_outpost", [])
	await process_frame
	assert(scene.game.outposts.size() == 2)
	scene.action("specialize_outpost", [here, "metal"])
	await process_frame
	assert(scene.game.outposts[here].specialization == "metal")
	scene.action("transfer", [here, "wood", 1, true])
	await process_frame
	scene.action("logistics_prefill", [here, "start", "wood", 1])
	await process_frame
	assert(scene.center_mode == "logistics" and scene.logistics_source == here)
	scene.action("create_shipment", [here, "start", "wood", 1])
	await process_frame
	scene.action("service_logistics", [])
	await process_frame
	assert(scene.game.shipments.size() == 1 and scene.game.shipments[0]["onboard"] == 1)
	var path = "user://tf11_ui_%d.save" % Time.get_ticks_usec()
	scene.action("save_campaign", [path])
	await process_frame
	assert(FileAccess.file_exists(path))
	scene.action("start", [77])
	await process_frame
	assert(scene.game.outposts.is_empty())
	scene.action("load_campaign", [path])
	await process_frame
	assert(scene.game.outposts.has("start") and scene.selected_station_id == scene.game.station["id"] and scene.game.shipments[0]["onboard"] == 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("V0.11 UI SMOKE PASS")
	quit()
