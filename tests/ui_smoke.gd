extends SceneTree
const CityEconomy = preload("res://scripts/city_economy.gd")
const Development = preload("res://scripts/city_development.gd")
func _initialize():
	call_deferred("run")

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.game.persist_archive = false
	scene.action("start", [36])
	await process_frame
	assert(scene.map_view.is_visible_in_tree() and not scene.drawer.visible and not scene.train.visible)
	scene.action("center_mode", ["guide"])
	await process_frame
	assert(scene.find_child("FirstJourney", true, false) != null)
	scene.action("guide_toggle", [])
	await process_frame
	assert(scene.game.guide.hidden and scene.find_child("FirstJourney", true, false) == null)
	scene.action("guide_toggle", [])
	await process_frame
	assert(not scene.game.guide.hidden)
	var machine = scene.game.production_order().filter(func(id): return scene.game.modules[id]["id"] == "material")[0]
	scene.game.apply_tick({"phase": 0, "name": "平静", "outside": 10, "rain": false, "freeze": false, "thaw": false}, true, 0)
	scene.select_module(machine)
	await process_frame
	assert(scene.game.last_tick.flows[machine].count > 0)
	assert(scene.find_children("*", "Control", true, false).any(func(node): return node.get_script() == preload("res://scripts/production_flow.gd") and node.active))
	scene.action("start", [36])
	await process_frame
	scene.select_module(machine)
	scene.action("center_mode", ["car"])
	scene.build_choice_changed(0, ["smelter"], "car")
	await process_frame
	scene.game.inventory.steel = 8
	scene.game.inventory.structure = 1
	scene.action("build_car", ["smelter"])
	await process_frame
	assert(scene.game.car_for(scene.selected_car_uid).id == "smelter")
	scene.action("arrange_module", [machine, scene.selected_car_uid])
	await process_frame
	assert(scene.game.car_batch_bonus(machine) == 1)
	scene.action("start", [36])
	scene.select_module(machine)
	var first_car = scene.selected_car_uid
	scene.action("center_mode", ["upgrade"])
	await process_frame
	assert(scene.game.next_car_upgrade(first_car).step == "length")
	scene.action("extend_car", [first_car, "length"])
	assert(scene.game.next_car_upgrade(first_car).step == "width")
	scene.action("upgrade_machine", [machine])
	await process_frame
	assert(scene.game.car_size(first_car) == Vector2i(10, 4))
	assert(scene.game.modules[machine].level == 2)
	scene.action("start", [36])
	await process_frame
	scene.action("center_mode", ["dispatch"])
	scene.action("rule_item", ["steel"])
	scene.action("set_stock_rule", ["steel", 12, false])
	scene.action("set_dispatch", [machine, true, 2])
	await process_frame
	assert(scene.game.stock_targets.steel == 12 and scene.game.modules[machine].auto_stock)
	scene.action("start", [36])
	await process_frame
	assert(scene.game.stock_targets.is_empty())
	var layout_uid = scene.game.add_module("heater")
	scene.select_module(layout_uid)
	await process_frame
	var dest = scene.game.cars[1]["uid"]
	scene.action("arrange_module", [layout_uid, dest])
	await process_frame
	assert(scene.selected_car_uid == dest and scene.selected_module_uid == layout_uid)
	assert(scene.game.modules[layout_uid]["car_uid"] == dest)
	scene.action("start", [36])
	await process_frame
	var capital = Development.CAPITAL
	assert(scene.game.station["id"] == capital and scene.game.routes.size() >= 2 and scene.game.outposts.is_empty())
	for mode in ["map", "orders", "research", "module", "logistics", "energy", "stock", "economy", "infrastructure", "survival", "network"]:
		scene.action("center_mode", [mode])
		await process_frame
		assert(scene.center_mode == mode)
	scene.action("network_item", ["wood"])
	await process_frame
	assert(scene.center_mode == "network" and scene.network_item == "wood")
	scene.action("open_infrastructure", [capital])
	await process_frame
	assert(scene.center_mode == "infrastructure" and scene.infrastructure_city == capital)
	scene.action("start_infrastructure", [capital + ":maintenance", "maintenance", capital])
	await process_frame
	assert(scene.game.infrastructure_projects.size() == 1)
	scene.action("cancel_infrastructure", [scene.game.infrastructure_projects[0]["id"]])
	await process_frame
	assert(scene.game.infrastructure_projects.is_empty())
	var destination_id = scene.game.routes[0]["station"]["id"]
	scene.action("market_route", [capital, destination_id, "wood", 2, 100, 100])
	await process_frame
	assert(scene.center_mode == "logistics" and scene.logistics_source_kind == "market")
	scene.action("create_shipment", [capital, destination_id, "wood", 2, "market", "market", 100, 100])
	await process_frame
	assert(scene.game.shipments.size() == 1)
	scene.action("cancel_shipment", [scene.game.shipments[0]["id"]])
	await process_frame
	assert(scene.game.shipments.is_empty())
	scene.action("focus_city", ["goal"])
	await process_frame
	assert(scene.selected_station_id == "goal")
	scene.action("open_economy", [capital])
	await process_frame
	assert(scene.center_mode == "economy" and scene.economy_city == capital)
	scene.action("center_mode", ["orders"])
	await process_frame
	scene.action("order_filter", ["survival"])
	await process_frame
	assert(scene.order_filter == "survival")
	scene.action("order_filter", ["input"])
	await process_frame
	assert(scene.order_filter == "input")
	scene.action("order_filter", ["all"])
	scene.action("center_mode", ["stock"])
	scene.action("stock_select", ["qty", -3])
	await process_frame
	assert(scene.stock_target == 2)
	scene.action("queue_stock", ["structure", 2, "train"])
	await process_frame
	assert(scene.game.plan_stock("structure", 2)["queued"])
	scene.action("cancel_stock_plan", ["structure", "train"])
	await process_frame
	assert(not scene.game.plan_stock("structure", 2)["queued"])
	scene.action("set_engine_mode", ["eco"])
	await process_frame
	assert(scene.game.engine_mode == "eco")
	scene.action("set_engine_mode", ["normal"])
	scene.action("adjust_heat_budget", [1])
	scene.action("adjust_industry_limit", [-1])
	scene.action("supply_city_power", [5])
	await process_frame
	assert(scene.game.heat_budget == 3 and scene.game.industry_limit == 11 and scene.game.station["power_received"] == 5)
	var commercial = scene.game.station["contracts"][0]
	var commercial_id = commercial["id"]
	scene.game.inventory[commercial["item"]] = 1
	scene.action("accept_contract", [capital, commercial_id])
	scene.action("fulfill", [commercial_id, 1])
	await process_frame
	assert(scene.game.contract(capital, commercial_id)["delivered_qty"] == 1 and scene.game.business["units"] == 1)
	scene.action("open_development", [capital])
	await process_frame
	assert(scene.center_mode == "development")
	assert(scene.find_child("CityPanorama", true, false).district.level == 1)
	# Test fixture supplies one actual item; UI action must consume it and save partial progress.
	scene.game.inventory["structure"] = 1
	scene.action("contribute_development", [capital, "structure", 1])
	await process_frame
	assert(scene.game.station["development_progress"]["structure"] == 1 and scene.game.stock("structure") == 0)
	assert(scene.find_child("CityPanorama", true, false).district.delivered == 1)
	var request = scene.game.development_request_id(capital, "structure")
	scene.action("open_plan", [capital, request])
	await process_frame
	assert(scene.center_mode == "plan" and scene.game.contract(capital, request)["qty"] == 2)
	scene.action("queue_contract", [capital, request, "train"])
	await process_frame
	assert(scene.game.plan_contract(capital, request)["queued"])
	scene.action("center_mode", ["research"])
	await process_frame
	scene.action("research_blueprint", ["precision"])
	await process_frame
	assert(scene.game.research_project["remaining"] == 3 and not scene.game.unlocked_blueprints.has("precision"))
	scene.action("open_base", [capital])
	await process_frame
	scene.action("buy_outpost", [])
	await process_frame
	assert(scene.game.outposts.has(capital) and scene.game.world_stations[capital]["development"] == 1)
	scene.action("transfer", [capital, "steel", 2, true])
	scene.action("transfer", [capital, "scrap", 4, true])
	scene.action("transfer", [capital, "power", 10, true])
	await process_frame
	scene.action("build_outpost_module", [capital, "material"])
	await process_frame
	var uid = scene.selected_base_uid
	assert(uid > 0)
	scene.base_module_placed(uid, 1, Vector2i.ZERO)
	await process_frame
	assert(scene.game.get_outpost(capital).modules[uid]["car_uid"] == 1)
	scene.base_material_changed(2, uid)
	await process_frame
	scene.action("wait_station", [])
	await process_frame
	assert(scene.game.get_outpost(capital).stock("steel") == 2 and scene.game.research_project["remaining"] == 2)
	scene.action("center_mode", ["map"])
	await process_frame
	scene.action("map_preview", [3])
	await process_frame
	assert(scene.map_preview == 3 and scene.game.clock == 1)
	var route = -1
	for i in range(scene.game.routes.size()):
		if scene.game.can_depart(i):
			route = i
			break
	assert(route >= 0)
	scene.action("depart", [route])
	await process_frame
	assert(scene.game.phase == "travel")
	assert(scene.train.moving and scene.train.progress == 0.0)
	var start_clock = scene.game.clock
	scene.train._process(2.5)
	assert(scene.train.speed == scene.train.cruise and scene.train.scroll_offset > 0)
	assert(scene.game.clock == start_clock and scene.train.progress == 0.0)
	if scene.game.remaining > 1:
		scene.action("step", [])
		await process_frame
		assert(is_equal_approx(scene.train.progress, 1.0 / scene.game.distance))
	scene.action("run_to_station", [])
	assert(scene.train.docked and scene.train.platform < 0)
	scene.train._process(4.0)
	assert(scene.train.speed == 0 and scene.train.platform == 0)
	assert(scene.train.region == scene.game.station.region)
	await process_frame
	assert(scene.game.phase == "station" and scene.game.station["id"] != capital and scene.game.unlocked_blueprints.has("precision"))
	scene.action("open_base", [capital])
	await process_frame
	assert(not scene.game.can_edit_outpost(capital) and scene.game.get_outpost(capital).stock("steel") == 4)
	scene.action("open_development", [capital])
	await process_frame
	assert(scene.center_mode == "development" and not scene.game.can_contribute_development(capital, "structure", 1))
	var path = "user://tf12_ui_%d.save" % Time.get_ticks_usec()
	scene.action("save_campaign", [path])
	await process_frame
	assert(FileAccess.file_exists(path))
	scene.action("start", [77])
	await process_frame
	assert(scene.game.outposts.is_empty())
	scene.action("load_campaign", [path])
	await process_frame
	assert(scene.game.outposts.has(capital) and scene.game.world_stations[capital]["development_progress"]["structure"] == 1 and scene.game.unlocked_blueprints.has("precision"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	scene.action("start", [36])
	await process_frame
	var city = scene.game.station
	city["contracts"].clear()
	city["treasury"] = 1000
	city["market"]["ration"] = 0
	city["market"]["water"] = 0
	CityEconomy.refresh_survival_orders(city, scene.game.clock)
	scene.action("center_mode", ["survival"])
	await process_frame
	assert(scene.center_mode == "survival" and city["contracts"].size() == 2)
	var rescue = city["contracts"][0]
	scene.action("accept_contract", [city["id"], rescue["id"]])
	scene.action("open_plan", [city["id"], rescue["id"]])
	await process_frame
	assert(scene.center_mode == "plan" and rescue["state"] == "accepted")
	scene.game.inventory[rescue["item"]] = 1
	scene.action("fulfill", [rescue["id"], 1])
	await process_frame
	assert(rescue["delivered_qty"] == 1)
	scene.action("open_economy", [city["id"]])
	await process_frame
	assert(scene.center_mode == "economy")
	print("V0.26.0 UI SMOKE PASS")
	quit()
