extends RefCounted
const Data = preload("res://scripts/game_data.gd")
const Economy = preload("res://scripts/city_economy.gd")
const Queue = preload("res://scripts/production_queue.gd")
const STEPS = {"accepted": "接一份合同", "produced": "行驶中生产", "arrived": "抵达下一站",
	"delivered": "交齐一期合同", "expanded": "扩建列车", "aided": "援建城邦"}

static func progress(game) -> Dictionary:
	var built = game.cars.size() > 2
	for car in game.cars:
		built = built or Data.car_level(car) > 1
	var aided = false
	for city in game.world_stations.values():
		if city.development > 1 or not city.development_progress.is_empty():
			aided = true
			break
	return {"accepted": game.guide.get("accepted", false) or game.trade_delivered > 0,
		"produced": game.guide.get("produced", false), "arrived": game.legs > 0,
		"delivered": game.trade_delivered > 0, "expanded": built, "aided": aided}

# Forecast train production only. Do not advance the world, spend inventory or consume live queues.
static func forecast(game, index: int) -> Dictionary:
	if not game.can_depart(index):
		return {}
	var sim = game.get_script().new()
	for key in ["engine_mode", "unlocked_techs", "industry_limit", "heat_budget", "crew_health", "wetness", "icing", "shipments", "stock_floors", "stock_targets"]:
		sim.set(key, game.get(key))
	sim.modules = game.modules.duplicate(true)
	sim.cars = game.cars.duplicate(true)
	sim.inventory = game.inventory.duplicate()
	var jobs = 0
	for tick in game.route_schedule(index):
		var outcome = sim.simulate_tick(tick.weather, true, 0, sim.inventory, tick.cost)
		if outcome.health <= 0:
			return {}
		sim.inventory = outcome.stock
		sim.crew_health = outcome.health
		sim.wetness = outcome.wet
		sim.icing = outcome.ice
		jobs += outcome.jobs
		for car in sim.cars:
			car.temp = outcome.temps[car.uid]
		for uid in outcome.results:
			if sim.role(uid) == "production":
				Queue.consume(sim.modules[uid], outcome.results[uid].count)
	return {"stock": sim.inventory, "jobs": jobs}

static func suggestion(game) -> Dictionary:
	if game.phase != "station":
		return {}
	var best = {}
	var rank = -1
	for i in range(-1, game.routes.size()):
		var city = game.station if i == -1 else game.routes[i].station
		var ticks = 0 if i == -1 else game.route_duration(i)
		var estimate = {"stock": game.inventory, "jobs": 0} if i == -1 else forecast(game, i)
		if estimate.is_empty():
			continue
		for order in city.contracts:
			var qty = Economy.outstanding(order)
			if order.deadline < game.clock + ticks or qty <= 0 or estimate.stock.get(order.item, 0) < qty:
				continue
			if i == -1 and (game.current_weather().fatal or city.market.get(order.item, 0) + qty > Economy.MARKET_LIMIT or city.treasury < Economy.payment_for(order, qty)):
				continue
			var score = (1000 if order.state == "accepted" else 0) + (100 if i == -1 else 0) - ticks
			if score > rank or best.is_empty():
				rank = score
				best = {"route": i, "city": city.id, "id": order.id, "item": order.item, "qty": qty,
					"ticks": ticks, "held": estimate.stock[order.item], "accepted": order.state == "accepted"}
	return best

static func practice_route(game) -> Dictionary:
	var result = {}
	for i in range(game.routes.size()):
		var estimate = forecast(game, i)
		if estimate.get("jobs", 0) > result.get("jobs", 0):
			result = {"route": i, "jobs": estimate.jobs, "name": game.routes[i].station.name}
	return result
