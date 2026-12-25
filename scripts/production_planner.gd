extends RefCounted
const Data = preload("res://scripts/game_data.gd")
const City = preload("res://scripts/city_economy.gd")

static func distance(world, start: String, target: String) -> int:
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
			dist[next] = mini(int(dist.get(next, 999)), best + int(edge["ticks"]))
	return 999

static func value(parts: Dictionary) -> int:
	var total = 0
	for id in parts:
		total += int(Data.ITEMS[id]["price"]) * int(parts[id])
	return total

static func plan(game, city_id: String, id: int, location: String) -> Dictionary:
	var order: Dictionary = game.contract(city_id, id)
	if order.is_empty() or (location != "train" and not game.outposts.has(location)):
		return {}
	var on_train = location == "train"
	var owner = game if on_train else game.outposts[location]
	var origin: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var remaining = game.remaining if game.phase == "travel" else 0
	var travel: int = remaining + distance(game.world, origin, city_id)
	if not on_train:
		travel = remaining + distance(game.world, origin, location) + distance(game.world, location, city_id)
	var item: String = order["item"]
	var held: int = owner.stock(item)
	var needed: int = maxi(0, int(order["qty"]) - held)
	var key: String = city_id + ":" + str(id) + ":" + str(order["remaining"])
	var queued = false
	# A contract installment can have only one outstanding queue, even across factories.
	var locations = [game.modules]
	for base in game.outposts.values():
		locations.append(base.modules)
	for list in locations:
		for module in list.values():
			for task in module.get("queue", []):
				if task["key"] == key:
					queued = true
	var result = {"held": held, "needed": needed, "travel": travel, "cost": int(order["qty"]) * int(Data.ITEMS[item]["price"]), "transport": travel * 2,
		"eta": travel, "jobs": 0, "missing": {}, "inputs": {}, "can_queue": false, "queued": queued, "source": "库存 / 采购"}
	if needed > 0:
		var best_score = 1000000
		for uid in owner.modules:
			var module = owner.modules[uid]
			var spec = Data.MODULES[module["id"]]
			if module["car_uid"] == -1 or spec["role"] != "production":
				continue
			for recipe_index in range(spec["recipes"].size()):
				var recipe = spec["recipes"][recipe_index]
				var output = int(recipe["output"].get(item, 0))
				if output <= 0:
					continue
				var jobs = ceili(float(needed) / output)
				var energy = int(recipe["energy"])
				for tech in game.unlocked_techs:
					if Data.TECHS[tech]["module"] == module["id"]:
						energy = maxi(1, energy - 1)
						break
				var plans = Data.material_plans(recipe)
				for mode in range(plans.size()):
					var inputs = {}
					var missing = {}
					for material in plans[mode]["input"]:
						inputs[material] = int(plans[mode]["input"][material]) * jobs
						if owner.stock(material) < inputs[material]:
							missing[material] = inputs[material] - owner.stock(material)
					var waiting = 0
					for task in module.get("queue", []):
						waiting += int(task["remaining"])
					var workers = int(module["workers"])
					var ticks = ceili(float(waiting + jobs) / maxi(1, workers))
					var cost = value(inputs) + energy * jobs * int(Data.ITEMS["power"]["price"]) + mini(held, int(order["qty"])) * int(Data.ITEMS[item]["price"])
					var score = value(missing) * 100 + cost + ticks * 3 + (10000 if workers <= 0 or not module["enabled"] else 0)
					if score >= best_score:
						continue
					best_score = score
					result.merge({"uid": uid, "recipe": recipe_index, "mode": mode, "jobs": jobs, "inputs": inputs, "missing": missing,
						"energy": energy * jobs, "cost": cost, "ticks": ticks, "waiting": waiting, "workers": workers,
						"source": spec["name"] + " #" + str(uid), "recipe_name": recipe["name"], "material_name": plans[mode]["name"],
						"can_queue": not queued and module["enabled"] and workers > 0}, true)
		if result.has("uid"):
			# An on-train factory needs moving ticks; no free production at a station.
			var delivery_ticks = travel
			if on_train and travel < int(result["ticks"]):
				# Minimum extra running turns (actual loop or detour may be longer).
				delivery_ticks = int(result["ticks"])
			result["transport"] = delivery_ticks * 2
			result["eta"] = maxi(delivery_ticks, int(result["ticks"])) if on_train else travel + int(result["ticks"])
	result["profit"] = int(order["pay"]) - int(result["cost"]) - int(result["transport"])
	result["slack"] = int(order["deadline"]) - game.clock - int(result["eta"])
	return result
