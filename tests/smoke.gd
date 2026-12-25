extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const State = preload("res://scripts/run_state.gd")
const Weather = preload("res://scripts/weather.gd")
var failures = 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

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

func catalog_test():
	check(Data.INDUSTRIES.size() == 5 and Data.ITEMS.size() == 26, "25 goods + electricity")
	var all = {}
	for group in Data.INDUSTRIES:
		check(Data.INDUSTRIES[group].size() == 5, "five materials in " + group)
		for id in Data.INDUSTRIES[group]:
			check(not all.has(id) and Data.ITEMS.has(id), "unique item")
			all[id] = true
	check(not all.has("H") and not all.has("Fe"), "elements removed")
	for id in Data.MODULES:
		for recipe in Data.MODULES[id]["recipes"]:
			for plan in Data.material_plans(recipe):
				check(not plan["input"].is_empty(), "no free production")
				for key in plan["input"]:
					check(Data.ITEMS.has(key) and int(plan["input"][key]) > 0, "valid input")
			for key in recipe["output"]:
				check(Data.ITEMS.has(key) and int(recipe["output"][key]) > 0, "valid output")
			if Data.MODULES[id]["role"] == "generator":
				check(recipe["output"].has("power") and int(recipe["energy"]) == 0, "generator uses physical fuel")
			else:
				check(int(recipe["energy"]) > 0 and not recipe["output"].has("power"), "industrial electricity use")
	for ids in [Data.RAW, Data.MATERIALS, Data.GOODS]:
		for id in ids:
			check(all.has(id), "catalog partition")

func weather_test():
	var region = {"weather_offset": 0, "bias": 0}
	var wet = 0
	var ice = 0
	for t in range(1, 8):
		var w = Weather.at(region, t)
		var state = Weather.exposure(w, wet, ice)
		wet = state["wet"]
		ice = state["ice"]
		if t == 2:
			check(wet == 4 and ice == 0, "rain wets carriage")
		if t == 3:
			check(wet == 0 and ice >= 5, "freeze after rain")
		if t == 5:
			check(Weather.gather_yield(w) == 1 and ice == 6, "ice tide restricts collection")
		if t == 7:
			check(ice == 2, "thaw reduces icing")
	check(Weather.at(region, 8)["phase"] == 0, "cycle loops")
	check(Weather.at({"weather_offset": 3}, 0)["phase"] == 3, "regional phase offset")
	check(Weather.lose_heat(18, -55, 1, 0) > Weather.lose_heat(18, -55, 0, 0), "insulation reduces heat loss")

func mechanics_test():
	var game = new_game(36)
	check(game.cars.size() == 2 and game.production_order().size() == 6, "starter workshop and heaters")
	check(game.allocated() == 4 and game.draft.size() == 3, "starter workers and draft")
	game.choose_blueprint(game.draft[0])
	check(game.routes.size() == 3 and game.can_depart(0), "three routes")
	var target = game.routes[0]["station"]
	var forecast = game.forecast_route(0)
	var low = 999
	for step in range(1, int(game.routes[0]["ticks"]) + 1):
		low = mini(low, int(Weather.at(target, game.clock + step)["outside"]))
	check(low == forecast["low"], "route forecast matches real timeline")
	var before_clock = game.clock
	var before_coal = game.stock("coal")
	var before_steel = game.stock("steel")
	game.collect("coal")
	check(game.clock == before_clock + 1 and game.stock("coal") >= before_coal + 1, "station gather advances weather")
	check(game.stock("steel") == before_steel, "no industrial manufacturing while stopped")
	check(game.routes[0]["station"]["weather_offset"] == target["weather_offset"], "no forecast reroll")
	# Passive utility construction, placement, and capacity clipping in fixture.
	game.unlocked_blueprints.append("storage")
	game.inventory["battery"] = 1
	var uid = game.build_module("storage")
	check(uid > 0, "storage construction")
	var car = game.cars[1]["uid"]
	check(not game.place_module(uid, car, Vector2i.ZERO), "overlap rejection")
	check(game.place_module(uid, car, Vector2i(0, 2)), "storage install")
	check(game.power_capacity() == 100 and game.modules[uid]["workers"] == 0, "passive capacity")
	game.inventory["power"] = 95
	check(game.uninstall_module(uid) and game.stock("power") == 80, "storage removal clamps charge")
	for id in Data.ITEMS:
		check(game.buy_price(id) > game.sell_price(id), "buy/sell spread " + id)
	# No electricity consumed and no manufacturing if only traction reserve remains.
	game.set_enabled(module_uid(game, "generator"), false)
	for car_data in game.cars:
		car_data["temp"] = -12.0
	game.inventory["power"] = game.route_cost(0)
	game.depart(0)
	var assembly = module_uid(game, "assembly")
	check(game.preview_production(assembly)["count"] == 0, "forecast protects traction")
	game.step()
	check(game.stock("power") == game.remaining and game.last_tick["heated"] == 0, "heat cannot consume traction reserve")
	game.run_to_station()
	check(game.phase == "station" and game.stock("power") == 0, "safe arrival with no generator")

func heat_and_alternatives():
	var game = new_game(28)
	var gen = module_uid(game, "generator")
	var before_coal = game.stock("coal")
	var before_power = game.stock("power")
	for uid in game.production_order():
		if game.role(uid) == "heater":
			game.set_enabled(uid, false)
	game.wait_station()
	check(game.stock("coal") == before_coal - 1 and game.stock("power") == before_power + 5, "coal produces finite electricity")
	game.set_enabled(gen, false)
	for car in game.cars:
		car["temp"] = -18.0
	var cold = {"phase": 4, "name": "冰潮", "outside": -65, "rain": false, "freeze": true, "thaw": false}
	var unheated = game.simulate_tick(cold, true, 0, game.inventory.duplicate())
	for uid in game.production_order():
		if game.role(uid) == "heater":
			game.set_enabled(uid, true)
	var heated = game.simulate_tick(cold, true, 0, game.inventory.duplicate())
	check(heated["heated"] == 2 and heated["temps"][game.cars[1]["uid"]] > unheated["temps"][game.cars[1]["uid"]], "independent heating per carriage")
	check(unheated["health"] < game.crew_health and unheated["jobs"] == 0, "cold derates production and survival")
	game.wetness = 3
	game.icing = 4
	var charge = game.stock("power")
	game.deice()
	check(game.wetness == 0 and game.icing == 0 and game.stock("power") == charge - 2, "paid station deicing")
	# Choose a specified scrap alternative (isolated fixture).
	var material = module_uid(game, "material")
	game.set_material_mode(material, 1)
	var before_scrap = game.stock("scrap")
	var result = game.run_jobs(material, game.inventory, 0, 1)
	check(result["count"] == 1 and game.stock("scrap") == before_scrap - 2, "scrap alternative executed")
	# A full battery does not consume generator fuel.
	game.inventory["power"] = game.power_capacity()
	before_coal = game.stock("coal")
	result = game.run_jobs(gen, game.inventory, 0, 1)
	check(result["count"] == 0 and game.stock("coal") == before_coal, "no wasted fuel when full")

func buy_to(game, id: String, qty: int):
	var n = mini(maxi(0, qty - game.stock(id)), mini(int(game.station["market"].get(id, 0)), int(game.credits / game.buy_price(id))))
	if id == "power":
		n = mini(n, game.power_capacity() - game.stock(id))
	if n > 0:
		game.buy(id, n)

func prepare_stop(game):
	# Ordinary player actions only: choose fuel supplies, collect local raw
	# materials, sell surplus and buy reserve electricity.
	buy_to(game, "coal", 5)
	buy_to(game, "wood", 3)
	buy_to(game, "power", 40)
	for id in game.station["deposits"]:
		if game.gather_left <= 0 or game.phase != "station":
			break
		game.collect(id)
	for id in Data.RAW:
		var keep = 3
		if id == "coal" or id == "wood":
			keep = 8
		elif id in ["iron_ore", "scrap", "plastic_scrap", "crude"]:
			keep = 5
		var excess = maxi(0, game.stock(id) - keep)
		if excess > 0:
			game.sell(id, excess)
	buy_to(game, "coal", 6)
	buy_to(game, "power", 46)

func configure_product(game, product: String):
	select_output(game, "assembly", product)
	if game.stock("steel") < 4:
		select_output(game, "material", "steel")
	if product == "insulation" and game.stock("glass") < 1:
		select_output(game, "chemical", "glass")
	else:
		select_output(game, "chemical", "polymer")

func run_test(seed_value: int):
	var game = new_game(seed_value)
	game.choose_blueprint(game.draft[0])
	game.adjust_worker(module_uid(game, "assembly"), 1)
	game.adjust_worker(module_uid(game, "chemical"), 1)
	var products = ["structure", "insulation", "repair"]
	var delivered = 0
	for leg in range(State.MAX_LEGS):
		check(game.phase == "station", "station leg %d seed %d" % [leg, seed_value])
		if game.phase != "station":
			break
		prepare_stop(game)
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
		buy_to(game, "steel", 4)
		buy_to(game, "polymer", 3)
		buy_to(game, "glass", 2)
		buy_to(game, "conductor", 2)
		check(game.can_depart(route_index), "affordable route seed " + str(seed_value))
		if not game.can_depart(route_index):
			break
		game.depart(route_index)
		while game.phase == "travel":
			configure_product(game, target)
			game.step()
		if game.phase != "station":
			break
		var station_order = game.station["order"]
		var item = station_order["item"]
		if game.stock(item) >= int(station_order["qty"]) + int(Data.REBUILD_NEEDS.get(item, 0)):
			game.fulfill()
			delivered += 1
	check(game.can_rebuild(), "manifest ready seed %d: %s" % [seed_value, str(game.missing_materials(Data.REBUILD_NEEDS))])
	check(delivered >= 1, "paid contracts seed %d" % seed_value)
	game.finish_rebuild()
	check(game.phase == "ended" and game.archive["wins"] == 1, "complete life line")
	print("seed ", seed_value, " legs=", game.legs, " orders=", delivered, " health=", game.crew_health, " credits=", game.credits, " result=", game.last_order)

func archive_test():
	var path = "user://tf06_test_%d.cfg" % Time.get_ticks_usec()
	var game = State.new(path)
	game.start(2)
	game.end(true, "test")
	var loaded = State.new(path)
	check(loaded.origin_unlocked("salvage") and loaded.archive["wins"] == 1, "archive and origin")
	loaded.start(3, "salvage")
	check(loaded.unlocked_blueprints.has("recovery"), "alternate origin")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _initialize():
	catalog_test()
	weather_test()
	mechanics_test()
	heat_and_alternatives()
	archive_test()
	for seed_value in [36, 2026, 77]:
		run_test(seed_value)
	print("SMOKE ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
