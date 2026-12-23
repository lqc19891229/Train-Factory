extends RefCounted
const Data = preload("res://scripts/game_data.gd")
const GOAL_REP = 8
const MAX_LEGS = 8
const MAX_CARS = 7
const MAX_CREW = 8
var rng = RandomNumberGenerator.new()
var inventory = {}
var cars: Array = []
var credits = 65
var crew = 4
var rep = 0
var legs = 0
var station: Dictionary = {}
var routes: Array = []
var destination: Dictionary = {}
var draft: Array = []
var unlocked_blueprints: Array[String] = []
var initial_draft = true
var phase = "station"
var remaining = 0
var distance = 0
var gather_left = 4
var log: Array[String] = []
var end_reason = ""
var last_order = ""

func start():
	rng.randomize()
	inventory.clear()
	for id in Data.ITEMS:
		inventory[id] = 0
	inventory["scrap"] = 4
	inventory["ewaste"] = 4
	inventory["cell"] = 3
	inventory["fungus"] = 3
	inventory["fuel"] = 10
	# The starter kit covers any of the opening blueprint choices.
	inventory["metal"] = 4
	inventory["electro"] = 3
	inventory["chem"] = 2
	credits = 65
	crew = 4
	rep = 0
	legs = 0
	cars.clear()
	routes.clear()
	destination.clear()
	draft.clear()
	unlocked_blueprints.clear()
	phase = "station"
	remaining = 0
	distance = 0
	gather_left = 4
	end_reason = ""
	last_order = ""
	log.clear()
	station = make_station({"name": "零号工业站", "kind": "起点", "raw": Data.RAW, "desc": "一列旧机车、一节拆解车，以及一份新蓝图。"}, {})
	station["deposits"] = {"scrap": 12, "ewaste": 12, "cell": 9, "fungus": 9}
	add_car("recycler")
	initial_draft = true
	make_draft(true)
	record("远征开始。选择蓝图，然后用起始建材建造首节生产车厢。")

func record(message: String):
	log.push_front(message)
	if log.size() > 50:
		log.pop_back()

func stock(id: String) -> int:
	return int(inventory.get(id, 0))

func change_stock(id: String, delta: int):
	inventory[id] = stock(id) + delta

func allocated() -> int:
	var total = 0
	for car in cars:
		total += int(car["workers"])
	return total

func add_car(id: String):
	var free_workers = crew - allocated()
	var workers = mini(1, free_workers)
	cars.append({"id": id, "workers": workers, "recipe": 0, "last": "等待生产"})

func make_draft(first: bool = false):
	draft.clear()
	if cars.size() >= MAX_CARS:
		return
	var pool: Array = []
	for id in Data.CARS:
		if id != "recycler" and not has_car(id) and not unlocked_blueprints.has(id):
			pool.append(id)
	if first:
		# Starter options all have recipes that make saleable goods.
		pool = ["mechanic", "electronics", "bio", "medical"]
	while not pool.is_empty() and draft.size() < 3:
		var index = rng.randi_range(0, pool.size() - 1)
		draft.append(pool.pop_at(index))

func choose_blueprint(id: String):
	if phase != "station" or not draft.has(id) or cars.size() >= MAX_CARS:
		return
	if not unlocked_blueprints.has(id):
		unlocked_blueprints.append(id)
	draft.clear()
	var starter = initial_draft
	initial_draft = false
	record("蓝图已解锁：%s。前往中栏建造，或保留蓝图以后再建。" % Data.CARS[id]["name"])
	if starter or routes.is_empty():
		generate_routes()

func has_car(id: String) -> bool:
	for car in cars:
		if car["id"] == id:
			return true
	return false

func pending_blueprints() -> Array[String]:
	var pending: Array[String] = []
	for id in unlocked_blueprints:
		if not has_car(id):
			pending.append(id)
	return pending

func build_shortfall(id: String) -> Dictionary:
	var shortage = {}
	if not Data.BUILD_COSTS.has(id):
		return shortage
	var cost = Data.BUILD_COSTS[id]
	var missing_credits = maxi(0, int(cost["credits"]) - credits)
	if missing_credits > 0:
		shortage["credits"] = missing_credits
	for item_id in cost["materials"]:
		var missing = maxi(0, int(cost["materials"][item_id]) - stock(item_id))
		if missing > 0:
			shortage[item_id] = missing
	return shortage

func can_build(id: String) -> bool:
	return phase == "station" and Data.BUILD_COSTS.has(id) and unlocked_blueprints.has(id) and not has_car(id) and cars.size() < MAX_CARS and build_shortfall(id).is_empty()

func build_car(id: String):
	if not can_build(id):
		return
	var cost = Data.BUILD_COSTS[id]
	credits -= int(cost["credits"])
	for item_id in cost["materials"]:
		change_stock(item_id, -int(cost["materials"][item_id]))
	add_car(id)
	record("建成%s。消耗 %s；车厢已加入列车。" % [Data.CARS[id]["name"], Data.build_cost_text(id)])

func make_station(definition: Dictionary, order: Dictionary) -> Dictionary:
	var result = definition.duplicate(true)
	var deposits = {}
	for id in definition["raw"]:
		deposits[id] = rng.randi_range(5, 10)
	var market = {"fuel": 20}
	for id in Data.RAW:
		market[id] = rng.randi_range(3, 7) if deposits.has(id) else rng.randi_range(1, 3)
	for id in ["metal", "electro", "chem"]:
		market[id] = rng.randi_range(1, 3)
	# Limited advanced construction supply prevents a blueprint from being permanently unusable.
	market["parts"] = 1
	market["board"] = 1
	result["deposits"] = deposits
	result["market"] = market
	result["order"] = order.duplicate(true)
	result["order_done"] = order.is_empty()
	return result

func collect(id: String):
	if phase != "station" or gather_left <= 0:
		return
	var available = int(station["deposits"].get(id, 0))
	var amount = mini(3, available)
	if amount <= 0:
		return
	station["deposits"][id] = available - amount
	gather_left -= 1
	change_stock(id, amount)
	record("采集 %s ×%d，剩余采集 %d 次。" % [Data.item_name(id), amount, gather_left])

func recipe_for(car_index: int) -> Dictionary:
	var car = cars[car_index]
	return Data.CARS[car["id"]]["recipes"][car["recipe"]]

func set_recipe(car_index: int, recipe_index: int):
	if phase == "ended" or car_index < 0 or car_index >= cars.size():
		return
	var list = Data.CARS[cars[car_index]["id"]]["recipes"]
	if recipe_index >= 0 and recipe_index < list.size():
		cars[car_index]["recipe"] = recipe_index
		cars[car_index]["last"] = "配方已设置"

func adjust_worker(car_index: int, delta: int):
	if phase == "ended" or car_index < 0 or car_index >= cars.size():
		return
	var car = cars[car_index]
	var count = int(car["workers"])
	var cap = int(Data.CARS[car["id"]]["slots"])
	if delta > 0 and allocated() >= crew:
		return
	car["workers"] = clampi(count + delta, 0, cap)

func move_car(index: int, delta: int):
	if phase != "station":
		return
	var other = index + delta
	if index < 0 or index >= cars.size() or other < 0 or other >= cars.size():
		return
	var value = cars[index]
	cars[index] = cars[other]
	cars[other] = value
	record("调整编组。生产始终从车头向车尾依次执行。")

func hire():
	if phase != "station" or crew >= MAX_CREW or credits < 30:
		return
	credits -= 30
	crew += 1
	record("招募一名工人，当前工人 %d 名。" % crew)

func available_goods() -> Array:
	var goods: Array = []
	var planned_ids: Array = []
	for car in cars:
		planned_ids.append(car["id"])
	# A route forecast can include recipes from an unlocked, not-yet-built carriage.
	for id in pending_blueprints():
		planned_ids.append(id)
	for car_id in planned_ids:
		for recipe in Data.CARS[car_id]["recipes"]:
			for id in recipe["output"]:
				if Data.GOODS.has(id) and not goods.has(id):
					goods.append(id)
	return goods

func make_order(item: String, long_route: bool) -> Dictionary:
	var amount = 4 if long_route else 3
	if item == "food":
		amount += 1
	return {"item": item, "qty": amount, "pay": int(Data.ITEMS[item]["price"]) * amount + (18 if long_route else 12), "rep": 2}

func generate_routes():
	routes.clear()
	if legs >= MAX_LEGS or phase != "station" or initial_draft:
		return
	var choices: Array = []
	for def in Data.STATIONS:
		if def["name"] != station["name"]:
			choices.append(def)
	var available = available_goods()
	if available.is_empty():
		available = Data.GOODS.duplicate()
	var first_def = choices.pop_at(rng.randi_range(0, choices.size() - 1))
	var first_item = available[rng.randi_range(0, available.size() - 1)]
	var first_order = make_order(first_item, false)
	routes.append({"station": make_station(first_def, first_order), "ticks": 3, "label": "常规线路"})
	var second_def = choices.pop_at(rng.randi_range(0, choices.size() - 1))
	var wanted = Data.GOODS.duplicate()
	wanted.erase(first_item)
	var second_item = wanted[rng.randi_range(0, wanted.size() - 1)]
	var second_order = make_order(second_item, true)
	routes.append({"station": make_station(second_def, second_order), "ticks": 4, "label": "长途线路"})

func buy_price(id: String) -> int:
	return int(Data.ITEMS[id]["price"]) + (0 if id == "fuel" else 1)

func sell_price(id: String) -> int:
	var base = int(Data.ITEMS[id]["price"])
	var order = station.get("order", {})
	if not order.is_empty() and order["item"] == id:
		base += 2
	return base

func buy(id: String, qty: int):
	if phase != "station" or qty <= 0:
		return
	var cost = buy_price(id) * qty
	var available = int(station["market"].get(id, 0))
	if available < qty or credits < cost:
		return
	credits -= cost
	station["market"][id] = available - qty
	change_stock(id, qty)
	record("购入 %s ×%d，支付 %dC。" % [Data.item_name(id), qty, cost])

func sell(id: String, qty: int):
	if phase != "station" or qty <= 0 or stock(id) < qty:
		return
	var pay = sell_price(id) * qty
	change_stock(id, -qty)
	credits += pay
	if station["market"].has(id):
		station["market"][id] += qty
	record("出售 %s ×%d，获得 %dC。" % [Data.item_name(id), qty, pay])

func fulfill():
	if phase != "station" or station["order_done"]:
		return
	var order = station["order"]
	if order.is_empty() or stock(order["item"]) < int(order["qty"]):
		return
	change_stock(order["item"], -int(order["qty"]))
	credits += int(order["pay"])
	rep += int(order["rep"])
	station["order_done"] = true
	last_order = Data.item_name(order["item"])
	record("订单交付：%s ×%d。获得 %dC 与 %d 声望。" % [last_order, order["qty"], order["pay"], order["rep"]])
	if rep >= GOAL_REP:
		end(true, "订单声望达到 %d，工业贸易远征完成！" % GOAL_REP)
	elif legs >= MAX_LEGS:
		end(false, "远征期限结束，未能获得足够声望。")
	else:
		make_draft()

func can_depart(index: int) -> bool:
	return phase == "station" and not initial_draft and draft.is_empty() and legs < MAX_LEGS and index >= 0 and index < routes.size() and stock("fuel") >= int(routes[index]["ticks"])

func depart(index: int):
	if not can_depart(index):
		return
	var route = routes[index]
	destination = route["station"]
	distance = int(route["ticks"])
	remaining = distance
	phase = "travel"
	record("驶向 %s，需行驶 %d 回合。车厢从前向后结算。" % [destination["name"], distance])

func produce(car_index: int):
	var car = cars[car_index]
	var recipe = recipe_for(car_index)
	var count = 0
	for _worker in range(int(car["workers"])):
		var possible = true
		for id in recipe["input"]:
			if stock(id) < int(recipe["input"][id]):
				possible = false
				break
		if not possible:
			break
		for id in recipe["input"]:
			change_stock(id, -int(recipe["input"][id]))
		for id in recipe["output"]:
			change_stock(id, int(recipe["output"][id]))
		count += 1
	if count > 0:
		var total_outputs = {}
		for id in recipe["output"]:
			total_outputs[id] = int(recipe["output"][id]) * count
		car["last"] = "执行 %d 次 · 产出 %s" % [count, Data.amount_text(total_outputs)]
	elif int(car["workers"]) == 0:
		car["last"] = "待机 · 未分配工人"
	else:
		car["last"] = "停产 · 原料不足"
	return count

func step():
	if phase != "travel":
		return
	if stock("fuel") <= 0:
		end(false, "燃料耗尽，列车停在荒野。")
		return
	change_stock("fuel", -1)
	var jobs = 0
	for i in range(cars.size()):
		jobs += int(produce(i))
	remaining -= 1
	record("行驶 %d/%d 回合：生产 %d 次，剩余燃料 %d。" % [distance - remaining, distance, jobs, stock("fuel")])
	if remaining <= 0:
		arrive()

func arrive():
	station = destination
	destination = {}
	legs += 1
	gather_left = 3
	phase = "station"
	record("抵达 %s。可补给、采集、交易与交付订单。" % station["name"])
	generate_routes()
	if legs >= MAX_LEGS:
		record("最后一站：只能交付当前订单，或结束本次远征。")

func run_to_station():
	# The bound prevents an accidental loop if the phase changes.
	for _i in range(distance):
		if phase != "travel":
			break
		step()

func end(success: bool, reason: String):
	phase = "ended"
	end_reason = reason
	last_order = "胜利" if success else "远征终止"
	record(reason)
