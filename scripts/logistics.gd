extends RefCounted
## Repeating physical consignments; cargo in transit lives in the manifest,
## not in the production/market inventory.
const Data = preload("res://scripts/game_data.gd")
const Planner = preload("res://scripts/production_planner.gd")
const MAX_PLANS = 12

static func can_create(game, source: String, target: String, item: String, quantity: int) -> bool:
	if game.phase == "ended" or not game.outposts.has(source) or not game.outposts.has(target) or source == target or not Data.ITEMS.has(item) or item == "power" or quantity < 1 or quantity > 30 or game.shipments.size() >= MAX_PLANS:
		return false
	for plan in game.shipments:
		if plan["source"] == source and plan["target"] == target and plan["item"] == item:
			return false
	return true

static func service(game) -> int:
	if game.phase != "station":
		return 0
	var here: String = game.station["id"]
	var moved = 0
	# Unload first to free train capacity. Only the intended destination receives freight.
	for plan in game.shipments:
		if not plan["enabled"] or plan["target"] != here or int(plan["onboard"]) <= 0:
			continue
		var base = game.outposts[here]
		var qty = mini(int(plan["onboard"]), base.cargo_free())
		if qty <= 0:
			continue
		base.inventory[plan["item"]] += qty
		plan["onboard"] -= qty
		plan["delivered"] += qty
		moved += qty
		game.record("物流 #%d 卸货 %s ×%d · %s" % [plan["id"], Data.item_name(plan["item"]), qty, game.station["name"]])
	for plan in game.shipments:
		if not plan["enabled"] or plan["source"] != here:
			continue
		var base = game.outposts[here]
		var qty = mini(int(plan["qty"]) - int(plan["onboard"]), mini(base.stock(plan["item"]), game.cargo_free()))
		if qty <= 0:
			continue
		base.inventory[plan["item"]] -= qty
		plan["onboard"] += qty
		moved += qty
		game.record("物流 #%d 装货 %s ×%d · %s" % [plan["id"], Data.item_name(plan["item"]), qty, game.station["name"]])
	return moved

static func suggestion(game, plan: Dictionary) -> Dictionary:
	var target: String = plan["target"] if int(plan["onboard"]) > 0 else plan["source"]
	var here: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var result = {"target": target, "distance": Planner.distance(game.world, here, target, game.engine_mode) + (game.remaining if game.phase == "travel" else 0), "route": -1}
	if here == target or game.phase != "station":
		return result
	var best = 999
	for i in range(game.routes.size()):
		if not game.forecast_route(i)["safe"]:
			continue
		var route = game.routes[i]
		var ticks = game.route_duration(i) + Planner.distance(game.world, route["station"]["id"], target, game.engine_mode)
		if ticks < best:
			best = ticks
			result["route"] = i
	return result
