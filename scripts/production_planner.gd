extends RefCounted
const Data = preload("res://scripts/game_data.gd")
const EngineCore = preload("res://scripts/perpetual_engine.gd")
const City = preload("res://scripts/city_economy.gd")

static func distance(world, start: String, target: String, engine_mode: String = "normal", game = null) -> int:
	var remaining = world.nodes.keys()
	var dist = {start: 0}
	while not remaining.is_empty():
		var here = ""
		var best = 999
		for id in remaining:
			if int(dist.get(id, 999)) < best:
				here = id
				best = int(dist[id])
		if here == "" or here == target:
			return best
		remaining.erase(here)
		for edge in world.adjacent(here):
			var next: String = edge["id"]
			var base_ticks = int(edge["ticks"]) if game == null else game.rail_base_ticks(here, next)
			if base_ticks > 0:
				dist[next] = mini(int(dist.get(next, 999)), best + EngineCore.duration(engine_mode, base_ticks))
	return 999

static func value(parts: Dictionary) -> int:
	var total = 0
	for id in parts:
		total += int(Data.ITEMS[id]["price"]) * int(parts[id])
	return total

# Allocate a single stock ledger across all branches. Planned surplus is
# separate from physical stock so it is not counted twice in opportunity cost.
static func add_amount(target: Dictionary, item: String, qty: int):
	if qty > 0:
		target[item] = int(target.get(item, 0)) + qty

static func consume_existing(state: Dictionary, item: String, qty: int) -> int:
	var surplus = mini(qty, int(state["surplus"].get(item, 0)))
	state["surplus"][item] = int(state["surplus"].get(item, 0)) - surplus
	qty -= surplus
	var held = mini(qty, int(state["stock"].get(item, 0)))
	state["stock"][item] = int(state["stock"].get(item, 0)) - held
	add_amount(state["used"], item, held)
	state["cost"] += held * int(Data.ITEMS[item]["price"])
	return qty - held

static func recipe_energy(game, owner, module: Dictionary, recipe: Dictionary, on_train: bool) -> int:
	if not on_train:
		return owner.recipe_energy(recipe, module["id"], game.unlocked_techs)
	var energy = int(recipe["energy"])
	for tech in game.unlocked_techs:
		if Data.TECHS[tech]["module"] == module["id"]:
			return maxi(1, energy - 1) if energy > 0 else 0
	return energy

static func score(state: Dictionary) -> int:
	var time = 0
	for step in state["steps"]:
		time += ceili(float(step["jobs"]) / int(step["capacity"]))
	return value(state["missing"]) * 100 + int(state["cost"]) + time * 3

static func expand(game, owner, state: Dictionary, item: String, qty: int, visiting: Array, on_train: bool) -> Dictionary:
	var needed = consume_existing(state, item, qty)
	if needed == 0:
		return state
	var best: Dictionary = {}
	var best_score = 2147483647
	if not visiting.has(item) and visiting.size() < 6:
		var chain = visiting.duplicate()
		chain.append(item)
		for uid in owner.modules:
			var module = owner.modules[uid]
			var spec = Data.MODULES[module["id"]]
			# Automatic manufacturing does not dismantle finished products.
			if module["car_uid"] == -1 or spec["role"] != "production" or module["id"] == "recovery" or not module["enabled"] or int(module["workers"]) <= 0:
				continue
			for ri in range(spec["recipes"].size()):
				var recipe = game.industrial_recipe(uid, ri) if on_train else spec["recipes"][ri]
				var output = int(recipe["output"].get(item, 0))
				if output <= 0:
					continue
				var jobs = ceili(float(needed) / output)
				var energy = recipe_energy(game, owner, module, recipe, on_train) * jobs
				var plans = Data.material_plans(recipe)
				for mode in range(plans.size()):
					var inputs = {}
					var candidate = state.duplicate(true)
					for material in plans[mode]["input"]:
						inputs[material] = int(plans[mode]["input"][material]) * jobs
						candidate = expand(game, owner, candidate, material, inputs[material], chain, on_train)
					var outputs = {}
					for product in recipe["output"]:
						outputs[product] = int(recipe["output"][product]) * jobs
						add_amount(candidate["surplus"], product, int(outputs[product]) - (needed if product == item else 0))
					candidate["energy"] += energy
					candidate["cost"] += energy * int(Data.ITEMS["power"]["price"])
					candidate["steps"].append({"uid": uid, "recipe": ri, "mode": mode, "jobs": jobs, "item": item,
						"inputs": inputs, "outputs": outputs, "energy": energy, "workers": int(module["workers"]), "capacity": game.batch_capacity(uid) if on_train else int(module["workers"]),
						"source": spec["name"] + " #" + str(uid), "recipe_name": recipe["name"], "material_name": plans[mode]["name"]})
					var candidate_score = score(candidate)
					if candidate_score < best_score:
						best_score = candidate_score
						best = candidate
	if not best.is_empty():
		return best
	# Unsupported/unavailable intermediate becomes a purchase or transfer requirement.
	add_amount(state["missing"], item, needed)
	state["cost"] += needed * int(Data.ITEMS[item]["price"])
	return state

## Offer a price-aware, bounded shopping list. Prices and availability are a
## snapshot, not reservations, route forecasts or automatic transactions.
static func procurement(game, missing: Dictionary, origin: String) -> Dictionary:
	var suggestions = []
	var unable = {}
	var cash = 0
	var distances = {}
	for city_id in game.world_stations:
		distances[city_id] = distance(game.world, origin, city_id, game.engine_mode, game)
	for item in missing:
		var left = int(missing[item])
		var candidates = []
		for city_id in game.world_stations:
			var available = game.market_available(city_id, item)
			if available <= 0:
				continue
			var qty = mini(left, available)
			var quote = game.market_quote(city_id, item, qty, true)
			candidates.append({"city": city_id, "available": available, "score": float(quote + 2 * int(distances[city_id])) / qty})
		candidates.sort_custom(func(a,b): return a["score"] < b["score"] if a["score"] != b["score"] else a["city"] < b["city"])
		for candidate in candidates:
			if left == 0:
				break
			var qty = mini(left, int(candidate["available"]))
			var price = game.market_quote(candidate["city"], item, qty, true)
			suggestions.append({"city": candidate["city"], "item": item, "qty": qty, "cost": price, "distance": distances[candidate["city"]]})
			cash += price
			left -= qty
		if left > 0:
			unable[item] = left
	return {"sources": suggestions, "cash": cash, "unavailable": unable}

static func stock_plan(game, item: String, quantity: int, location: String) -> Dictionary:
	if not item in Data.MATERIALS + Data.GOODS or quantity <= 0 or quantity > 30 or (location != "train" and not game.outposts.has(location)):
		return {}
	var origin: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var target: String = origin if location == "train" else location
	var order = {"item": item, "qty": quantity, "pay": 0, "remaining": 1, "id": -1, "deadline": -1, "stock_plan": true}
	return plan_order(game, target, order, location)

static func plan(game, city_id: String, id: int, location: String) -> Dictionary:
	var order: Dictionary = game.contract(city_id, id)
	if order.is_empty() or (location != "train" and not game.outposts.has(location)):
		return {}
	return plan_order(game, city_id, order, location)

static func plan_order(game, city_id: String, order: Dictionary, location: String) -> Dictionary:
	var on_train = location == "train"
	var owner = game if on_train else game.outposts[location]
	var origin: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var remaining = game.remaining if game.phase == "travel" else 0
	var travel: int = remaining + distance(game.world, origin, city_id, game.engine_mode, game)
	if not on_train:
		travel = remaining + distance(game.world, origin, location, game.engine_mode, game) + distance(game.world, location, city_id, game.engine_mode, game)
	if order.get("stock_plan", false):
		travel = 0
	var weather_eta = -2
	if on_train and not order.get("stock_plan", false):
		var safe = game.rail_plan(city_id)
		weather_eta = int(safe["eta"]) if safe["found"] else -1
	var item: String = order["item"]
	var target_qty = City.outstanding(order)
	var held: int = owner.stock(item)
	var key: String = "stock:" + location + ":" + item if order.get("stock_plan", false) else city_id + ":" + str(order["id"]) + ":" + str(order["remaining"])
	var queued = false
	var locations = [game.modules]
	for base in game.outposts.values():
		locations.append(base.modules)
	for list in locations:
		for module in list.values():
			for task in module.get("queue", []):
				if task["key"] == key:
					queued = true
	var available: Dictionary = owner.inventory.duplicate()
	if on_train:
		for resource in game.stock_floors:
			if resource != item:
				available[resource] = maxi(0, int(available.get(resource, 0)) - game.stock_floors[resource])
	# Existing queue inputs are a conservative claim against current stock.
	# Their future outputs are not treated as already available.
	for module in owner.modules.values():
		var recipes: Array = Data.MODULES[module["id"]]["recipes"]
		for task in module.get("queue", []):
			if task["key"] == key:
				continue
			var materials = Data.material_plans(recipes[task["recipe"]])[task["mode"]]["input"]
			for material in materials:
				available[material] = maxi(0, int(available.get(material, 0)) - int(materials[material]) * int(task["remaining"]))
	var needed = maxi(0, target_qty - int(available.get(item, 0)))
	var state = expand(game, owner, {"stock": available, "surplus": {}, "used": {}, "missing": {}, "energy": 0, "cost": 0, "steps": []}, item, target_qty, [], on_train)
	var steps: Array = state["steps"]
	var serial_ticks = 0
	var waiting = 0
	var loads = {}
	var bottleneck = ""
	var peak = -1
	var visited_modules = []
	var total_jobs = 0
	var power_blocked = false
	var grid_budget = maxi(0, mini(game.industry_limit, game.engine_output() - game.traction_draw() - game.heat_budget)) if on_train else 0
	for i in range(steps.size()):
		var step: Dictionary = steps[i]
		step["stage"] = i
		total_jobs += int(step["jobs"])
		var uid = step["uid"]
		var module = owner.modules[uid]
		var throughput = int(step["capacity"])
		if on_train:
			var per_job = maxi(1, ceili(float(step["energy"]) / int(step["jobs"])))
			throughput = mini(throughput, floori(float(grid_budget) / per_job))
			if throughput == 0:
				power_blocked = true
		step["jobs_per_tick"] = throughput
		var turns = ceili(float(step["jobs"]) / maxi(1, throughput))
		step["ticks"] = turns
		serial_ticks += turns
		loads[uid] = int(loads.get(uid, 0)) + turns
		if not visited_modules.has(uid):
			visited_modules.append(uid)
			for task in module.get("queue", []):
				waiting += ceili(float(task["remaining"]) / maxi(1, int(step["capacity"])))
		if int(loads[uid]) > peak:
			peak = int(loads[uid])
			bottleneck = step["source"]
	var ticks = serial_ticks + waiting
	var delivery_ticks = maxi(travel, ticks) if on_train else travel + ticks
	var transport = maxi(travel, ticks) * 2 if on_train else travel * 2
	var purchase_origin = origin if on_train else location
	var shopping = procurement(game, state["missing"], purchase_origin) if not state["missing"].is_empty() else {"sources": [], "cash": 0, "unavailable": {}}
	# Existing inventory is valued at catalog price, and uncovered quantities
	# at catalog price only as a clearly indicated estimate; purchased items use
	# actual marginal market quotations. Eternal core energy has no cash cost.
	var cost = value(state["used"]) + int(shopping["cash"]) + value(shopping["unavailable"]) + (0 if on_train else int(state["energy"]) * int(Data.ITEMS["power"]["price"]))
	var result = {"key": key, "target": target_qty, "pay": City.unpaid(order), "procurement": shopping, "power_blocked": power_blocked, "grid_budget": grid_budget, "held": held, "needed": needed, "available_held": int(available.get(item, 0)), "travel": travel, "weather_eta": weather_eta,
		"cost": cost, "transport": transport, "eta": delivery_ticks, "jobs": 0, "total_jobs": total_jobs,
		"missing": state["missing"], "inputs": state["used"], "surplus": state["surplus"], "energy": state["energy"], "steps": steps,
		"ticks": ticks, "waiting": waiting, "bottleneck": bottleneck, "bottleneck_ticks": maxi(0, peak),
		"can_queue": not queued and not steps.is_empty(), "queued": queued, "source": "库存 / 采购"}
	if not steps.is_empty():
		result.merge(steps.back(), false)
		# Backwards-compatible top-level fields refer to the terminal stage.
		result["jobs"] = steps.back()["jobs"]
		result["source"] = steps.back()["source"]
		result["inputs"] = state["used"]
		result["energy"] = state["energy"]
		result["ticks"] = ticks
	result["profit"] = City.unpaid(order) - int(result["cost"]) - int(result["transport"])
	result["slack"] = 0 if order.get("development_project", false) or order.get("stock_plan", false) else int(order["deadline"]) - game.clock - int(result["eta"])
	return result
