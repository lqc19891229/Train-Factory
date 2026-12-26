extends SceneTree
const Development = preload("res://scripts/city_development.gd")
const CityEconomy = preload("res://scripts/city_economy.gd")
const Data = preload("res://scripts/game_data.gd")
const State = preload("res://scripts/run_state.gd")
const Regions = preload("res://scripts/regions.gd")
const Survival = preload("res://scripts/city_survival.gd")
const Infra = preload("res://scripts/infrastructure.gd")
const Rail = preload("res://scripts/rail_planner.gd")
const Weather = preload("res://scripts/weather.gd")
var failures = 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func new_game(seed_value: int, capital_start: bool = false):
	var game = State.new()
	game.persist_archive = false
	game.archive = {"runs": 0, "wins": 0, "best_rep": 0}
	game.start(seed_value)
	# V0.11 regression fixtures begin at the previous port; V0.12 integration tests start at the actual capital.
	if not capital_start:
		game.station = game.world_stations["start"]
		game.visited.clear()
		game.visited.append(game.station["name"])
		game.generate_routes()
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
	var witnessed = false
	for x in range(7):
		for y in range(3):
			var region = {"pos": Vector2(x, y), "front_offset": 0, "bias": 0}
			var phases = []
			var warning_ok = true
			for t in range(Weather.CYCLE):
				var w = Weather.at(region, t)
				phases.append(w["phase"])
				if w["phase"] == Weather.WARNING:
					warning_ok = warning_ok and w["eta"] > 0 and w["eta"] <= Weather.WARNING_TICKS and Weather.at(region, t + w["eta"])["fatal"]
				if w["fatal"]:
					check(Weather.gather_yield(w) == 0, "lethal zone cannot be harvested")
			check(warning_ok, "warning countdown precedes actual rain")
			if phases.has(Weather.WARNING) and phases.has(Weather.ICE_RAIN) and phases.has(Weather.THAW):
				witnessed = witnessed or (phases.find(Weather.WARNING) < phases.find(Weather.ICE_RAIN) and phases.find(Weather.ICE_RAIN) < phases.find(Weather.THAW))
	check(witnessed, "calm, warning, lethal, thaw chronology")
	check(Weather.lose_heat(18, -55, 1, 0) > Weather.lose_heat(18, -55, 0, 0), "insulation reduces heat loss")

func find_region_phase(game, code: int) -> bool:
	# Fixtures only, no teleporting in the full-run tests.
	for id in game.world_stations:
		for tick in range(Weather.CYCLE):
			var w = Weather.at(game.world_stations[id], tick)
			if w["phase"] == code:
				game.station = game.world_stations[id]
				game.clock = tick
				game.generate_routes()
				return true
	return false

func hazard_test():
	var game = new_game(2026)

	var route_idx = -1
	for t in range(Weather.CYCLE):
		game.clock = t
		if game.current_weather()["fatal"]:
			continue
		for i in range(game.routes.size()):
			if not game.forecast_route(i)["safe"]:
				route_idx = i
				break
		if route_idx >= 0:
			break
	check(route_idx >= 0, "hazard blocks real route")
	if route_idx >= 0:
		check(not game.can_depart(route_idx), "forecast closes lethal track")
		var forecast = game.forecast_route(route_idx)
		check(forecast["first_fatal"] > 0, "forecast provides lethal tick")
		# Independently validate travel runtime safety, even if a route schedule is injected.
		game.travel_schedule = game.route_schedule(route_idx)
		game.destination = game.routes[route_idx]["station"]
		game.distance = int(game.routes[route_idx]["ticks"])
		game.remaining = game.distance
		game.phase = "travel"
		game.inventory["power"] = 80
		game.run_to_station()
		check(game.phase == "ended" and game.crew_health == 0 and game.fatal_position != null, "lethal transit ends game immediately")
		check(game.archive["runs"] == 1 and game.archive["wins"] == 0, "lethal transit records loss")
	var stop = new_game(36)

	var found = false
	for id in stop.world_stations:
		for t in range(Weather.CYCLE):
			var region = stop.world_stations[id]
			var now = Weather.at(region, t)
			if now["phase"] == Weather.WARNING and Weather.at(region, t + 1)["fatal"]:
				stop.station = region
				stop.clock = t
				found = true
				break
		if found:
			break
	check(found, "one-turn evacuation warning")
	if found:
		stop.inventory["power"] = 80
		stop.wait_station()
		check(stop.phase == "ended" and stop.crew_health == 0 and stop.fatal_weather["fatal"], "stay through deadline loses even with ample power")
		stop.wait_station()
		check(stop.archive["runs"] == 1, "no duplicate loss")

func thaw_test():
	var game = new_game(77)

	check(find_region_phase(game, Weather.THAW), "thawable region exists")
	var id = game.station["deposits"].keys()[0]
	var count = game.stock(id)
	var deposit = game.station["deposits"][id]
	var time = game.clock
	check(not game.can_collect(id) and game.gather_rate() == 0, "no tool means no frozen resource")
	game.collect(id)
	check(game.clock == time and game.stock(id) == count and game.station["deposits"][id] == deposit, "blocked action is free")
	check(game.unlocked_blueprints.has("icebreaker"), "guaranteed tool blueprint")
	var uid = game.build_module("icebreaker")
	check(uid > 0, "build icebreaker normally")
	check(not game.can_collect(id), "stored tool does not grant physical capability")
	check(game.place_module(uid, game.cars[1]["uid"], Vector2i(0, 2)), "install tool")
	for worker in game.production_order():
		if game.role(worker) == "heater":
			game.set_enabled(worker, false)
	game.inventory["power"] = 1
	check(not game.can_collect(id), "insufficient energy blocks break ice")
	game.inventory["power"] = 40
	game.collect(id)
	check(game.phase == "station" and game.clock == time + 1 and game.stock(id) == count + 2 and game.stock("power") == 38 + game.engine_output() and game.station["deposits"][id] == deposit - 2, "thaw harvest consumes power and finite deposit")
	check(game.uninstall_module(uid), "uninstall tool")
	check(not game.can_collect(id), "thaw access removed when equipment uninstalled")
	# Once ice melts, ordinary collection works again.
	for t in range(game.clock, game.clock + Weather.CYCLE):
		if Weather.at(game.station, t)["phase"] == Weather.CALM:
			game.clock = t
			break
	check(game.gather_rate() == 3 and game.can_collect(id), "calm returns ordinary yield")

func world_test():
	var game = new_game(36)
	var other = new_game(36)
	check(game.world.nodes.size() == 17 and game.world.edges == other.world.edges and game.world_stations == other.world_stations, "seeded persistent network")
	var fixed_edges = game.world.edges.duplicate(true)
	var start_deposits = game.station["deposits"].duplicate(true)
	var distant = game.world_stations["goal"]
	var before_treasury = distant["treasury"]
	for _i in range(3):
		game.wait_station()
	check(game.world.edges == fixed_edges and game.station["deposits"] == start_deposits, "world topology and mine deposits remain persistent")
	check(distant["treasury"] > before_treasury, "remote city economy advances during waiting")
	game.legs = 50
	check(game.has_safe_route(), "no linear expedition cap")
	var idx = -1
	for i in range(game.routes.size()):
		if game.can_depart(i):
			idx = i
			break
	check(idx >= 0, "departure after fifty legs")
	if idx < 0:
		return
	var schedule = game.route_schedule(idx)
	var start_clock = game.clock
	var target = game.routes[idx]["station"]["id"]
	game.depart(idx)
	for i in range(schedule.size()):
		check(game.next_weather() == schedule[i]["weather"], "route weather preview")
		game.step()
		check(game.clock == start_clock + i + 1 and game.current_weather() == schedule[i]["weather"], "route weather matches")
	check(game.station["id"] == target and game.legs == 51 and game.phase == "station", "unlimited ongoing campaign")

func economy_test():
	var game = new_game(77)
	check(game.active_order(game.station), "starting city has a live order")
	var order = game.station["order"].duplicate(true)
	check(int(game.station["market"][order["item"]]) < int(order["qty"]), "shortage order needs goods from outside market")
	# Isolated fulfillment fixture, actual market checks and one-time payment.
	game.inventory[order["item"]] = order["qty"]
	check(game.station["contracts"].size() == 2, "multiple contracts per city")
	check(not game.can_fulfill(order["id"]), "open contract cannot deliver")
	check(game.accept_contract(game.station["id"], order["id"]), "explicit contract acceptance")
	check(not game.accept_contract(game.station["id"], order["id"]), "cannot accept twice")
	var cash = game.credits
	var treasury = game.station["treasury"]
	var market = game.station["market"][order["item"]]
	game.fulfill()
	check(game.credits == cash + order["pay"] and game.station["treasury"] == treasury - order["pay"] and game.stock(order["item"]) == 0, "contract transfers goods and funds")
	check(game.station["market"][order["item"]] == market + order["qty"], "city physically receives goods")
	game.fulfill()
	check(game.credits == cash + order["pay"] and game.trade_delivered == 1, "cannot repeat an order")
	# Verify the same-tick buy/sell round trip cannot create currency even across price tiers.
	var id = "wood"
	var qty = mini(3, int(game.station["market"][id]))
	if qty > 0:
		var before = game.credits
		var old_stock = game.stock(id)
		game.buy(id, qty)
		check(game.stock(id) == old_stock + qty, "normal bulk purchase")
		game.sell(id, qty)
		check(game.credits < before and game.stock(id) == old_stock, "marginal prices prevent bulk arbitrage")
	# Global time causes a distant order to expire and be regenerated.
	var city = game.world_stations["goal"]
	var old_order = city["order"]["id"]
	var deadline = city["order"]["deadline"]
	for tick in range(1, deadline + 5):
		game.clock = tick
		game.advance_economy()
	check(city["order_serial"] > old_order, "expired remote contract refreshes from deficits")
	check(game.station["delivered"] == 1 and game.station["order_serial"] > order["id"], "fulfilled city creates subsequent contract")
	check(game.station["development"] == 1, "commercial contracts do not advance development")
	check(not game.can_research("precision"), "research requires actual capital presence")


func industrial_campaign(seed_value: int):
	# Use public player actions: purchase land, transfer real supplies, make a module,
	# depart, produce in both locations, return or save at the next city.
	var game = new_game(seed_value)
	var start_id = game.station["id"]
	var start_price = int(game.station["land_price"])
	var cash = game.credits
	check(game.buy_outpost(), "land purchase")
	check(game.credits == cash - start_price and not game.can_buy_outpost(), "pay once for land")
	var base = game.get_outpost(start_id)
	game.transfer(start_id, "steel", 2, true)
	game.transfer(start_id, "scrap", 4, true)
	game.transfer(start_id, "power", 10, true)
	var before_steel = game.stock("steel")
	var uid = game.build_outpost_module(start_id, "material")
	check(uid > 0 and base.stock("steel") == 0 and game.stock("steel") == before_steel, "build consumes only base construction material")
	check(not game.outpost_place(start_id, uid, 1, Vector2i(7, 3)), "bounds")
	check(game.outpost_place(start_id, uid, 1, Vector2i.ZERO), "place real module")
	game.outpost_material(start_id, uid, 1)
	check(base.allocated() == 1 and base.stock("scrap") == 4, "installed worker and recipe")
	game.adjust_worker(module_uid(game, "assembly"), 1)
	var idx = -1
	for i in range(game.routes.size()):
		if game.can_depart(i) and game.routes[i]["ticks"] >= 2:
			idx = i
			break
	check(idx >= 0, "safe route for first trade")
	if idx < 0:
		return
	var target = game.routes[idx]["station"]
	var product = target["order"]["item"]
	check(product in ["structure", "repair", "insulation"], "starter contract is manufacturable")
	select_output(game, "assembly", product)
	if product == "repair" and game.stock("conductor") < 3:
		game.buy("conductor", 3 - game.stock("conductor"))
	var contract_id = target["order"]["id"]
	check(game.accept_contract(target["id"], contract_id), "remote acceptance")
	var plan = game.plan_contract(target["id"], contract_id)
	check(plan["jobs"] > 0 and plan["can_queue"] and plan["profit"] == target["order"]["pay"] - plan["cost"] - plan["transport"], "production plan and estimated margin")
	check(game.queue_contract(target["id"], contract_id), "queue industrial contract")
	check(not game.queue_contract(target["id"], contract_id), "no duplicate queued installment")
	var queued_module = game.modules[plan["uid"]]
	var original_jobs = queued_module["queue"][0]["remaining"]
	game.preview_production(plan["uid"])
	check(queued_module["queue"][0]["remaining"] == original_jobs, "preview does not consume jobs")
	game.depart(idx)
	check(not game.can_transfer(start_id, "steel", 1, false), "no teleporting goods from remote base")
	var other_train_steel = game.stock("steel")
	game.step()
	check(base.stock("steel") == 2 and base.stock("scrap") == 2 and base.stock("power") == 8, "remote base produces independently on first travel tick")
	game.run_to_station()
	check(game.phase == "station" and game.station["id"] != start_id and base.stock("steel") == 4 and base.stock("scrap") == 0 and base.total_jobs == 2, "remote base produces finite output while travelling")
	# At least one live contract is available; the test prioritizes a reachable product.
	check(game.can_fulfill(contract_id), "industrial output meets real destination order seed %d" % seed_value)
	check(queued_module["queue"].is_empty() and queued_module["queue_mode"], "finite queue ends in standby")
	var before_payment = game.credits
	var payment = game.contract(target["id"], contract_id)["pay"]
	game.fulfill(contract_id)
	check(game.trade_delivered == 1 and game.credits == before_payment + payment, "production-to-order-to-profit loop")
	var path = "user://tf10_test_%d.cfg" % Time.get_ticks_usec()
	check(game.save_campaign(path), "campaign saves")
	var loaded = new_game(999)
	check(loaded.load_campaign(path), "campaign loads")
	var restored = loaded.get_outpost(start_id)
	check(restored != null and restored.snapshot() == base.snapshot(), "base inventory, modules and production survive reload")
	check(loaded.world_stations == game.world_stations and loaded.world.edges == game.world.edges and loaded.station["id"] == game.station["id"] and loaded.inventory == game.inventory and loaded.clock == game.clock and loaded.credits == game.credits, "city economy and train state survive reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("campaign seed ", seed_value, ": clock=", game.clock, " base steel=", base.stock("steel"), " paid contracts=", game.trade_delivered)

func mechanics_test():
	var game = new_game(36)
	check(game.cars.size() == 2 and game.production_order().size() == 5, "starter workshop and heaters")
	check(game.allocated() == 3 and game.draft.is_empty(), "starter workers and deterministic research")

	check(game.routes.size() == 3 and game.can_depart(0), "three routes")
	var target = game.routes[0]["station"]
	var forecast = game.forecast_route(0)
	var forecast_schedule = game.route_schedule(0)
	var low = 999
	for step_data in forecast_schedule:
		low = mini(low, int(step_data["weather"]["outside"]))
	check(low == forecast["low"] and forecast["traction"] == game.route_cost(0), "route forecast matches actual schedule")
	var before_clock = game.clock
	var before_coal = game.stock("coal")
	var before_steel = game.stock("steel")
	game.collect("coal")
	check(game.clock == before_clock + 1 and game.stock("coal") >= before_coal + 1, "station gather advances weather")
	check(game.stock("steel") == before_steel, "no industrial manufacturing while stopped")
	check(game.routes[0]["station"]["id"] == target["id"], "no forecast reroll")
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
	# Empty buffer is not a traction constraint; the core is permanently installed.
	game.inventory["power"] = 0
	game.industry_limit = 0
	check(game.can_depart(0), "empty battery can depart a safe route")
	game.depart(0)
	var assembly = module_uid(game, "assembly")
	check(game.preview_production(assembly)["count"] == 0, "zero industrial allocation blocks preview")
	game.step()
	check(game.last_tick["traction"] == 3 and game.last_tick["industry"] == 0 and game.stock("power") > 0, "core supplies traction and charges buffer")
	game.run_to_station()
	check(game.phase == "station", "safe arrival with core alone")

func heat_and_alternatives():
	var game = new_game(28)
	var before_coal = game.stock("coal")
	var before_power = game.stock("power")
	for uid in game.production_order():
		if game.role(uid) == "heater":
			game.set_enabled(uid, false)
	game.wait_station()
	check(game.stock("coal") == before_coal and game.stock("power") == before_power + game.engine_output(), "core generates without fuel")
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
	# A full battery discards excess only; budget cannot be bypassed by stored power.
	game.inventory["power"] = game.power_capacity()
	game.industry_limit = 0
	var full = game.simulate_tick(cold, false, 0, game.inventory.duplicate())
	check(full["stock"]["power"] == game.power_capacity() and full["wasted"] + full["heated"] == game.engine_output(), "full buffer discards spare output")

func engine_test():
	var game = new_game(36, true)
	check(not game.can_build_module("generator") and game.unlocked_blueprints.has("generator"), "combustion generation reserved for underground bases")
	var base_duration = game.route_duration(0)
	var base_draw = game.traction_draw()
	check(game.set_engine_mode("eco") and game.route_duration(0) > base_duration and game.traction_draw() < base_draw, "eco trades longer journey for lower power draw")
	check(game.set_engine_mode("express") and game.route_duration(0) <= base_duration and game.traction_draw() > base_draw, "express travels faster with greater draw")
	var schedule = game.route_schedule(0)
	check(schedule.size() == game.route_duration(0) and game.route_cost(0) == schedule.size() * game.traction_draw(), "route forecast uses actual mode")
	var calm = {"phase": 0, "name": "平静", "outside": 10, "rain": false, "freeze": false, "thaw": false}
	game.inventory["power"] = game.power_capacity()
	game.industry_limit = 1
	var copy = game.inventory.duplicate()
	var outcome = game.simulate_tick(calm, true, 0, copy)
	check(outcome["industry"] <= 1 and outcome["traction"] == 6 and outcome["traction"] + outcome["heated"] + outcome["industry"] <= game.engine_output(), "hard engine output and industry cap")
	check(outcome["stock"]["power"] <= game.power_capacity() and outcome["generated"] == outcome["traction"] + outcome["heated"] + outcome["industry"], "full-buffer conservation")
	var credits = game.credits
	var power_before = game.stock("power")
	var city = game.station
	var city_before = city["market"]["power"]
	check(game.supply_city_power(10) and game.stock("power") == power_before - 10 and city["market"]["power"] == city_before + 10 and city["power_received"] == 10 and game.credits == credits, "finite physical grid donation without money")
	check(not game.supply_city_power(100) and not game.can_sell("power", 1), "no storage overflow or free energy cash arbitrage")
	# City power must have a source: disable local fuel extraction for this test.
	city["raw"] = []
	city["products"] = []
	city["demand"] = []
	for fuel in ["coal", "wood", "refined_fuel"]:
		city["market"][fuel] = 0
	city["market"]["power"] = 0
	CityEconomy.consume_and_produce(city)
	check(city["market"]["power"] == 0, "unfueled city cannot create energy")
	city["market"]["coal"] = 1
	CityEconomy.consume_and_produce(city)
	check(city["market"]["coal"] == 0 and city["market"]["power"] == 5 - int(city["survival"]["last"]["power"]["used"]) - int(city["survival"]["community"]["power"]), "local grid consumes real fuel, households take actual heat")
	game.station["development"] = 2
	game.rep = 2
	game.inventory["board"] = 2
	game.inventory["conductor"] = 2
	game.inventory["polymer"] = 2
	check(game.can_research("tech_engine_distribution"), "capital engine research unlocked by development")
	game.research_blueprint("tech_engine_distribution")
	for _tick in range(game.research_duration("tech_engine_distribution")):
		game.tick_research()
	check(game.engine_output() == 16 and game.can_research("tech_engine_traction"), "engine output upgrade takes effect")
	game.research_blueprint("tech_engine_traction")
	for _tick in range(game.research_duration("tech_engine_traction")):
		game.tick_research()
	check(game.traction_draw() == 5, "traction efficiency applies")
	game.adjust_heat_budget(1)
	game.adjust_industry_limit(2)
	var path = "user://tf13_engine_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(path), "save engine settings")
	var restored = new_game(77, true)
	check(restored.load_campaign(path) and restored.engine_mode == "express" and restored.heat_budget == game.heat_budget and restored.industry_limit == 3 and restored.engine_output() == 16 and restored.traction_draw() == 5 and restored.station["power_received"] == 10, "restore core mode, allocations, technology, donation")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func contract_lifecycle_test():
	var game = new_game(36)
	var city = game.station
	# Force a supply contract via the real generator (ordinal offset 2).
	city["ordinal"] = 2
	city["contracts"].clear()
	city["order_serial"] = 1
	city["treasury"] = 1000
	CityEconomy.issue_order(city, 0)
	var order = city["contracts"][0]
	check(order["kind"] == "supply" and order["remaining"] == 2, "two-installment supply contract")
	var id = order["id"]
	game.accept_contract(city["id"], id)
	game.inventory[order["item"]] = order["qty"] * 2
	var treasury = city["treasury"]
	var reserved = CityEconomy.reserved(city)
	var payment = order["pay"]
	game.fulfill(id)
	check(order["remaining"] == 1 and order["state"] == "accepted" and city["treasury"] == treasury - payment, "first supply delivery keeps contract open")
	check(CityEconomy.reserved(city) == reserved - payment, "future installment stays reserved")
	game.fulfill(id)
	check(game.contract(city["id"], id).is_empty() and CityEconomy.reserved(city) == reserved - payment * 2, "supply closes after two deliveries")
	var expiring = city["contracts"][0]
	game.accept_contract(city["id"], expiring["id"])
	var old_rep = game.rep
	game.clock = expiring["deadline"] + 1
	game.advance_economy()
	check(game.contract(city["id"], expiring["id"]).is_empty() and game.rep == old_rep - 1, "accepted expiry penalty once")
	game.advance_economy()
	check(game.rep == old_rep - 1, "expiry never penalizes twice")
	var saved = new_game(36)
	var order2 = saved.station["contracts"][0]
	saved.accept_contract("start", order2["id"])
	check(saved.queue_contract("start", order2["id"]), "queue before saving")
	var path = "user://tf10_queue_%d.save" % Time.get_ticks_usec()
	check(saved.save_campaign(path), "save pending contract and queue")
	var restored = new_game(11)
	check(restored.load_campaign(path) and restored.contract("start", order2["id"])["state"] == "accepted" and restored.plan_contract("start", order2["id"])["queued"], "pending queue and accepted contract persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func multilevel_test():
	var game = new_game(36)
	var order = game.station["contracts"][0]
	check(order["item"] == "structure", "starter structure demand")
	game.buy_outpost()
	var base = game.outposts["start"]
	# Fixture represents three installed workshops with no intermediate inventory.
	base.editable = true
	var metal = base.add_module("material")
	var chem = base.add_module("chemical")
	var assembly = base.add_module("assembly")
	base.place_module(metal, 1, Vector2i(0, 0))
	base.place_module(chem, 1, Vector2i(2, 0))
	base.place_module(assembly, 1, Vector2i(4, 0))
	base.inventory["scrap"] = 6
	base.inventory["plastic_scrap"] = 6
	base.inventory["power"] = 30
	check(game.specialize_outpost("start", "metal"), "local specialization")
	game.accept_contract("start", order["id"])
	var plan = game.plan_contract("start", order["id"], "start")
	check(plan["steps"].size() == 3 and plan["total_jobs"] == 9 and plan["missing"].is_empty(), "recursive plan expands two intermediates without double counting")
	check(plan["inputs"].get("scrap", 0) == 6 and plan["inputs"].get("plastic_scrap", 0) == 6, "alternative inputs selected for shared ledger")
	check(plan["energy"] == 9 and plan["ticks"] == 9 and not plan["bottleneck"].is_empty(), "specialization and bottleneck ETA")
	check(game.queue_contract("start", order["id"], "start"), "enqueue all dependency stages")
	check(not game.queue_contract("start", order["id"], "start"), "no duplicate group")
	base.tick(game.unlocked_techs)
	check(base.stock("steel") == 2 and base.stock("polymer") == 0 and base.stock("structure") == 0, "only earliest stage runs per tick")
	for _i in range(8):
		base.tick(game.unlocked_techs)
	check(base.stock("structure") == 3 and base.stock("steel") == 0 and base.stock("polymer") == 0 and base.stock("power") == 21, "complete multi-stage manufacture from raw material")
	check(base.total_jobs == 9, "exact finite batch count")
	base.tick(game.unlocked_techs)
	check(base.total_jobs == 9, "all stages enter standby")
	game.transfer("start", "structure", 3, false)
	check(game.can_fulfill(order["id"]), "produced structure available for delivery")
	game.fulfill(order["id"])
	check(game.trade_delivered == 1, "multi-stage real contract profits")
	# Clear one member of an enqueued chain, all related tasks must cancel.
	var other = new_game(36)
	other.inventory["steel"] = 0
	other.inventory["polymer"] = 0
	other.inventory["scrap"] = 6
	other.inventory["plastic_scrap"] = 6
	var oid = other.station["order"]["id"]
	other.accept_contract("start", oid)
	var op = other.plan_contract("start", oid)
	check(op["steps"].size() == 3 and other.queue_contract("start", oid), "three-stage train chain")
	other.clear_production_queue("train", op["steps"][0]["uid"])
	check(not other.plan_contract("start", oid)["queued"], "editing upstream cancels whole chain")

func cargo_logistics_test():
	var game = new_game(36)
	var cap = game.cargo_capacity()
	check(cap == 140 and game.cargo_used() < cap, "starter cargo and separate power")
	check(game.can_build_car("freight"), "cargo carriage affordable")
	game.build_car("freight")
	check(game.cargo_capacity() == cap + 180, "freight carriage adds space")
	game.inventory["ice"] += game.cargo_free()
	var cash = game.credits
	check(not game.can_buy("wood", 1) and not game.can_collect("ice"), "full hold blocks acquisition")
	game.buy("wood", 1)
	check(game.credits == cash and game.cargo_used() == game.cargo_capacity(), "failed purchase consumes no money")
	var chem = module_uid(game, "chemical")
	game.set_recipe(chem, 2)
	var ice_before = game.stock("ice")
	var power_before = game.stock("power")
	var blocked = game.run_jobs(chem, game.inventory, 0, 1)
	check(blocked["count"] == 0 and game.stock("ice") == ice_before and game.stock("power") == power_before, "net-expanding production blocked atomically")
	var trip = new_game(36)
	trip.buy_outpost()
	var first = trip.routes[0]["station"]["id"]
	check(trip.can_depart(0), "actual trip to second city")
	trip.depart(0)
	trip.run_to_station()
	check(trip.phase == "station" and trip.station["id"] == first, "arrive second city")
	trip.buy_outpost()
	check(trip.outposts.size() == 2, "two actual purchased bases")
	trip.transfer(first, "wood", 4, true)
	var own_wood = trip.stock("wood")
	check(trip.create_shipment(first, "start", "wood", 4), "create repeated freight order")
	check(not trip.create_shipment(first, "start", "wood", 4), "duplicate route item rejected")
	trip.toggle_shipment(trip.shipments[0]["id"])
	trip.service_logistics()
	check(trip.shipments[0]["onboard"] == 0, "paused logistics never loads")
	trip.toggle_shipment(trip.shipments[0]["id"])
	trip.service_logistics()
	var shipment = trip.shipments[0]
	check(shipment["onboard"] == 4 and trip.outposts[first].stock("wood") == 0 and trip.stock("wood") == own_wood, "manifest is isolated and uses real source stock")
	check(trip.freight_onboard() == 4, "manifest occupies train capacity")
	trip.service_logistics()
	check(shipment["onboard"] == 4 and trip.outposts["start"].stock("wood") == 0, "cannot duplicate or teleport freight")
	# Persist in-transit consignment while stopped.
	var path = "user://tf11_freight_%d.save" % Time.get_ticks_usec()
	check(trip.save_campaign(path), "save loaded freight")
	var loaded = new_game(44)
	check(loaded.load_campaign(path) and loaded.shipments == trip.shipments and loaded.cargo_used() == trip.cargo_used(), "freight save and capacity persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var index = -1
	for i in range(trip.routes.size()):
		if trip.routes[i]["station"]["id"] == "start":
			index = i
			break
	check(index >= 0 and trip.can_depart(index), "safe return to destination")
	if index >= 0 and trip.can_depart(index):
		trip.outposts["start"].inventory["ice"] = trip.outposts["start"].cargo_capacity() - 2
		trip.depart(index)
		trip.run_to_station()
		check(trip.phase == "station" and trip.station["id"] == "start", "freight actually arrives")
		check(shipment["onboard"] == 2 and shipment["delivered"] == 2 and trip.outposts["start"].stock("wood") == 2, "partial automatic unloading at nearly full destination")
		trip.transfer("start", "ice", 2, false)
		trip.service_logistics()
		check(shipment["onboard"] == 0 and shipment["delivered"] == 4 and trip.outposts["start"].stock("wood") == 4, "remaining freight delivered after capacity freed")
	# Cancel changes custody without changing space or destroying cargo.
	var load_before = loaded.cargo_used()
	loaded.cancel_shipment(loaded.shipments[0]["id"])
	check(loaded.shipments.is_empty() and loaded.stock("wood") == own_wood + 4 and loaded.cargo_used() == load_before, "cancel releases manifest into hold")

func city_development_test():
	var game = new_game(36, true)
	check(game.station["id"] == Development.CAPITAL and game.world.nodes[Development.CAPITAL]["pos"] == Vector2(3, 1) and game.outposts.is_empty(), "actual center capital and no player-controlled cities")
	for city in game.world_stations.values():
		var path = Development.route(city)
		check(path.size() == 3 and city["development"] == 1, "independent three-stage development route")
		for stage in path:
			for item in stage["needs"]:
				check(Data.ITEMS.has(item) and stage["needs"][item] > 0, "valid development requirements")
			for product in stage["unlock"]:
				check(CityEconomy.WORKSHOPS.has(product), "new industry has executable recipe")
	var cap = game.station
	var project = game.city_development(cap["id"])
	var id = game.development_request_id(cap["id"], "structure")
	var plan = game.plan_contract(cap["id"], id)
	check(plan["jobs"] > 0 and plan["can_queue"] and game.contract(cap["id"], id).get("development_project", false), "project integrates with real manufacturing plan")
	check(game.queue_contract(cap["id"], id) and not game.queue_contract(cap["id"], id), "project queue is finite and cannot duplicate")
	# Produce one batch through the normal recipe runner and donate at the physical site.
	var assembly = module_uid(game, "assembly")
	var result = game.run_jobs(assembly, game.inventory, 0, 1)
	check(result["count"] == 1 and game.stock("structure") == 1, "real manufactured building material")
	var money = game.credits
	check(not game.contribute_development("goal", "structure", 1), "remote delivery forbidden")
	check(game.contribute_development(cap["id"], "structure", 1) and game.stock("structure") == 0 and game.credits == money, "partial physical contribution consumes goods without credit reward")
	check(cap["development"] == 1 and cap["development_progress"]["structure"] == 1 and game.contract(cap["id"], id)["qty"] == 2, "partial progress stable and no early level")
	check(not game.contribute_development(cap["id"], "structure", 1), "no free donation")
	var save = "user://tf12_development_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(save), "save partial infrastructure")
	var loaded = new_game(77, true)
	check(loaded.load_campaign(save) and loaded.station["development_progress"]["structure"] == 1 and loaded.contract(cap["id"], id)["qty"] == 2, "partial development and planning persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	var before_population = cap["population"]
	var before_housing = Survival.housing(cap)
	var rep_before = game.rep
	# Remaining resource amounts are test fixtures, then public delivery methods.
	for item in project["needs"]:
		var qty = game.development_remaining(cap["id"], item)
		game.inventory[item] = qty
		check(game.contribute_development(cap["id"], item, qty), "deliver remaining development resource")
	check(cap["development"] == 2 and cap["population"] == before_population and Survival.housing(cap) == before_housing + 50 and cap["products"].has("board") and game.credits == money and game.rep == rep_before + 2, "complete stage unlocks industry, housing and reputation without free population or cash")
	check(game.contract(cap["id"], id).is_empty() and cap["development_progress"].is_empty() and game.city_development(cap["id"])["name"] != project["name"], "next stage has unique requirements")
	cap["market"]["conductor"] = 5
	cap["market"]["polymer"] = 5
	cap["market"]["board"] = 0
	cap["market"]["power"] = 30
	CityEconomy.consume_and_produce(cap)
	check(cap["market"]["board"] > 0 and cap["market"]["polymer"] < 5, "unlocked autonomous industry produces from actual input")
	# Every stage only advances once and no donation is accepted when fully developed.
	for _i in range(2):
		var next = game.city_development(cap["id"])
		for item in next["needs"]:
			var qty = game.development_remaining(cap["id"], item)
			game.inventory[item] = qty
			game.contribute_development(cap["id"], item, qty)
	check(cap["development"] == 4 and cap["development_completed"].size() == 3 and game.city_development(cap["id"]).is_empty(), "final development milestone")
	check(not game.contribute_development(cap["id"], "structure", 1), "no donations beyond final stage")
	check(game.research_duration("precision") == 1, "advanced capital accelerates research")

func capital_research_test():
	var game = new_game(36, true)
	var cash = game.credits
	var steel = game.stock("steel")
	var polymer = game.stock("polymer")
	check(game.can_research("precision"), "capital can initiate early research")
	game.research_blueprint("precision")
	check(game.credits == cash - 28 and game.stock("steel") == steel - 1 and game.stock("polymer") == polymer - 1, "research consumes actual delivered materials and funds")
	check(not game.unlocked_blueprints.has("precision") and game.research_project["remaining"] == 3 and not game.can_research("bio"), "timed single research project")
	var saved = "user://tf12_research_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(saved), "save in-progress research")
	var restored = new_game(77, true)
	check(restored.load_campaign(saved) and restored.research_project == game.research_project, "research project restores")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	var route = -1
	for i in range(game.routes.size()):
		if game.can_depart(i):
			route = i
			break
	check(route >= 0, "actual capital departure safe")
	if route >= 0:
		game.depart(route)
		game.run_to_station()
		while not game.research_project.is_empty() and game.phase == "station" and not game.next_weather()["fatal"]:
			game.wait_station()
		check(game.unlocked_blueprints.has("precision") and game.research_project.is_empty(), "research progresses during real travel and waiting")
		check(not game.can_research("bio"), "remote research initiation rejected")
	# Paid research material cannot be used to bypass capital-level technology gate.
	check(not restored.can_research("bio"), "saved in-progress project still prevents duplicate")

func archive_test():
	var path = "user://tf08_test_%d.cfg" % Time.get_ticks_usec()
	var game = State.new(path)
	game.start(2)
	game.end(true, "test")
	var loaded = State.new(path)
	check(loaded.origin_unlocked("salvage") and loaded.archive["wins"] == 1, "archive and origin")
	loaded.start(3, "salvage")
	check(loaded.unlocked_blueprints.has("recovery"), "alternate origin")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func industrial_economy_v14_test():
	var game = new_game(36, true)
	var cap = game.station
	var before = CityEconomy.requirements(cap)
	# Level progression must unlock new real industrial input demand, not
	# inject those inputs into population consumption as well.
	var original_civil = cap["demand"].duplicate()
	var stage = game.city_development(cap["id"])
	for item in stage["needs"]:
		game.inventory[item] = int(stage["needs"][item])
		check(game.contribute_development(cap["id"], item, int(stage["needs"][item])), "industrial development delivery")
	var after = CityEconomy.requirements(cap)
	check(cap["development"] == 2 and cap["products"].has("board") and cap["demand"] == original_civil, "city develops autonomously without double-counting workshop inputs")
	check(int(after["polymer"]["industrial"]) > int(before.get("polymer", {}).get("industrial", 0)) and after["polymer"]["civil"] == 0, "board factory creates genuine polymer demand")
	# Controlled shortage: the workshop should fail, then produce from the imported input.
	cap["raw"] = []
	cap["products"] = ["board"]
	cap["market"]["polymer"] = 0
	cap["market"]["conductor"] = 5
	cap["market"]["board"] = 0
	cap["market"]["power"] = 30
	CityEconomy.consume_and_produce(cap)
	check(cap["last_industry"]["board"]["missing"].get("polymer", 0) == 1 and cap["market"]["board"] == 0, "real input bottleneck reported")
	cap["contracts"].clear()
	cap["order_serial"] = 1
	cap["ordinal"] = 0
	cap["next_order"] = 0
	cap["treasury"] = 1000
	CityEconomy.issue_order(cap, game.clock)
	var order = cap["contracts"][0]
	check(order["kind"] == "input" and order["item"] == "polymer" and order["qty"] > 1, "shortage generates matching industrial import contract")
	var oid = order["id"]
	game.accept_contract(cap["id"], oid)
	game.inventory["polymer"] = int(order["qty"])
	var total_pay = int(order["pay"])
	var total_qty = int(order["qty"])
	var escrow = CityEconomy.reserved(cap)
	var credits = game.credits
	var reputation = game.rep
	var part = CityEconomy.payment_for(order, 1)
	game.fulfill(oid, 1)
	check(game.credits == credits + part and CityEconomy.outstanding(order) == total_qty - 1 and game.rep == reputation and game.trade_delivered == 0, "partial settlement pays real goods without full reputation")
	check(CityEconomy.reserved(cap) == escrow - part and game.market_available(cap["id"], "polymer") == 0 and not game.can_buy("polymer", 1), "unpaid escrow decreases; anti-buyback")
	var plan = game.plan_contract(cap["id"], oid)
	check(plan["target"] == total_qty - 1 and plan["pay"] == total_pay - part, "plan uses remaining quantity and payment")
	# Persist partial deliveries, escrow, and actual cash statistics.
	var path = "user://tf14_partial_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(path), "save partial contract")
	var restored = new_game(77, true)
	check(restored.load_campaign(path) and restored.business["contract_income"] == part and restored.contract(cap["id"], oid)["delivered_qty"] == 1 and CityEconomy.reserved(restored.station) == escrow - part, "partial contract round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for _i in range(total_qty - 1):
		game.fulfill(oid, 1)
	check(game.credits == credits + total_pay and game.business["contract_income"] == total_pay and game.business["completed"] == 1 and game.business["units"] == total_qty and game.rep == reputation + int(order["rep"]), "exact cumulative payments and once-only completion reward")
	check(game.contract(cap["id"], oid).is_empty() and CityEconomy.reserved(cap) == escrow - total_pay, "escrow fully released")
	check(cap["market"]["polymer"] == total_qty, "all imported material physically available")
	CityEconomy.consume_and_produce(cap)
	check(cap["market"]["board"] > 0 and cap["market"]["polymer"] < total_qty and cap["last_industry"]["board"]["output"] > 0, "imports close NPC production loop")
	# Standalone stock planning uses the same real queue and power budget.
	var stock_game = new_game(36)
	stock_game.inventory["structure"] = 0
	stock_game.inventory["steel"] = 4
	stock_game.inventory["polymer"] = 2
	stock_game.industry_limit = 0
	var stock_plan = stock_game.plan_stock("structure", 2)
	check(stock_plan["power_blocked"] and int(stock_plan["target"]) == 2, "power bottleneck predicted for stock production")
	stock_game.industry_limit = 12
	stock_plan = stock_game.plan_stock("structure", 2)
	check(not stock_plan["power_blocked"] and stock_game.queue_stock("structure", 2) and not stock_game.queue_stock("structure", 2), "standalone queue accepted once")
	var u = module_uid(stock_game, "assembly")
	var weather = {"phase": 0, "name": "平静", "outside": 10, "rain": false, "freeze": false, "thaw": false}
	# Use the actual production tick, including queue consumption.
	stock_game.apply_tick(weather, true, 0, stock_game.traction_draw())
	stock_game.apply_tick(weather, true, 0, stock_game.traction_draw())
	check(stock_game.stock("structure") == 2 and stock_game.modules[u]["queue"].is_empty(), "stock queue completes precisely and enters standby")
	stock_game.inventory["steel"] = 0
	stock_game.inventory["polymer"] = 0
	stock_game.inventory["scrap"] = 0
	stock_game.inventory["iron_ore"] = 0
	stock_game.inventory["plastic_scrap"] = 0
	stock_game.inventory["crude"] = 0
	var purchase_plan = stock_game.plan_stock("structure", 5)
	var quoted = 0
	for source in purchase_plan["procurement"]["sources"]:
		check(source["qty"] > 0 and source["qty"] <= stock_game.market_available(source["city"], source["item"]), "procurement uses actual available inventory")
		check(source["cost"] == stock_game.market_quote(source["city"], source["item"], source["qty"], true), "procurement matches marginal purchase price")
		quoted += int(source["cost"])
	check(not purchase_plan["missing"].is_empty() and quoted == purchase_plan["procurement"]["cash"], "quotation totals remain consistent")
	# Queues tied to expired commercial contracts must not silently continue.
	var expiring = new_game(36)
	var expired_order = expiring.station["contracts"][0]
	expiring.accept_contract("start", expired_order["id"])
	check(expiring.queue_contract("start", expired_order["id"]), "expiry fixture enqueued")
	expiring.clock = int(expired_order["deadline"]) + 1
	expiring.advance_economy()
	var leftovers = false
	for module in expiring.modules.values():
		for task in module.get("queue", []):
			if task["key"] == "start:" + str(expired_order["id"]) + ":1":
				leftovers = true
	check(not leftovers and expiring.business["expired"] == 1, "expiry cleans linked queue and records loss once")

func regional_network_v15_test():
	var game = new_game(36)
	var specialties = {}
	var zones = {}
	for city in game.world_stations.values():
		specialties[city["specialty"]] = true
		zones[city["region"]] = true
	check(specialties.size() == 6 and zones.size() == 5, "all industry sectors and five regions guaranteed")
	var mine = game.world_stations["1A"]
	check(mine["kind"] == "矿业站" and mine["specialty"] == "metal", "western mine identity")
	mine["development"] = 2
	mine["market"]["steel"] = 0
	mine["market"]["iron_ore"] = 20
	mine["market"]["coal"] = 20
	mine["market"]["power"] = 30
	check(CityEconomy.batch_capacity(mine, "steel") == 3 and CityEconomy.requirements(mine)["iron_ore"]["industrial"] == 3, "specialist capacity reflected in true input need")
	CityEconomy.consume_and_produce(mine)
	check(mine["last_industry"]["steel"]["batches"] == 3 and mine["market"]["steel"] == 3, "specialist actual extra batch")
	var plan = game.rail_plan("goal")
	check(plan["found"] and int(plan["eta"]) > 0 and plan["actions"].size() > 1, "weather-safe multi-hop rail plan")
	if plan["found"]:
		var here = game.station["id"]
		var tick = game.clock
		for action in plan["actions"]:
			check(action["from"] == here and action["departure"] == tick, "itinerary chronological")
			if action["kind"] == "wait":
				check(not Weather.at(game.world_stations[here], tick + 1)["fatal"], "safe waiting only")
			else:
				var link = {}
				for edge in game.world.adjacent(here):
					if edge["id"] == action["to"]:
						link = edge
				check(not link.is_empty(), "actual railway edge")
				if not link.is_empty():
					var schedule = Rail.schedule(game.world_stations[here], game.world_stations[action["to"]], game.rail_base_ticks(here, action["to"], tick), game.engine_mode, game.unlocked_techs, tick, game.world.front_offset, link["ticks"])
					check(schedule.size() == int(action["arrival"]) - tick, "forecast duration matches schedule")
					for step in schedule:
						check(step["impact"].is_empty(), "planned leg never bypasses lethal ice rain")
			tick = int(action["arrival"])
			here = action["to"]
		check(here == "goal" and tick - game.clock == plan["eta"], "itinerary reaches target with accurate ETA")
	# Execute one actual recommendation, not teleportation.
	var first = game.rail_plan("goal")
	if first["found"]:
		var old_clock = game.clock
		check(game.follow_rail_plan("goal"), "one safe rail action executes")
		if game.phase == "travel":
			game.run_to_station()
		check(game.phase == "station" and game.station["id"] == first["actions"][0]["to"] and game.clock > old_clock, "real navigation advances time and arrives at first action only")
	var blocked = new_game(36)
	for t in range(Weather.CYCLE):
		if Weather.at(blocked.station, t)["fatal"]:
			blocked.clock = t
			check(not blocked.rail_plan("goal")["found"] and not blocked.follow_rail_plan("goal"), "cannot plan an escape from active lethal weather")
			break

func market_logistics_v15_test():
	var game = new_game(36)
	var target = game.routes[0]["station"]["id"]
	check(game.can_depart(0), "market shipment route is real and safe")
	# Controlled market fixtures, then all transport via public game actions.
	game.station["contracts"].clear()
	CityEconomy.sync_summary(game.station)
	game.station["market"]["wood"] = 10
	var ordinary = game.stock("wood")
	var credits = game.credits
	check(game.create_shipment("start", target, "wood", 4, "market", "market", 1, 100), "market-to-market plan needs no owned base")
	var shipment = game.shipments[0]
	game.service_logistics()
	check(shipment["onboard"] == 0 and game.credits == credits, "strict buy ceiling blocks spending")
	game.set_shipment_prices(shipment["id"], 100, 100)
	var cost = game.trade_quote("wood", 4, true)
	game.service_logistics()
	check(shipment["onboard"] == 4 and shipment["spent"] == cost and game.credits == credits - cost and game.stock("wood") == ordinary and game.station["market"]["wood"] == 6, "market purchase uses actual money, inventory and isolated cargo")
	var path = "user://tf15_freight_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(path), "save commercial consignment")
	var restored = new_game(77)
	check(restored.load_campaign(path) and restored.shipments == game.shipments and restored.business["purchases"] == cost, "market manifest and price thresholds persisted")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.depart(0)
	game.run_to_station()
	check(game.phase == "station" and game.station["id"] == target and shipment["onboard"] == 4 and shipment["earned"] == 0, "strict floor prevents automatic sale")
	game.station["market"]["wood"] = CityEconomy.MARKET_LIMIT - 2
	game.station["treasury"] = 800
	game.set_shipment_prices(shipment["id"], 100, 1)
	var payment = game.trade_quote("wood", 2, false)
	game.service_logistics()
	check(shipment["onboard"] == 2 and shipment["delivered"] == 2 and game.credits == credits - cost + payment and shipment["earned"] == payment and game.stock("wood") == ordinary, "partial market sale respects capacity, settlement and manifest")
	game.station["market"]["wood"] -= 2
	game.service_logistics()
	check(shipment["onboard"] == 0 and shipment["delivered"] == 4 and shipment["trips"] == 1 and game.business["sales"] == shipment["earned"], "commercial cycle completed without duplication")
	check(not game.can_create_shipment("start", target, "wood", 4, "market", "market", 100, 1), "duplicate endpoint plan rejected")
	check(not game.can_create_shipment("start", target, "wood", 4, "base", "market", 0, 1), "missing base endpoint rejected")
	check(game.buy_outpost() and game.can_create_shipment("start", target, "wood", 4, "market", "base", 100, 0), "mixed market and base logistics")
	for opportunity in game.trade_opportunities("wood"):
		check(opportunity["margin"] == opportunity["sell"] - opportunity["buy"] and opportunity["margin"] > 0 and opportunity["qty"] <= game.market_available(opportunity["source"], "wood"), "market opportunities use physical stock and positive spread")

func infrastructure_test():
	var game = new_game(36)
	var protected_count = 0
	for track in game.tracks.values():
		protected_count += 1 if track["protected"] else 0
	check(game.tracks.size() == game.world.edges.size() and protected_count == game.world.nodes.size() - 1, "each railway has condition and connected protection tree")
	var neighbor = game.routes[0]["station"]["id"]
	var key = Infra.key("start", neighbor)
	var track = game.tracks[key]
	var lethal = -1
	for t in range(1, Weather.CYCLE + 1):
		if Infra.edge_fatal(game.world, track, t):
			lethal = t
			break
	check(lethal > 0, "edge has actual ice rain")
	if lethal <= 0:
		return
	var sample = track.duplicate(true)
	sample["ice_active"] = false
	check(Infra.damage_step(sample, game.world, lethal) and sample["condition"] == 72, "first ice event damages track")
	check(not Infra.damage_step(sample, game.world, lethal) and sample["condition"] == 72, "same event cannot damage twice")
	sample["ice_active"] = false
	sample["tier"] = 2
	Infra.damage_step(sample, game.world, lethal)
	check(sample["condition"] == 56, "reinforced track takes less damage")
	sample["condition"] = 16
	sample["protected"] = true
	sample["ice_active"] = false
	Infra.damage_step(sample, game.world, lethal)
	check(sample["condition"] == 15 and Infra.ticks(sample) > 0, "structural backbone stays connected")
	track["condition"] = 0
	game.invalidate_infrastructure()
	check(game.route_duration(0) == 0 and game.route_schedule(0).is_empty() and not game.can_depart(0), "closed route cannot depart")
	track["condition"] = 60
	game.invalidate_infrastructure()
	check(game.rail_base_ticks("start", neighbor) > track["ticks"], "damage increases traversal time")
	check(game.start_infrastructure(key, "repair", "start") and not game.start_infrastructure(key, "repair", neighbor), "one active project per edge")
	var project = game.infrastructure_projects[0]
	game.inventory["steel"] = 6
	game.inventory["repair"] = 2
	check(game.contribute_infrastructure(project["id"], "steel", 1) and game.stock("steel") == 5, "partial material delivery consumes stock")
	var request = Infra.request_id(project, "steel")
	check(game.contract("start", request)["qty"] == 2 and game.contract(neighbor, request).is_empty(), "industrial planner sees only outstanding project materials at delivery site")
	game.cancel_infrastructure(project["id"])
	check(not game.infrastructure_project(project["id"]).is_empty(), "committed construction cannot be cancelled")
	check(game.contribute_infrastructure(project["id"], "steel", 2) and game.contribute_infrastructure(project["id"], "repair", 1), "finish material delivery")
	check(project["state"] == "building" and project["work_left"] == 2, "crew waits for world clock")
	game.tick_infrastructure()
	check(project["work_left"] == 2, "no double progress at current clock")
	# Fixture advances only infrastructure clock: player survival is tested separately.
	game.clock = lethal
	game.infra_tick = lethal - 1
	game.tick_infrastructure()
	check(project["paused"] and project["work_left"] == 2, "ice rain suspends public construction")
	var rep = game.rep
	for _step in range(Weather.CYCLE):
		game.clock += 1
		game.tick_infrastructure()
		if project["state"] == "completed":
			break
	check(project["state"] == "completed" and track["condition"] == 100 and game.rep == rep + 1, "safe autonomous crew restores track")
	# The depot is built through normal material actions while safely parked.
	while game.current_weather()["fatal"]:
		game.clock += 1
		game.tick_infrastructure()
	check(game.start_infrastructure("start:depot", "depot", "start"), "register public depot")
	var depot = game.infrastructure_projects.back()
	for item in depot["needs"]:
		game.inventory[item] = depot["needs"][item] + 1
		check(game.contribute_infrastructure(depot["id"], item, depot["needs"][item]), "deliver depot material")
	for _step in range(Weather.CYCLE):
		game.clock += 1
		game.tick_infrastructure()
		if depot["state"] == "completed":
			break
	check(game.has_facility("start", "depot") and game.depot_free("start") == 60, "depot constructed with its own inventory")
	game.inventory["wood"] = 8
	check(game.can_depot_transfer("start", "wood", 5, true), "physical depot deposit available")
	game.depot_transfer("start", "wood", 5, true)
	check(game.depot_stock("start", "wood") == 5 and game.stock("wood") == 3 and game.depot_free("start") == 55, "depot capacity and physical transfer")
	check(game.create_shipment("start", neighbor, "wood", 4, "depot", "market", 0, 100), "public depot logistics endpoint")
	game.service_logistics()
	check(game.shipments[0]["onboard"] == 4 and game.depot_stock("start", "wood") == 1 and game.stock("wood") == 3, "depot shipment physically loads isolated manifest")
	var path = "user://tf16_infrastructure_%d.save" % Time.get_ticks_usec()
	check(game.save_campaign(path), "save infrastructure")
	var restored = new_game(77)
	check(restored.load_campaign(path) and restored.tracks == game.tracks and restored.infrastructure_projects == game.infrastructure_projects and restored.depots == game.depots and restored.facilities == game.facilities and restored.shipments == game.shipments, "tracks, facilities, projects and freight survive save/load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func survival_v17_test():
	var game = new_game(36)
	for city in game.world_stations.values():
		check(Survival.housing(city) > city["population"] and city["survival"]["health"] == 100 and Survival.needs(city).size() == 4, "settlement opens with population, housing, and four vital needs")
	var city = game.station
	var population = int(city["population"])
	var normal_heat = -1
	var storm_heat = -1
	for t in range(Weather.CYCLE):
		var climate = Weather.at(city, t)
		if climate["phase"] == Weather.CALM and not climate["thaw"]:
			normal_heat = Survival.needs(city, t)["power"]
		if climate["fatal"]:
			storm_heat = Survival.needs(city, t)["power"]
	check(normal_heat > 0 and storm_heat == normal_heat + 2, "lethal ice rain raises underground heat load, not instant city death")
	city["raw"] = []
	city["products"] = []
	city["demand"] = []
	for item in Survival.ITEMS:
		city["market"][item] = 30
	check(game.market_available("start", "water") == 30 - Survival.reserve(city, "water"), "one household pulse protected from all market purchases")
	for tick in [3, 6, 9]:
		var water = city["market"]["water"]
		var demand = Survival.needs(city, tick)
		CityEconomy.consume_and_produce(city, tick)
		check(city["survival"]["last"]["water"]["used"] == demand["water"] and city["market"]["water"] == water - int(demand["water"]), "household consumption subtracts actual goods exactly once")
	check(city["population"] == population + 2 and city["survival"]["births"] == 2, "three sustained supplied pulses grow population")
	check(city["survival"]["health"] == 100 and city["survival"]["stability"] == 100, "fully supplied population stable")
	var capacity = Survival.housing(city)
	city["population"] = capacity
	for tick in [12, 15, 18]:
		for item in Survival.ITEMS:
			city["market"][item] = 30
		CityEconomy.consume_and_produce(city, tick)
	check(city["population"] == capacity, "housing caps growth")
	# Exhaust all fuels and life support for consecutive world pulses.
	city["contracts"].clear()
	city["next_order"] = 9999
	city["treasury"] = 1000
	for tick in [21, 24, 27]:
		for item in Survival.ITEMS + ["coal", "wood", "refined_fuel"]:
			city["market"][item] = 0
		CityEconomy.tick_city(city, tick)
	check(city["population"] < capacity and city["survival"]["losses"] > 0 and city["survival"]["health"] < 60 and Survival.labor_penalty(city) > 0, "sustained shortage causes population loss and industry penalty")
	var frozen = city["survival"].duplicate(true)
	CityEconomy.tick_city(city, 27)
	check(city["survival"] == frozen, "same clock never consumes or reduces population twice")
	check(CityEconomy.batch_capacity(city, "steel") < 1 and CityEconomy.batch_capacity(city, "water") >= 1, "critical labor reduces ordinary industry but essential workshops retain a batch")
	check(not Survival.shortages(city).filter(func(need): return need["item"] in ["coal", "wood", "refined_fuel"]).is_empty(), "fuel deficit creates heat rescue demand")
	# Recovery remains possible: provide real life-support stock over several pulses.
	var old_health = int(city["survival"]["health"])
	for tick in [30, 33, 36]:
		for item in Survival.ITEMS:
			city["market"][item] = 30
		CityEconomy.tick_city(city, tick)
	check(city["survival"]["health"] > old_health and city["survival"]["crisis_streak"] == 0, "supplies can reverse crisis gradually")
	# Verify real rescue lifecycle, including accepted order terms and payments.
	var relief = new_game(36)
	var target = relief.station
	target["contracts"].clear()
	target["next_order"] = 9999
	target["treasury"] = 1000
	target["market"]["ration"] = 0
	target["market"]["water"] = 0
	CityEconomy.refresh_survival_orders(target, 0)
	check(target["contracts"].size() == 2 and target["contracts"][0]["kind"] == "survival" and target["contracts"][1]["kind"] == "survival", "two dedicated shortage-driven rescue slots")
	if target["contracts"].size() != 2:
		return
	var accepted = target["contracts"][0]
	var open = target["contracts"][1]
	check(accepted["item"] != open["item"] and accepted["priority"] == 2, "distinct actual emergency requests")
	check(relief.accept_contract("start", accepted["id"]), "accept rescue at actual station")
	var terms = accepted.duplicate(true)
	for item in ["ration", "water"]:
		target["market"][item] = 20
	CityEconomy.refresh_survival_orders(target, 1)
	check(target["contracts"].size() == 1 and relief.contract("start", accepted["id"]) == terms and relief.contract("start", open["id"]).is_empty(), "replenishment withdraws unsigned offer but protects binding terms")
	var qty = int(accepted["qty"])
	var pay = int(accepted["pay"])
	var old_stock = int(target["market"][accepted["item"]])
	relief.inventory[accepted["item"]] = qty
	var money = relief.credits
	check(relief.can_fulfill(accepted["id"], 1), "rescue supports partial delivery")
	relief.fulfill(accepted["id"], 1)
	check(target["market"][accepted["item"]] == old_stock + 1 and relief.credits == money + CityEconomy.payment_for(terms, 1), "rescue partial delivery is real stock and payment")
	var path = "user://tf17_survival_%d.save" % Time.get_ticks_usec()
	check(relief.save_campaign(path), "save dynamic rescue")
	var restored = new_game(77)
	check(restored.load_campaign(path) and restored.station["survival"] == relief.station["survival"] and restored.contract("start", accepted["id"]) == accepted and CityEconomy.reserved(restored.station) == CityEconomy.reserved(target), "population statistics, rescue terms and escrow persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	relief.fulfill(accepted["id"])
	check(relief.credits == money + pay and target["market"][accepted["item"]] == old_stock + qty and relief.contract("start", accepted["id"]).is_empty(), "exact rescue settlement, no free goods")
	# Community relief is also real production, consuming physical raw and power.
	var local = new_game(36).station
	local["market"]["water"] = 1
	local["market"]["ration"] = 0
	local["market"]["power"] = 20
	local["market"]["ice"] = 5
	local["market"]["biomass"] = 5
	Survival.community_supply(local, 3)
	check(local["survival"]["community"]["water"] == 2 and local["survival"]["community"]["ration"] == 1 and local["market"]["ice"] == 4 and local["market"]["biomass"] == 4 and local["market"]["power"] == 18, "civic life support consumes raw materials and electricity")
	# Stock deficits never open unfunded contracts or displace accepted ordinary contracts.
	var scarce = new_game(36).station
	var committed = scarce["contracts"][0]
	committed["state"] = "accepted"
	scarce["treasury"] = CityEconomy.reserved(scarce)
	scarce["market"]["ration"] = 0
	scarce["market"]["water"] = 0
	CityEconomy.refresh_survival_orders(scarce, 3)
	check(CityEconomy.find(scarce, committed["id"]) == committed and CityEconomy.reserved(scarce) <= scarce["treasury"], "rescue honors accepted escrow and cannot overdraw city treasury")

func survival_balance_test():
	for seed_value in [36, 77]:
		var game = new_game(seed_value)
		var initial = 0
		for city in game.world_stations.values():
			initial += int(city["population"])
		for tick in range(1, 121):
			for city in game.world_stations.values():
				CityEconomy.tick_city(city, tick)
				check(city["contracts"].size() <= 4 and CityEconomy.reserved(city) <= city["treasury"], "NPC contract capacity and funded settlements")
				check(city["population"] >= Survival.MIN_POPULATION and city["population"] <= Survival.housing(city), "population remains bounded")
				for item in city["market"]:
					check(int(city["market"][item]) >= 0, "no negative NPC inventory")
				var occupied = {}
				for order in city["contracts"]:
					check(not occupied.has(order["item"]), "no duplicate live request for same good")
					occupied[order["item"]] = true
		var population = 0
		var crises = 0
		for city in game.world_stations.values():
			population += int(city["population"])
			crises += 1 if Survival.status(city) == "危机" else 0
		check(population > int(initial * 0.6) and crises > 0, "120-tick no-player scenario generates crises without immediate world-wide collapse")

func test_layout():
	var game = new_game(36, true)
	var dest = game.add_car("standard")
	var uid = game.add_module("material")
	check(game.arrange_module(uid, dest), "auto install")
	var m = game.modules[uid]
	m["queue"] = [{"jobs": 2}]
	var workers = m["workers"]
	check(game.arrange_module(uid, dest, true) and m["rotated"], "rotate and fit")
	check(game.arrange_module(uid, game.cars[1]["uid"]), "direct transfer")
	check(m["workers"] == workers and m["queue"] == [{"jobs": 2}], "keep assignment")
	var snapshot = m.duplicate(true)
	game.phase = "travel"
	check(not game.arrange_module(uid, dest) and m == snapshot, "travel lock")
	game.phase = "station"
	for i in range(33):
		var other = game.add_module("material")
		if not game.arrange_module(other, dest):
			break
	check(not game.arrange_module(uid, dest) and m == snapshot, "full car atomic failure")

func test_production_flow():
	var game = new_game(36, true)
	var uid = game.production_order().filter(func(id): return game.modules[id]["id"] == "material")[0]
	var stock = {"iron_ore": 2, "coal": 1, "scrap": 2, "power": 10}
	var mixed = game.run_jobs(uid, stock, 0, 3)
	check(mixed.inputs == {"iron_ore": 2, "coal": 1, "scrap": 2}, "aggregate actual alternatives")
	check(mixed.outputs == {"steel": 4} and mixed.energy == 4 and mixed.blocked == "缺少原料", "partial batch exposes blocker")
	var stalled = game.run_jobs(uid, {"scrap": 2, "power": 0}, 0, 1)
	check(stalled.inputs.is_empty() and stalled.outputs.is_empty() and stalled.blocked.contains("电力"), "no phantom cargo")
	var calm = {"phase": 0, "name": "平静", "outside": 10, "rain": false, "freeze": false, "thaw": false}
	game.apply_tick(calm, true, 0)
	var snapshot = game.last_tick.duplicate(true)
	game.preview_production(uid)
	check(snapshot == game.last_tick and snapshot.flows[uid].count > 0, "forecast leaves history intact")
	var path = "user://test_v019_flow.save"
	var restored = new_game(77, true)
	check(game.save_campaign(path) and restored.load_campaign(path) and restored.last_tick == snapshot, "persist actual flows")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.apply_tick(calm, false, 0)
	check(game.last_tick.flows[uid].count == 0, "station clears previous production")

func test_industrial_building():
	var game = new_game(36, true)
	var car = game.cars[0].uid
	var uid = module_uid(game, "material")
	var origin = game.modules[uid].pos
	game.inventory.steel = 20
	game.inventory.polymer = 5
	game.inventory.structure = 3
	game.credits = 250
	check(game.extend_car(car, "length") and game.extend_car(car, "width"), "expand both axes")
	var cash = game.credits
	check(game.car_size(car) == Vector2i(10, 5) and game.modules[uid].pos == origin, "expansion retains layout")
	check(not game.extend_car(car, "length") and game.credits == cash and not game.extend_car(car, "id"), "extension validation")
	game.phase = "travel"
	check(not game.upgrade_machine(uid) and not game.extend_car(game.cars[1].uid, "width"), "station-only construction")
	game.phase = "station"
	check(game.upgrade_machine(uid) and game.upgrade_machine(uid) and not game.upgrade_machine(uid), "upgrade cap")
	check(game.batch_capacity(uid) == 2 and game.recipe_for(uid).output.steel == 3, "upgraded throughput and yield")
	var second = game.add_module("material")
	check(game.place_module(second, car, Vector2i(8, 0)), "new tiles usable")
	check(game.batch_capacity(uid) == 3 and game.recipe_for(second).output.steel == 2, "specialization without leaking upgrades")
	check(game.arrange_module(second, game.cars[1].uid) and game.batch_capacity(uid) == 2, "transfer removes grouping")
	game.uninstall_module(second)
	var mill = game.build_module("rolling")
	check(mill > 0 and game.arrange_module(mill, car), "rolling mill installed")
	var batch = game.run_jobs(mill, {"steel": 5, "power": 5}, 0, 1)
	check(batch.outputs == {"structure": 2}, "steel-only structure recipe")
	game.inventory.steel = 0
	game.inventory.iron_ore = 8
	game.inventory.coal = 4
	var plan = game.plan_stock("steel", 6)
	check(plan.steps.size() == 1 and plan.steps[0].jobs == 2 and plan.steps[0].capacity == 2, "planner applies machine upgrades")
	var path = "user://test_industrial_v20.save"
	var restored = new_game(77, true)
	check(game.save_campaign(path) and restored.load_campaign(path) and restored.car_size(car) == Vector2i(10, 5) and restored.modules[uid].level == 3, "persist upgrades")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.credits = 0
	check(not game.upgrade_machine(mill) and not game.extend_car(game.cars[1].uid, "length"), "reject unaffordable changes")

func test_dispatch():
	var game = new_game(36, true)
	var chem = module_uid(game, "chemical")
	var steel = module_uid(game, "material")
	var stock = {"power": 30, "quartz": 4, "crude": 4, "ice": 2}
	game.set_dispatch(chem, true, 2)
	game.set_stock_rule("glass", 1)
	game.set_stock_rule("water", 3)
	game.set_stock_rule("ice", 2, true)
	var flow = game.run_jobs(chem, stock, 0, 3)
	check(flow.count == 1 and flow.recipe_index == 1 and stock.glass == 1 and stock.ice == 2, "switch to feasible target and stop")
	check(game.run_jobs(chem, stock, 0, 3).status.contains("保底"), "reserve is protected")
	game.set_stock_rule("ice", 0, true)
	flow = game.run_jobs(chem, stock, 0, 3)
	check(flow.count == 2 and stock.water == 4 and game.modules[chem].recipe == 0, "whole batches without editing manual recipe")
	check(game.run_jobs(chem, stock, 0, 3).count == 0, "idle at target")
	stock.glass = 0
	check(game.run_jobs(chem, stock, 0, 3).count == 1, "resume after consumption")
	stock = {"power": 10, "ice": 1, "wood": game.cargo_capacity() - 1}
	check(game.run_jobs(chem, stock, 0, 1).status.contains("货舱") and stock.ice == 1, "full cargo stops net growth")
	stock.wood -= 1
	check(game.run_jobs(chem, stock, 0, 1).count == 1, "space restored")
	game.set_stock_rule("scrap", 2, true)
	game.set_stock_rule("steel", 2)
	game.set_dispatch(steel, true, 0)
	var other = game.add_module("material")
	check(game.arrange_module(other, game.cars[1].uid), "second producer installed")
	game.set_dispatch(other, true, 2)
	game.inventory.steel = 0
	game.inventory.scrap = 4
	game.inventory.iron_ore = 0
	game.inventory.ice = 2
	game.inventory.water = 0
	var calm = {"phase": 0, "name": "平静", "outside": 10, "rain": false, "freeze": false, "thaw": false}
	var before = game.inventory.duplicate()
	var predicted = game.simulate_tick(calm, true, 0, before.duplicate())
	check(game.inventory == before and predicted.results[other].count == 1 and predicted.results[steel].count == 0, "priority, preview isolation and shared target")
	game.apply_tick(calm, true, 0)
	check(game.last_tick.flows[chem].recipe_name == "融冰净水" and game.inventory == predicted.stock, "actual recipe and forecast agree")
	var path = "user://dispatch_test_22.save"
	var saved = new_game(77, true)
	check(game.save_campaign(path) and saved.load_campaign(path) and saved.stock_targets == game.stock_targets and saved.stock_floors == game.stock_floors and saved.modules[other].priority == 2, "persist dispatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var orders = new_game(36)
	orders.inventory.structure = 0
	orders.inventory.steel = 16
	orders.inventory.polymer = 8
	var assembly = module_uid(orders, "assembly")
	orders.set_dispatch(assembly, true, 0)
	check(orders.queue_stock("structure", 1), "initial stock queue")
	var oid = orders.station.order.id
	orders.accept_contract("start", oid)
	check(orders.queue_contract("start", oid), "contract can preempt stock")
	var tasks = orders.modules[assembly].queue
	check(tasks.size() == 2 and not tasks[0].key.begins_with("stock:") and tasks[1].key.begins_with("stock:"), "contract ahead of preserved stock queue")

func test_car_paths():
	var capacities = {"smelter": 100, "chemistry": 90, "electronics": 70, "food": 110, "light": 65, "standard": 120, "heavy": 200, "freight": 400, "workshop": 90}
	for kind in Data.CARRIAGES:
		var game = new_game(36, true)
		var uid = game.add_car(kind)
		var car = game.car_for(uid)
		var machine = module_uid(game, "material")
		check(game.arrange_module(machine, uid), "place before retrofit")
		var installed = game.modules[machine].duplicate(true)
		var base = game.batch_capacity(machine) - game.car_batch_bonus(machine)
		game.credits = 500
		for item in ["steel", "polymer", "structure", "board", "repair", "glass", "conductor"]:
			game.inventory[item] = 10
		var route = Data.car_route(car)
		var cash = game.credits
		check(not game.extend_car(uid, "final") and game.credits == cash, "skip blocked")
		for i in range(1, 4):
			var next = game.next_car_upgrade(uid)
			check(next == route[i], "preview matches upgrade")
			cash = game.credits
			var before = game.cargo_capacity()
			var materials = game.inventory.duplicate()
			game.phase = "travel"
			check(not game.extend_car(uid, next.step), "cannot upgrade in transit")
			game.phase = "station"
			check(game.extend_car(uid, next.step) and not game.extend_car(uid, next.step), "exactly one stage")
			check(game.credits == cash - next.cost.credits and game.car_size(uid) == next.size, "upgrade cost and size")
			for item in next.cost.materials:
				check(game.stock(item) == materials[item] - next.cost.materials[item], "upgrade material cost")
			check(game.cargo_capacity() - before == next.cargo - route[i - 1].cargo, "shared capacity increases")
			check(game.modules[machine] == installed, "layout and settings retained")
		check(game.next_car_upgrade(uid).is_empty() and Data.car_cargo(car) == capacities[kind], "terminal capacity")
		check(game.batch_capacity(machine) == base + (2 if kind == "smelter" else int(kind in ["heavy", "workshop"])), "factory bonus")
		var save = "user://car_upgrade_24.save"
		var loaded = new_game(77, true)
		check(game.save_campaign(save) and loaded.load_campaign(save) and Data.car_level(loaded.car_for(uid)) == 4 and loaded.cargo_capacity() == game.cargo_capacity(), "save upgraded train")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
		check(game.arrange_module(machine, game.cars[0].uid) and game.batch_capacity(machine) == base, "bonus follows carriage")
	var legacy = new_game(36, true)
	var old = legacy.cars[0]
	old["width"] = true
	check(Data.car_level(old) == 2 and legacy.next_car_upgrade(old.uid).step == "length", "legacy width-only route")
	check(legacy.extend_car(old.uid, "length") and legacy.car_size(old.uid) == Vector2i(10, 5), "preserve legacy width")
	legacy.inventory.board = 0
	legacy.inventory.structure = 0
	var cash = legacy.credits
	check(not legacy.extend_car(old.uid, "final") and legacy.credits == cash, "insufficient materials")

func test_specialty_cars():
	var pairs = {"smelter": ["material", "rolling"], "chemistry": ["chemical"], "electronics": ["precision"], "food": ["bio"]}
	for kind in pairs:
		for id in pairs[kind]:
			var game = new_game(36, true)
			game.credits = 500
			for item in Data.CARRIAGES[kind].materials:
				game.inventory[item] = 10
			var car = game.build_car(kind)
			check(car > 0, "specialty car can be built")
			for old in game.production_order():
				if game.role(old) == "production":
					game.adjust_worker(old, -10)
			var uid = game.add_module(id)
			check(game.arrange_module(uid, car), "install matching equipment")
			var baseline = game.modules[uid].workers
			check(baseline == 1 and game.batch_capacity(uid) == 2, "base specialty bonus")
			for i in range(3):
				var stage = game.next_car_upgrade(car)
				for item in stage.cost.materials:
					game.inventory[item] = 10
				check(game.extend_car(car, stage.step), "specialty upgrade")
				check(game.car_batch_bonus(uid) == (2 if i == 2 else 1), "stage-specific bonus")
			game.adjust_worker(uid, -1)
			check(game.batch_capacity(uid) == 0 and game.car_batch_bonus(uid) == 0, "unattended machines idle")
			game.adjust_worker(uid, 1)
			var recipe = game.recipe_for(uid)
			var product = recipe.output.keys()[0]
			game.inventory[product] = 0
			for item in recipe.input:
				game.inventory[item] = recipe.input[item] * 3
			game.industry_limit = 12
			game.inventory.power = game.power_capacity()
			var plan = game.plan_stock(product, recipe.output[product] * 3)
			check(not plan.steps.is_empty() and plan.steps[-1].capacity == 3, "planner uses specialty capacity")
			var preview = game.preview_production(uid)
			check(preview.count == 3, "forecast uses specialty capacity: " + id)
			game.depart(0)
			game.step()
			check(game.last_tick.flows[uid].count == preview.count and game.stock(product) == preview.count * recipe.output[product], "production agrees with forecast")
			game.run_to_station()
			check(game.arrange_module(uid, game.cars[0].uid) and game.car_batch_bonus(uid) == 0, "transfer clears specialty bonus")

func _initialize():
	test_specialty_cars()
	test_car_paths()
	test_dispatch()
	test_industrial_building()
	test_production_flow()
	test_layout()
	catalog_test()
	weather_test()
	hazard_test()
	thaw_test()
	world_test()
	mechanics_test()
	engine_test()
	industrial_economy_v14_test()
	regional_network_v15_test()
	market_logistics_v15_test()
	infrastructure_test()
	survival_v17_test()
	survival_balance_test()
	heat_and_alternatives()
	economy_test()
	contract_lifecycle_test()
	multilevel_test()
	cargo_logistics_test()
	city_development_test()
	capital_research_test()
	archive_test()
	for seed_value in [36, 2026, 77]:
		industrial_campaign(seed_value)
	print("V0.26.0 SMOKE ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
