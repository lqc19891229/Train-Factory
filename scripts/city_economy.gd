extends RefCounted
## NPC cities own their market inventory, treasury and repeating contracts.
const Development = preload("res://scripts/city_development.gd")
const Survival = preload("res://scripts/city_survival.gd")
const Regions = preload("res://scripts/regions.gd")
const Data = preload("res://scripts/game_data.gd")
const MARKET_LIMIT = 40
const PULSE = 3

const PROFILES = {
	"矿业站": {"label": "矿冶城邦", "products": ["steel"], "demand": ["repair", "ration", "insulation"]},
	"农业站": {"label": "温室城邦", "products": ["water", "ration"], "demand": ["structure", "repair", "fuel_pack"]},
	"科研遗址": {"label": "科研城邦", "products": ["conductor", "board"], "demand": ["insulation", "ration", "battery"]},
	"能源站": {"label": "能源城邦", "products": ["refined_fuel", "fuel_pack"], "demand": ["repair", "board", "structure"]},
	"回收站": {"label": "回收城邦", "products": ["steel", "conductor"], "demand": ["repair", "fuel_pack", "ration"]},
	"废墟站": {"label": "拾荒城邦", "products": ["polymer", "steel"], "demand": ["repair", "insulation", "medkit"]},
	"贸易站": {"label": "贸易城邦", "products": ["polymer", "water"], "demand": ["structure", "battery", "medkit"]},
	"工业城市": {"label": "工业城邦", "products": ["polymer", "glass"], "demand": ["structure", "battery", "ration"]},
	"起点": {"label": "铁路港城邦", "products": ["steel", "water"], "demand": ["structure", "repair", "insulation"]},
	"区域终点": {"label": "新生枢纽城邦", "products": ["steel", "conductor"], "demand": ["structure", "insulation", "repair"]},
	"首府": {"label": "联邦首府", "products": ["water", "conductor"], "demand": ["structure", "repair", "insulation"]},
}
# Abstract NPC workshops, using finite local inputs. These are not player recipes.
const WORKSHOPS = {
	"steel": {"input": {"iron_ore": 1, "coal": 1}, "qty": 1, "power": 1},
	"water": {"input": {"ice": 1}, "qty": 2, "power": 1},
	"ration": {"input": {"biomass": 2, "water": 1}, "qty": 1, "power": 1},
	"conductor": {"input": {"ewaste": 1}, "qty": 1, "power": 1},
	"board": {"input": {"conductor": 1, "polymer": 1}, "qty": 1, "power": 1},
	"refined_fuel": {"input": {"crude": 1}, "qty": 2, "power": 1},
	"fuel_pack": {"input": {"refined_fuel": 2, "steel": 1}, "qty": 1, "power": 1},
	"polymer": {"input": {"plastic_scrap": 1}, "qty": 1, "power": 1},
	"glass": {"input": {"quartz": 1}, "qty": 1, "power": 1},
	"repair": {"input": {"steel": 1, "conductor": 1}, "qty": 1, "power": 2},
	"structure": {"input": {"steel": 2, "polymer": 1}, "qty": 1, "power": 2},
	"insulation": {"input": {"polymer": 2, "glass": 1}, "qty": 1, "power": 2},
	"battery": {"input": {"cell": 1, "conductor": 1, "polymer": 1}, "qty": 1, "power": 2},
	"medkit": {"input": {"biomass": 2, "water": 1, "polymer": 1}, "qty": 1, "power": 2},
}

static func initialize(city: Dictionary, ordinal: int):
	var profile = PROFILES.get(city["kind"], PROFILES["贸易站"])
	Regions.assign(city)
	city["city_type"] = profile["label"]
	city["products"] = profile["products"].duplicate()
	city["demand"] = profile["demand"].duplicate()
	city["power_received"] = 0
	city["power_generated"] = 0
	city["last_industry"] = {}
	city["contract_spending"] = 0
	city["imports"] = {}
	city["population"] = 80 + ordinal * 4
	city["development"] = 1
	city["delivered"] = 0
	city["treasury"] = 240 + ordinal * 5
	city["order_serial"] = 0
	city["contracts"] = []
	city["contract_history"] = []
	city["ordinal"] = ordinal
	city["order"] = {}
	city["order_done"] = true
	city["next_order"] = 0
	city["land_price"] = 45 + ordinal % 4 * 5
	Development.initialize(city)
	# Suppliers and buyers have different opening inventories.
	for id in city["products"]:
		city["market"][id] = maxi(3, int(city["market"].get(id, 0)))
	for id in city["demand"]:
		city["market"][id] = 0
	Survival.initialize(city)
	issue_order(city, 0)

const KINDS = {"industrial": "工业制造", "purchase": "普通采购", "input": "工业原料补给", "urgent": "紧急补给", "supply": "长期供应", "construction": "建材采购", "relief": "救援物资", "survival": "民生救援"}

static func sync_summary(city: Dictionary):
	city["order"] = {}
	for order in city["contracts"]:
		if order["state"] == "accepted":
			city["order"] = order
			break
	if city["order"].is_empty() and not city["contracts"].is_empty():
		city["order"] = city["contracts"][0]
	city["order_done"] = city["contracts"].is_empty()

static func find(city: Dictionary, id: int) -> Dictionary:
	for order in city.get("contracts", []):
		if order["id"] == id:
			return order
	return {}

## Demand comes from autonomous workshops plus the city's profile consumption.
## Targets are buffers, not free goods or additional consumption.
static func production_limit(city: Dictionary, item: String) -> int:
	return 18 + (int(city["development"]) - 1) * 4 + (4 if Regions.matches(city, item, Data.ITEMS) else 0)

static func batch_capacity(city: Dictionary, item: String) -> int:
	# Developed specialist cities process one extra batch of their own industry.
	var level = int(city["development"])
	var nominal = level + (1 if level >= 2 and Regions.matches(city, item, Data.ITEMS) else 0)
	# Essential workshops retain one batch of activity when labor is in crisis.
	return maxi(1 if item in ["water", "ration", "medkit", "refined_fuel"] else 0, nominal - Survival.labor_penalty(city))

static func requirements(city: Dictionary) -> Dictionary:
	var result = {}
	var level = int(city["development"])
	for product in city["products"]:
		var spec = WORKSHOPS[product]
		var space = maxi(0, production_limit(city, product) - int(city["market"].get(product, 0)))
		var batches = mini(batch_capacity(city, product), floori(float(space) / int(spec["qty"])))
		if batches == 0:
			continue
		for item in spec["input"]:
			if not result.has(item):
				result[item] = {"industrial": 0, "civil": 0, "uses": []}
			result[item]["industrial"] += int(spec["input"][item]) * batches
			result[item]["uses"].append(product)
	for item in city["demand"]:
		if item in Survival.ITEMS:
			continue
		if not result.has(item):
			result[item] = {"industrial": 0, "civil": 0, "uses": []}
		result[item]["civil"] = maxi(1, ceili(float(city["population"]) / 100.0))
	var household = Survival.needs(city)
	for item in ["ration", "water", "medkit"]:
		if not result.has(item):
			result[item] = {"industrial": 0, "civil": 0, "uses": []}
		result[item]["civil"] = household[item]
	for alert in Survival.shortages(city):
		var fuel = alert["item"]
		if fuel not in ["coal", "wood", "refined_fuel"]:
			continue
		if not result.has(fuel):
			result[fuel] = {"industrial": 0, "civil": 0, "uses": []}
		result[fuel]["heating_target"] = alert["target"]
	for item in result:
		var need = result[item]
		need["target"] = mini(MARKET_LIMIT, maxi(4 + level, (int(need["industrial"]) + int(need["civil"])) * 2 + level))
		if item in Survival.ITEMS:
			need["target"] = mini(MARKET_LIMIT, maxi(int(need["target"]), Survival.reserve(city, item) * Survival.BUFFER_PULSES))
		need["target"] = mini(MARKET_LIMIT, maxi(int(need["target"]), int(need.get("heating_target", 0))))
		need["stock"] = int(city["market"].get(item, 0))
		need["deficit"] = maxi(0, int(need["target"]) - int(need["stock"]))
	return result

static func outstanding(order: Dictionary) -> int:
	return int(order.get("qty", 0)) - int(order.get("delivered_qty", 0))

static func unpaid(order: Dictionary) -> int:
	return int(order.get("pay", 0)) - int(order.get("paid_current", 0))

static func payment_for(order: Dictionary, qty: int) -> int:
	# Cumulative integer settlement avoids rounding exploits on repeated partial deliveries.
	return floori(float(int(order["delivered_qty"]) + qty) * int(order["pay"]) / int(order["qty"])) - int(order["paid_current"])

static func issue_order(city: Dictionary, tick: int):
	if tick < int(city["next_order"]):
		return
	var needs = requirements(city)
	while city["contracts"].filter(func(order): return order["kind"] != "survival").size() < 2:
		var serial = int(city["order_serial"])
		var kinds = ["input", "urgent", "supply", "construction", "relief", "industrial"]
		var kind: String = "industrial" if serial == 0 else kinds[(serial - 1 + int(city["ordinal"])) % kinds.size()]
		var choices: Array = city["demand"].duplicate()
		if kind == "input":
			choices = []
			for item in needs:
				if int(needs[item]["industrial"]) > 0:
					choices.append(item)
		elif kind == "construction":
			choices = ["structure", "insulation", "repair"]
			if int(city["development"]) >= 2:
				choices.append_array(["board", "battery"])
		elif kind in ["urgent", "relief"]:
			choices = ["ration", "medkit", "water", "fuel_pack"]
		elif kind == "supply" and serial > 2:
			for item in needs:
				if int(needs[item]["industrial"]) > 0 and not choices.has(item):
					choices.append(item)
		var chosen = ""
		var best_need = 0
		# Opening offer remains readable; subsequent orders are ranked by current shortages.
		for i in range(choices.size()):
			var item: String = choices[(i + serial) % choices.size()]
			var occupied = false
			for live in city["contracts"]:
				if live["item"] == item:
					occupied = true
			if occupied:
				continue
			var target = int(needs.get(item, {}).get("target", 4 + int(city["development"]) * 2))
			var deficit = maxi(0, target - int(city["market"].get(item, 0)))
			if deficit > best_need:
				best_need = deficit
				chosen = item
		if chosen == "":
			# Do not deadlock a city's whole order generator when one category is fully stocked.
			kind = "input"
			for item in needs:
				var occupied = false
				for live in city["contracts"]:
					if live["item"] == item:
						occupied = true
				if not occupied and int(needs[item]["industrial"]) > 0 and int(needs[item]["deficit"]) > best_need:
					best_need = int(needs[item]["deficit"])
					chosen = item
			if chosen == "":
				break
		var level = int(city["development"])
		var qty = mini(2 + level * 2 - 1, best_need)
		var installments = 2 if kind == "supply" else 1
		var bonus = 10 if kind in ["urgent", "relief"] else 5
		var scarcity = mini(5, floori(float(best_need) / 2.0))
		var pay = (int(Data.ITEMS[chosen]["price"]) + bonus + scarcity) * qty + 10
		var funds = int(city["treasury"]) - reserved(city)
		# Smaller real orders may still be affordable when the full request is not.
		while qty > 0 and pay * installments > funds:
			qty -= 1
			pay = (int(Data.ITEMS[chosen]["price"]) + bonus + scarcity) * qty + 10
		if qty <= 0:
			break
		city["order_serial"] = serial + 1
		var duration = 9 + level if kind in ["urgent", "relief"] else (20 + level if kind == "supply" else 14 + level * 3)
		city["contracts"].append({"id": serial + 1, "item": chosen, "qty": qty, "pay": pay, "rep": 3 if kind in ["urgent", "relief", "construction"] else 2,
			"issued": tick, "deadline": tick + duration, "kind": kind, "state": "open", "remaining": installments,
			"installments": installments, "delivered_qty": 0, "paid_current": 0, "delivered_total": 0,
			"paid_total": 0, "target_stock": int(city["market"].get(chosen, 0)) + best_need,
			"reason": "工坊缺料" if kind == "input" else ("民生紧缺" if kind in ["urgent", "relief"] else "城邦库存补充")})
	sync_summary(city)

static func refresh_survival_orders(city: Dictionary, tick: int):
	var needs = Survival.shortages(city)
	var requested = {}
	for need in needs:
		requested[need["item"]] = need
	# Open offers can be withdrawn as stocks recover. Accepted commitments
	# remain binding, including their price, deadline, escrow, and queue.
	for order in city["contracts"].duplicate():
		if order["kind"] == "survival" and order["state"] == "open" and not requested.has(order["item"]):
			archive(city, order, "withdrawn")
	for need in needs:
		if city["contracts"].filter(func(order): return order["kind"] == "survival").size() >= 2:
			break
		var item = need["item"]
		# Unsigned routine orders may become a rescue offer; accepted orders never change.
		for order in city["contracts"].duplicate():
			if order["item"] == item and order["kind"] != "survival" and order["state"] == "open" and need["priority"] == 2:
				archive(city, order, "withdrawn")
		if city["contracts"].any(func(order): return order["item"] == item):
			continue
		var qty = mini(10, int(need["qty"]))
		var price = int(Data.ITEMS[item]["price"]) + (12 if need["priority"] == 2 else 7)
		var funds = int(city["treasury"]) - reserved(city)
		# Urgent rescue can release an unsigned ordinary offer's reservation,
		# never an accepted contract or an existing rescue promise.
		if funds < price + 10 and need["priority"] == 2:
			for order in city["contracts"].duplicate():
				if order["state"] == "open" and order["kind"] != "survival":
					archive(city, order, "withdrawn")
					funds = int(city["treasury"]) - reserved(city)
					if funds >= price + 10:
						break
		qty = mini(qty, maxi(0, floori(float(funds - 10) / price)))
		if qty <= 0:
			continue
		city["order_serial"] += 1
		city["contracts"].append({"id": city["order_serial"], "item": item, "qty": qty, "pay": price * qty + 10, "rep": 3,
			"issued": tick, "deadline": tick + (12 if need["priority"] == 2 else 17), "kind": "survival", "state": "open", "remaining": 1,
			"installments": 1, "delivered_qty": 0, "paid_current": 0, "delivered_total": 0, "paid_total": 0,
			"target_stock": need["target"], "reason": need["reason"], "priority": need["priority"]})
	sync_summary(city)

static func reserved(city: Dictionary) -> int:
	var total = 0
	for order in city.get("contracts", []):
		total += int(order["pay"]) * (int(order["remaining"]) - 1) + unpaid(order)
	return total

static func archive(city: Dictionary, order: Dictionary, status: String):
	order["was_accepted"] = order["state"] == "accepted"
	order["state"] = status
	city["contract_history"].append(order.duplicate(true))
	if city["contract_history"].size() > 12:
		city["contract_history"].pop_front()
	city["contracts"].erase(order)
	sync_summary(city)

static func consume_and_produce(city: Dictionary, tick: int = -1):
	if tick < 0:
		tick = int(city["survival"]["next_tick"])
	var market: Dictionary = city["market"]
	var report = {}
	city["last_extraction"] = {}
	# Underground extraction and a small local grid are the NPC economy's sources.
	for id in city["raw"]:
		var local_limit = production_limit(city, id)
		if int(market[id]) < local_limit:
			var before = int(market[id])
			market[id] = mini(local_limit, int(market[id]) + maxi(1, int(city["development"]) + (1 if Regions.matches(city, id, Data.ITEMS) else 0) - Survival.labor_penalty(city)))
			city["last_extraction"][id] = int(market[id]) - before
	# Background merchant purchases supply a small city budget, not player resources.
	city["treasury"] = mini(1500, int(city["treasury"]) + maxi(8, 12 + 3 * int(city["development"]) - 3 * Survival.labor_penalty(city)))
	# Conventional underground generators have limited capacity and consume fuel.
	for _batch in range(int(city["development"])):
		var generated = 0
		for fuel in Survival.FUELS:
			if int(market[fuel[0]]) >= int(fuel[1]) and int(market["power"]) + int(fuel[2]) <= 100:
				market[fuel[0]] -= int(fuel[1])
				generated = int(fuel[2])
				break
		if generated == 0:
			break
		market["power"] += generated
		city["power_generated"] = int(city.get("power_generated", 0)) + generated
	# Actual household supply is deducted before industries compete for power and water.
	Survival.community_supply(city, tick)
	Survival.consume(city, tick)
	for product in city["products"]:
		var spec = WORKSHOPS[product]
		var row = {"batches": 0, "output": 0, "missing": {}, "power_short": false, "full": false}
		report[product] = row
		# At higher tiers existing industry gains throughput without free output.
		for _batch in range(batch_capacity(city, product)):
			if int(market[product]) + int(spec["qty"]) > production_limit(city, product):
				row["full"] = true
				break
			if int(market["power"]) < int(spec["power"]):
				row["power_short"] = true
				break
			var fits = true
			for id in spec["input"]:
				if int(market[id]) < int(spec["input"][id]):
					fits = false
					row["missing"][id] = int(spec["input"][id]) - int(market[id])
			if not fits:
				break
			for id in spec["input"]:
				market[id] -= int(spec["input"][id])
			market["power"] -= int(spec["power"])
			market[product] += int(spec["qty"])
			row["batches"] += 1
			row["output"] += int(spec["qty"])
	city["last_industry"] = report
	for id in city["demand"]:
		if id not in Survival.ITEMS:
			market[id] = maxi(0, int(market[id]) - maxi(1, ceili(float(city["population"]) / 100.0)))

static func tick_city(city: Dictionary, tick: int) -> int:
	var missed = 0
	for order in city["contracts"].duplicate():
		if tick > int(order["deadline"]):
			if order["state"] == "accepted":
				missed += 1
			archive(city, order, "expired")
			city["next_order"] = tick + 2
	if tick % PULSE == 0 and tick > int(city["survival"]["last_tick"]):
		consume_and_produce(city, tick)
	city["survival"]["next_tick"] = tick + (PULSE - tick % PULSE)
	refresh_survival_orders(city, tick)
	issue_order(city, tick)
	return missed

static func fulfill(city: Dictionary, tick: int, order: Dictionary, qty: int) -> Dictionary:
	var payment = payment_for(order, qty)
	city["treasury"] -= payment
	city["market"][order["item"]] += qty
	city["contract_spending"] += payment
	city["imports"][order["item"]] = int(city["imports"].get(order["item"], 0)) + qty
	order["delivered_qty"] += qty
	order["paid_current"] += payment
	order["delivered_total"] += qty
	order["paid_total"] += payment
	var done = outstanding(order) == 0
	var finished = false
	if done:
		city["delivered"] += 1
		order["remaining"] -= 1
		if int(order["remaining"]) > 0:
			order["deadline"] = tick + 14 + int(city["development"])
			order["delivered_qty"] = 0
			order["paid_current"] = 0
		else:
			finished = true
			archive(city, order, "completed")
			city["next_order"] = tick + 3
	sync_summary(city)
	return {"pay": payment, "installment_done": done, "finished": finished}
