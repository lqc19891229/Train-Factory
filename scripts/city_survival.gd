extends RefCounted
## Population and basic public services in autonomous underground settlements.
const Weather = preload("res://scripts/weather.gd")
const ITEMS = ["ration", "water", "power", "medkit"]
const LABELS = {"ration": "食品", "water": "净水", "power": "供暖电力", "medkit": "医疗"}
const MIN_POPULATION = 20
const BUFFER_PULSES = 3
const PULSE = 3
const MEDICAL_INTERVAL = 9
const FUELS = [["coal", 1, 5], ["wood", 2, 5], ["refined_fuel", 1, 7]]

static func initialize(city: Dictionary):
	city["survival"] = {"health": 100, "stability": 100, "housing_base": int(city["population"]) + 30,
		"good_streak": 0, "crisis_streak": 0, "births": 0, "losses": 0, "last_change": 0,
		"last": {}, "community": {}, "last_tick": -1, "next_tick": PULSE}
	var demand = needs(city, PULSE)
	# Starting emergency supplies are finite; trading cannot sell the next pulse's reserve.
	for item in ["ration", "water", "medkit"]:
		city["market"][item] = maxi(int(city["market"][item]), (medical_dose(city) if item == "medkit" else int(demand[item])) * 5 + 2)
	city["market"]["power"] = maxi(int(city["market"]["power"]), int(demand["power"]) * 3)

static func housing(city: Dictionary) -> int:
	return int(city["survival"]["housing_base"]) + (int(city["development"]) - 1) * 50

static func medical_dose(city: Dictionary) -> int:
	return maxi(1, ceili(float(city["population"]) / 180))

static func needs(city: Dictionary, tick: int = -1) -> Dictionary:
	var pop = int(city["population"])
	if tick < 0:
		tick = int(city["survival"]["next_tick"])
	var weather = Weather.at(city, tick)
	var extra = 2 if weather["fatal"] else (1 if weather["phase"] == Weather.WARNING or weather["thaw"] else 0)
	return {"ration": maxi(1, ceili(float(pop) / 150)), "water": maxi(1, ceili(float(pop) / 150)),
		"medkit": medical_dose(city) if tick % MEDICAL_INTERVAL == 0 else 0, "power": maxi(1, ceili(float(pop) / 80)) + extra}

static func reserve(city: Dictionary, item: String) -> int:
	return medical_dose(city) if item == "medkit" else int(needs(city).get(item, 0))

static func status(city: Dictionary) -> String:
	var state = city["survival"]
	if int(state["crisis_streak"]) >= 2 or int(state["health"]) < 40 or int(state["stability"]) < 40:
		return "危机"
	if int(state["health"]) < 75 or int(state["stability"]) < 75 or not shortages(city).is_empty():
		return "紧缺"
	return "稳定"

static func labor_penalty(city: Dictionary) -> int:
	var state = city["survival"]
	var score = mini(int(state["health"]), int(state["stability"]))
	return 2 if score < 25 else (1 if score < 60 else 0)

static func community_supply(city: Dictionary, tick: int):
	# A small civic water recycler and greenhouse stave off universal collapse.
	# They are finite and prioritize heat; specialist workshops still supply surplus.
	var market = city["market"]
	var demand = needs(city, tick)
	var report = {"water": 0, "ration": 0, "power": 0}
	for item in ["ice", "biomass"]:
		if item not in city["raw"] and int(market[item]) < 2:
			market[item] += 1
	if int(market["water"]) < int(demand["water"]) * 2 and int(market["ice"]) >= 1 and int(market["power"]) > int(demand["power"]):
		market["ice"] -= 1
		market["power"] -= 1
		market["water"] += 2
		report["water"] = 2
		report["power"] += 1
	if int(market["ration"]) < int(demand["ration"]) * 2 and int(market["biomass"]) >= 1 and int(market["water"]) > int(demand["water"]) and int(market["power"]) > int(demand["power"]):
		market["biomass"] -= 1
		market["water"] -= 1
		market["power"] -= 1
		market["ration"] += 1
		report["ration"] = 1
		report["power"] += 1
	city["survival"]["community"] = report

static func consume(city: Dictionary, tick: int):
	var state = city["survival"]
	var market = city["market"]
	var demand = needs(city, tick)
	var report = {}
	var gaps = {}
	for item in ITEMS:
		var required = int(demand[item])
		var supplied = mini(required, maxi(0, int(market[item])))
		market[item] -= supplied
		report[item] = {"need": required, "used": supplied, "short": required - supplied}
		gaps[item] = float(required - supplied) / required if required > 0 else 0.0
	state["last"] = report
	state["last_tick"] = tick
	state["next_tick"] = tick + PULSE
	state["health"] = clampi(int(state["health"]) + 3 - ceili(12 * gaps["ration"] + 14 * gaps["water"] + 8 * gaps["power"] + 4 * gaps["medkit"]), 0, 100)
	state["stability"] = clampi(int(state["stability"]) + 3 - ceili(8 * gaps["ration"] + 8 * gaps["water"] + 6 * gaps["power"] + 2 * gaps["medkit"]), 0, 100)
	var severe = maxf(gaps["ration"], maxf(gaps["water"], gaps["power"])) >= 0.5
	var all_supplied = report.values().all(func(row): return row["short"] == 0)
	state["crisis_streak"] = int(state["crisis_streak"]) + 1 if severe else 0
	state["good_streak"] = int(state["good_streak"]) + 1 if all_supplied else 0
	state["last_change"] = 0
	if state["crisis_streak"] >= 3:
		var loss = mini(maxi(0, int(city["population"]) - MIN_POPULATION), maxi(1, ceili(float(city["population"]) * 0.02)))
		city["population"] -= loss
		state["losses"] += loss
		state["last_change"] = -loss
	elif int(state["good_streak"]) > 0 and int(state["good_streak"]) % 3 == 0 and state["health"] >= 80 and state["stability"] >= 80:
		var growth = mini(2, maxi(0, housing(city) - int(city["population"])))
		city["population"] += growth
		state["births"] += growth
		state["last_change"] = growth

static func potential_grid(city: Dictionary) -> int:
	var stock = city["market"].duplicate()
	for _batch in range(int(city["development"])):
		for fuel in FUELS:
			if int(stock[fuel[0]]) >= int(fuel[1]) and int(stock["power"]) + int(fuel[2]) <= 100:
				stock[fuel[0]] -= int(fuel[1])
				stock["power"] += int(fuel[2])
				break
	return int(stock["power"])

static func shortages(city: Dictionary) -> Array:
	# Trigger requests below two pulses, replenish to three. Electricity is not
	# sold through contracts; fuel requests and direct power donations support heat.
	var result = []
	var demand = needs(city)
	for item in ["ration", "water", "medkit"]:
		var need = medical_dose(city) if item == "medkit" else int(demand[item])
		var stock = int(city["market"][item])
		if stock >= need * 2:
			continue
		var last = int(city["survival"]["last"].get(item, {}).get("short", 0))
		var priority = 2 if stock < need or last > 0 else 1
		result.append({"item": item, "qty": need * BUFFER_PULSES - stock, "priority": priority,
			"reason": LABELS[item] + ("不足一次供给" if stock < need else "储备告急"), "target": need * BUFFER_PULSES})
	var heat = int(demand["power"])
	var supply = potential_grid(city)
	if supply < heat:
		var fuel = "refined_fuel" if city["products"].has("refined_fuel") else ("wood" if city["raw"].has("wood") and not city["raw"].has("coal") else "coal")
		var per_batch = 7 if fuel == "refined_fuel" else 5
		var qty = ceili(float(heat * BUFFER_PULSES - supply) / per_batch) * (2 if fuel == "wood" else 1)
		result.append({"item": fuel, "qty": maxi(1, qty), "priority": 2, "reason": "地下供暖电网燃料不足", "target": int(city["market"][fuel]) + maxi(1, qty)})
	result.sort_custom(func(a,b): return int(a["priority"]) > int(b["priority"]) or (a["priority"] == b["priority"] and int(a["qty"]) > int(b["qty"])))
	return result
