extends RefCounted
## Repeating physical consignments; cargo in transit is isolated from production.
const Data = preload("res://scripts/game_data.gd")
const City = preload("res://scripts/city_economy.gd")
const Planner = preload("res://scripts/production_planner.gd")
const MAX_PLANS = 12

static func valid_endpoint(game, city: String, kind: String) -> bool:
	return game.world_stations.has(city) and (kind == "market" or (kind == "base" and game.outposts.has(city)) or (kind == "depot" and game.depots.has(city)))

static func can_create(game, source: String, target: String, item: String, quantity: int, source_kind: String = "base", target_kind: String = "base", max_buy: int = 0, min_sell: int = 0) -> bool:
	if game.phase == "ended" or not valid_endpoint(game, source, source_kind) or not valid_endpoint(game, target, target_kind) or source == target or not Data.ITEMS.has(item) or item == "power" or quantity < 1 or quantity > 30 or game.shipments.size() >= MAX_PLANS:
		return false
	if (source_kind == "market" and (max_buy < 1 or max_buy > 100)) or (target_kind == "market" and (min_sell < 1 or min_sell > 100)):
		return false
	for plan in game.shipments:
		if plan["source"] == source and plan["target"] == target and plan["item"] == item and plan["source_kind"] == source_kind and plan["target_kind"] == target_kind:
			return false
	return true

static func source_available(game, city: String, kind: String, item: String) -> int:
	if kind == "depot":
		return game.depot_stock(city, item)
	return game.outposts[city].stock(item) if kind == "base" else game.market_available(city, item)

static func target_space(game, city: String, kind: String, item: String) -> int:
	if kind == "depot":
		return game.depot_free(city)
	return game.outposts[city].cargo_free() if kind == "base" else maxi(0, City.MARKET_LIMIT - int(game.world_stations[city]["market"][item]))

static func market_buy_qty(game, plan: Dictionary, limit: int) -> int:
	var max_qty = mini(limit, game.market_available(plan["source"], plan["item"]))
	var previous = 0
	var valid = 0
	for qty in range(1, max_qty + 1):
		var quote = game.market_quote(plan["source"], plan["item"], qty, true)
		if quote > game.credits or quote - previous > int(plan["max_buy"]):
			break
		valid = qty
		previous = quote
	return valid

static func market_sell_qty(game, plan: Dictionary, limit: int) -> int:
	var city = game.world_stations[plan["target"]]
	var max_qty = mini(limit, target_space(game, plan["target"], "market", plan["item"]))
	var funds = int(city["treasury"]) - City.reserved(city)
	var previous = 0
	var valid = 0
	for qty in range(1, max_qty + 1):
		var quote = game.market_quote(plan["target"], plan["item"], qty, false)
		if quote > funds or quote - previous < int(plan["min_sell"]):
			break
		valid = qty
		previous = quote
	return valid

static func service(game) -> int:
	if game.phase != "station" or game.current_weather()["fatal"]:
		return 0
	var here: String = game.station["id"]
	var moved = 0
	# Unload before loading; only the destination receives the freight.
	for plan in game.shipments:
		if not plan["enabled"] or plan["target"] != here or int(plan["onboard"]) <= 0:
			continue
		var qty = mini(int(plan["onboard"]), target_space(game, here, plan["target_kind"], plan["item"]))
		if plan["target_kind"] == "market":
			qty = market_sell_qty(game, plan, qty)
		if qty <= 0:
			plan["status"] = "目的地容量、资金或售价不满足"
			continue
		plan["onboard"] -= qty
		if plan["target_kind"] == "base":
			game.outposts[here].inventory[plan["item"]] += qty
		elif plan["target_kind"] == "depot":
			game.depots[here][plan["item"]] += qty
		else:
			# The consignment already occupies cargo slots. Move it into ordinary
			# stock only for the synchronous, actual sale, then verify settlement.
			game.change_stock(plan["item"], qty)
			if not game.can_sell(plan["item"], qty):
				game.change_stock(plan["item"], -qty)
				plan["onboard"] += qty
				continue
			var pay = game.trade_quote(plan["item"], qty, false)
			game.sell(plan["item"], qty)
			plan["earned"] += pay
		plan["delivered"] += qty
		if int(plan["onboard"]) == 0:
			plan["trips"] += 1
		plan["status"] = "已卸货"
		moved += qty
		game.record("物流 #%d 卸货 %s ×%d · %s" % [plan["id"], Data.item_name(plan["item"]), qty, game.station["name"]])
	for plan in game.shipments:
		if not plan["enabled"] or plan["source"] != here:
			continue
		var qty = mini(int(plan["qty"]) - int(plan["onboard"]), mini(source_available(game, here, plan["source_kind"], plan["item"]), game.cargo_free()))
		if plan["source_kind"] == "market":
			qty = market_buy_qty(game, plan, qty)
		if qty <= 0:
			if int(plan["onboard"]) < int(plan["qty"]):
				plan["status"] = "源库存、货舱、资金或买价不满足"
			continue
		if plan["source_kind"] == "base":
			game.outposts[here].inventory[plan["item"]] -= qty
		elif plan["source_kind"] == "depot":
			game.depots[here][plan["item"]] -= qty
		else:
			if not game.can_buy(plan["item"], qty):
				continue
			var pay = game.trade_quote(plan["item"], qty, true)
			game.buy(plan["item"], qty)
			game.change_stock(plan["item"], -qty)
			plan["spent"] += pay
		plan["onboard"] += qty
		plan["status"] = "已装货"
		moved += qty
		game.record("物流 #%d 装货 %s ×%d · %s" % [plan["id"], Data.item_name(plan["item"]), qty, game.station["name"]])
	return moved

static func suggestion(game, plan: Dictionary) -> Dictionary:
	var target: String = plan["target"] if int(plan["onboard"]) > 0 else plan["source"]
	var here: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var result = game.rail_plan(target).duplicate(true)
	result["distance"] = Planner.distance(game.world, here, target, game.engine_mode, game) + (game.remaining if game.phase == "travel" else 0)
	return result
