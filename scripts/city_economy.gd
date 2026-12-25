extends RefCounted
## NPC cities own their market inventory, treasury and repeating contracts.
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
}

static func initialize(city: Dictionary, ordinal: int):
	var profile = PROFILES.get(city["kind"], PROFILES["贸易站"])
	city["city_type"] = profile["label"]
	city["products"] = profile["products"].duplicate()
	city["demand"] = profile["demand"].duplicate()
	city["population"] = 80 + ordinal * 4
	city["development"] = 1
	city["delivered"] = 0
	city["treasury"] = 240 + ordinal * 5
	city["order_serial"] = 0
	city["order"] = {}
	city["order_done"] = true
	city["next_order"] = 0
	city["land_price"] = 45 + ordinal % 4 * 5
	# Suppliers and buyers have different opening inventories.
	for id in city["products"]:
		city["market"][id] = maxi(3, int(city["market"].get(id, 0)))
	for id in city["demand"]:
		city["market"][id] = 0
	issue_order(city, 0)

static func issue_order(city: Dictionary, tick: int):
	if not city["order_done"] and not city["order"].is_empty():
		return
	if tick < int(city["next_order"]):
		return
	var chosen = ""
	var best_need = 0
	var demand: Array = city["demand"]
	var serial = int(city["order_serial"])
	for i in range(demand.size()):
		var id = demand[(i + serial) % demand.size()]
		var quantity = int(city["market"].get(id, 0))
		var deficit = maxi(0, 3 + int(city["development"]) - quantity) if quantity <= 1 else 0
		if deficit > best_need:
			chosen = id
			best_need = deficit
	if chosen == "":
		return
	var qty = mini(2 + int(city["development"]), best_need)
	var pay = (int(Data.ITEMS[chosen]["price"]) + 5) * qty + 10
	if int(city["treasury"]) < pay:
		return
	city["order_serial"] = serial + 1
	city["order"] = {"id": serial + 1, "item": chosen, "qty": qty, "pay": pay, "rep": 2,
		"issued": tick, "deadline": tick + 14 + int(city["development"]) * 2}
	city["order_done"] = false

static func reserved(city: Dictionary) -> int:
	return 0 if city["order_done"] or city["order"].is_empty() else int(city["order"]["pay"])

static func consume_and_produce(city: Dictionary):
	var market: Dictionary = city["market"]
	# Underground extraction and a small local grid are the NPC economy's sources.
	for id in city["raw"]:
		if int(market[id]) < 18:
			market[id] = mini(18, int(market[id]) + int(city["development"]))
	# Background merchant purchases supply a small city budget, not player resources.
	city["treasury"] = mini(1500, int(city["treasury"]) + 12 + 3 * int(city["development"]))
	market["power"] = mini(100, int(market["power"]) + 8)
	for product in city["products"]:
		var spec = WORKSHOPS[product]
		if int(market[product]) + int(spec["qty"]) > 18 or int(market["power"]) < int(spec["power"]):
			continue
		var fits = true
		for id in spec["input"]:
			if int(market[id]) < int(spec["input"][id]):
				fits = false
				break
		if fits:
			for id in spec["input"]:
				market[id] -= int(spec["input"][id])
			market["power"] -= int(spec["power"])
			market[product] += int(spec["qty"])
	for id in city["demand"]:
		market[id] = maxi(0, int(market[id]) - 1)

static func tick_city(city: Dictionary, tick: int):
	if not city["order_done"] and tick > int(city["order"]["deadline"]):
		city["order_done"] = true
		city["order"] = {}
		city["next_order"] = tick + 2
	if tick % PULSE == 0:
		consume_and_produce(city)
	issue_order(city, tick)

static func fulfill(city: Dictionary, tick: int):
	var order: Dictionary = city["order"]
	city["treasury"] -= int(order["pay"])
	city["market"][order["item"]] = mini(MARKET_LIMIT, int(city["market"][order["item"]]) + int(order["qty"]))
	city["delivered"] += 1
	city["development"] = mini(4, 1 + int(city["delivered"]) / 3)
	city["population"] += 3
	city["order_done"] = true
	city["next_order"] = tick + 3
