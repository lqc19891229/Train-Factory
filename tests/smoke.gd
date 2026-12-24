extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const State = preload("res://scripts/run_state.gd")
var failures = 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func totals(inputs: Dictionary) -> Dictionary:
	var result = {}
	for id in inputs:
		check(Data.ITEMS.has(id), "unknown resource: " + id)
		if not Data.ITEMS.has(id):
			continue
		for e in Data.ITEMS[id]["composition"]:
			result[e] = int(result.get(e, 0)) + int(inputs[id]) * int(Data.ITEMS[id]["composition"][e])
	return result

func catalog_test():
	check(Data.RAW.size() == 10 and Data.ELEMENTS.size() == 8 and Data.MATERIALS.size() == 12 and Data.GOODS.size() == 10, "40 resources")
	check(Data.ITEMS.size() == 41, "40 materials + operational energy")
	check(Data.MODULES.size() == 8, "eight modules")
	for e in Data.ELEMENTS:
		var sources = 0
		for id in Data.RAW:
			if Data.ITEMS[id]["composition"].has(e):
				sources += 1
		check(sources >= 2, "multiple sources for " + e)
	for module in Data.MODULES:
		for recipe in Data.MODULES[module]["recipes"]:
			check(int(recipe["energy"]) > 0, "recipe energy must be positive")
			for plan in Data.material_plans(recipe):
				var input = totals(plan["input"])
				var output = totals(recipe["output"])
				if module == "recovery":
					for e in output:
						check(int(output[e]) <= int(input.get(e, 0)) / 2, "lossy recycling")
				else:
					check(input == output, "conservation: " + recipe["name"])

func new_game(seed_value: int):
	var game = State.new()
	game.persist_archive = false
	game.archive = {"runs": 0, "wins": 0, "best_rep": 0}
	game.start(seed_value)
	return game

func module_uid(game, id: String) -> int:
	for uid in game.modules:
		if game.modules[uid]["id"] == id:
			return uid
	return -1

func recipe_index(module: String, output: String) -> int:
	for i in range(Data.MODULES[module]["recipes"].size()):
		if Data.MODULES[module]["recipes"][i]["output"].has(output):
			return i
	return -1

func select_output(game, module: String, output: String):
	var uid = module_uid(game, module)
	var index = recipe_index(module, output)
	check(uid > 0 and index >= 0, "recipe available " + module + " " + output)
	if uid > 0 and index >= 0:
		game.set_recipe(uid, index)

func mechanics_test():
	var game = new_game(36)
	check(game.cars.size() == 2 and game.production_order().size() == 4, "starter workshop")
	check(game.draft.size() == 3, "initial draft")
	var chosen = str(game.draft[0])
	game.choose_blueprint(chosen)
	check(game.routes.size() == 3 and game.can_depart(0), "three routes")
	check(game.route_cost(2) == 7, "long route surcharge")
	var uid = game.build_module(chosen)
	check(uid > 0, "opening module construction")
	if uid > 0:
		var car = game.cars[1]["uid"]
		check(not game.place_module(uid, car, Vector2i.ZERO), "overlap rejection")
		check(game.place_module(uid, car, Vector2i(4, 0)), "install")
		check(game.uninstall_module(uid), "uninstall")
		check(game.place_module(uid, car, Vector2i(4, 0)), "reinstall")
	for id in Data.ITEMS:
		check(game.buy_price(id) > game.sell_price(id), "same station price spread: " + id)
	var original_credits = game.credits
	var original_carbon = game.stock("C")
	game.sell("C", 1)
	check(game.credits == original_credits and game.stock("C") == original_carbon, "elements cannot be sold")
	var gather = game.gather_left
	game.extend_stop()
	check(game.gather_left == gather + 1, "extend stop")
	var chemical = module_uid(game, "chemical")
	game.set_recipe(chemical, recipe_index("chemical", "polymer"))
	game.set_material_mode(chemical, 1)
	game.inventory["hydrogen"] = 2 # isolated alternate-path unit fixture
	game.inventory["C"] = 2
	game.inventory["H"] = 0
	var steel_before = game.stock("steel")
	game.inventory["fuel"] = game.route_cost(0) # only traction, not production
	game.depart(0)
	var forecast = game.preview_production(chemical)
	check(forecast["count"] == 0, "preview preserves traction")
	game.step()
	check(game.stock("fuel") == game.remaining, "traction reserve")
	check(game.stock("steel") == steel_before, "no production when energy unavailable")
	game.run_to_station()
	check(game.phase == "station" and game.legs == 1 and game.stock("fuel") == 0, "safe arrival")
	game.end(false, "test")
	game.end(false, "duplicate")
	check(game.archive["runs"] == 1 and game.archive["wins"] == 0, "archive counted once")

func alternate_and_archive_test():
	var game = new_game(28)
	game.choose_blueprint(game.draft[0])
	var chemical = module_uid(game, "chemical")
	for uid in game.production_order():
		if uid != chemical:
			game.adjust_worker(uid, -2)
	game.set_recipe(chemical, recipe_index("chemical", "polymer"))
	game.set_material_mode(chemical, 1)
	game.inventory["hydrogen"] = 2 # fixture for specified alternative
	game.inventory["H"] = 0
	game.inventory["C"] = 2
	var polymer = game.stock("polymer")
	game.depart(0)
	check(game.preview_production(chemical)["count"] == 1, "alternate forecast")
	game.step()
	check(game.stock("hydrogen") == 0 and game.stock("C") == 0 and game.stock("polymer") == polymer + 1, "specified alternative executed")
	game.run_to_station()
	# Draw only during isolated testing; regular UI does not provide rerolls.
	for _i in range(25):
		game.make_draft()
		if game.draft.has("tech_assembly"):
			break
	check(game.draft.has("tech_assembly"), "technology blueprint appears")
	game.choose_blueprint("tech_assembly")
	var assembly = module_uid(game, "assembly")
	check(int(game.recipe_for(assembly)["energy"]) == 1 and not game.unlocked_blueprints.has("tech_assembly"), "technology changes cost not module pool")
	# Save to an isolated test file, never the player's real archive.
	var temp_path = "user://tf_smoke_%d.cfg" % Time.get_ticks_usec()
	var archived = State.new(temp_path)
	archived.start(2)
	archived.phase = "station"
	archived.end(true, "archive fixture")
	var loaded = State.new(temp_path)
	check(loaded.archive["wins"] == 1 and loaded.origin_unlocked("salvage"), "archive save/load and origin")
	loaded.start(4, "salvage")
	check(loaded.unlocked_blueprints.has("recovery") and loaded.origin_id == "salvage", "alternate origin applied")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))


func top_up(game):
	# Legitimate station operations only; reserve a small working supply and sell surplus.
	for id in game.station["deposits"]:
		if game.gather_left <= 0:
			break
		game.collect(id)
	for id in Data.RAW:
		var excess = maxi(0, game.stock(id) - 2)
		if excess > 0:
			game.sell(id, excess)
	var needed = maxi(0, 36 - game.stock("fuel"))
	game.buy("fuel", mini(needed, mini(int(game.station["market"]["fuel"]), int(game.credits / game.buy_price("fuel")))))

func configure_product(game, product: String):
	select_output(game, "assembly", product)
	if product == "structure":
		select_output(game, "material", "steel")
		select_output(game, "chemical", "polymer")
	elif product == "oxygen_can":
		select_output(game, "material", "steel")
		select_output(game, "chemical", "oxygen")
	elif product == "filter":
		if game.stock("glass") == 0:
			select_output(game, "material", "glass")
		else:
			select_output(game, "material", "carbon_base")
		select_output(game, "chemical", "polymer")
	elif product == "fuel_can":
		select_output(game, "material", "steel")
		select_output(game, "chemical", "hydrogen")
	if game.stock("Fe") < 8 and game.stock("iron_ore") > 0:
		game.set_recipe(module_uid(game, "recycler"), Data.RAW.find("iron_ore"))
	elif game.stock("C") < 6 and game.stock("coal") > 0:
		game.set_recipe(module_uid(game, "recycler"), Data.RAW.find("coal"))
	elif (game.stock("O") < 8 or game.stock("H") < 8) and game.stock("ice") > 0:
		game.set_recipe(module_uid(game, "recycler"), Data.RAW.find("ice"))
	elif game.stock("Si") < 4 and game.stock("quartz") > 0:
		game.set_recipe(module_uid(game, "recycler"), Data.RAW.find("quartz"))
	else:
		game.set_recipe(module_uid(game, "recycler"), Data.RAW.find("scrap"))

func buy_to(game, id: String, qty: int):
	var n = mini(maxi(0, qty - game.stock(id)), mini(int(game.station["market"].get(id, 0)), int(game.credits / game.buy_price(id))))
	if n > 0:
		game.buy(id, n)

func run_test(seed_value: int):
	var game = new_game(seed_value)
	game.choose_blueprint(game.draft[0])
	game.adjust_worker(module_uid(game, "chemical"), 1)
	game.adjust_worker(module_uid(game, "assembly"), 1)
	var products = ["structure", "oxygen_can", "filter", "fuel_can"]
	var delivered = 0
	for leg in range(State.MAX_LEGS):
		check(game.phase == "station", "station leg %d seed %d" % [leg, seed_value])
		top_up(game)
		if not game.draft.is_empty():
			game.choose_blueprint(game.draft[0])
		var target = ""
		for id in Data.REBUILD_NEEDS:
			if game.stock(id) < int(Data.REBUILD_NEEDS[id]):
				target = id
				break
		var route_index = 0
		if target != "":
			for i in range(game.routes.size()):
				if game.routes[i]["station"]["order"]["item"] == target:
					route_index = i
					break
		else:
			for i in range(game.routes.size()):
				if products.has(game.routes[i]["station"]["order"]["item"]):
					route_index = i
					break
			var possible = str(game.routes[route_index]["station"]["order"]["item"])
			target = possible if products.has(possible) else "structure"
		var order = game.routes[route_index]["station"]["order"]
		# Market top-ups supplement, rather than replace, the workshop.
		var planned_quantity = int(Data.REBUILD_NEEDS.get(target, 0)) + (int(order["qty"]) if order["item"] == target else 0)
		var need = maxi(1, planned_quantity - game.stock(target))
		var inputs = Data.MODULES["assembly"]["recipes"][recipe_index("assembly", target)]["input"]
		for id in inputs:
			buy_to(game, id, mini(2, int(inputs[id]) * need))
		check(game.can_depart(route_index), "affordable route for seed " + str(seed_value))
		if not game.can_depart(route_index):
			break
		game.depart(route_index)
		while game.phase == "travel":
			configure_product(game, target)
			game.step()
		var station_order = game.station["order"]
		var item = station_order["item"]
		if game.stock(item) >= int(station_order["qty"]) + int(Data.REBUILD_NEEDS.get(item, 0)):
			game.fulfill()
			delivered += 1
		if game.phase != "station":
			break
	# Finish with manufactured products, not inventory injection or terminal purchases.
	check(game.can_rebuild(), "final manifest ready seed %d: %s" % [seed_value, str(game.missing_materials(Data.REBUILD_NEEDS))])
	check(delivered >= 1, "at least one paid trade contract seed %d" % seed_value)
	game.finish_rebuild()
	check(game.phase == "ended" and game.archive["wins"] == 1 and game.origin_unlocked("salvage"), "win and origin unlock")
	print("seed ", seed_value, ": legs=", game.legs, " orders=", delivered, " credits=", game.credits, " result=", game.last_order)

func _initialize():
	catalog_test()
	mechanics_test()
	alternate_and_archive_test()
	for sample in [36, 2026, 77]:
		run_test(sample)
	print("SMOKE ", "PASS" if failures == 0 else "FAIL", "  failures=", failures)
	quit(0 if failures == 0 else 1)
