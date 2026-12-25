extends RefCounted
const Data = preload("res://scripts/game_data.gd")
const Weather = preload("res://scripts/weather.gd")
const BASE_POWER_CAPACITY = 80
const WorldMap = preload("res://scripts/world_map.gd")
const MAX_LEGS = 12
const MAX_CARS = 7
const MAX_CREW = 10
const ARCHIVE_PATH = "user://train_factory_archive_v08.cfg"
var rng = RandomNumberGenerator.new()
var inventory = {}
var cars: Array = []
var modules: Dictionary = {}
var next_car_uid = 1
var next_module_uid = 1
var credits = 110
var crew = 6
var rep = 0
var legs = 0
var station: Dictionary = {}
var routes: Array = []
var destination: Dictionary = {}
var draft: Array = []
var unlocked_blueprints: Array[String] = []
var unlocked_techs: Array[String] = []
var initial_draft = true
var phase = "station"
var remaining = 0
var distance = 0
var gather_left = 4
var log: Array[String] = []
var end_reason = ""
var last_order = ""
var extra_gather = 0
var archive = {"runs": 0, "wins": 0, "best_rep": 0}
var persist_archive = true
var origin_id = "standard"
var archive_path = ARCHIVE_PATH
var visited: Array[String] = []
var world = WorldMap.new()
var world_stations = {}
var travel_schedule: Array = []
var clock = 0
var wetness = 0
var icing = 0
var crew_health = 100
var last_tick: Dictionary = {}
var fatal_position: Variant = null
var fatal_weather: Dictionary = {}


func _init(file_path: String = ARCHIVE_PATH):
	archive_path = file_path
	var config = ConfigFile.new()
	if config.load(archive_path) == OK:
		for key in archive:
			archive[key] = maxi(0, int(config.get_value("archive", key, 0)))

func origin_unlocked(id: String) -> bool:
	return id == "standard" or (id == "salvage" and int(archive["wins"]) >= 1) or (id == "research" and int(archive["wins"]) >= 2)

func stage_name() -> String:
	if legs < 2:
		return "求生"
	if legs < 5:
		return "发展"
	return "重建"

func final_station() -> bool:
	return phase == "station" and station.get("id") == "goal"

func can_rebuild() -> bool:
	return final_station() and missing_materials(Data.REBUILD_NEEDS).is_empty()

func finish_rebuild():
	if not can_rebuild():
		return
	for id in Data.REBUILD_NEEDS:
		change_stock(id, -int(Data.REBUILD_NEEDS[id]))
	end(true, "区域铁路枢纽已恢复！你完成了冻雨纪元的一次工业远征。")


func start(seed_override: int = -1, origin: String = "standard"):
	if seed_override == -1:
		rng.randomize()
	else:
		rng.seed = seed_override
	origin_id = origin if origin_unlocked(origin) else "standard"
	inventory.clear()
	for id in Data.ITEMS:
		inventory[id] = 0
	# Starter blueprints cover the final manifest, even without optional draws.
	var supplies = {"ice": 3, "biomass": 2, "coal": 8, "wood": 5, "iron_ore": 5, "quartz": 3,
		"scrap": 4, "crude": 3, "plastic_scrap": 4, "ewaste": 2, "cell": 1,
		"power": 38, "steel": 6, "polymer": 6, "glass": 3, "conductor": 2, "refined_fuel": 2}
	for id in supplies:
		inventory[id] = supplies[id]
	credits = 110
	crew = 6
	clock = 0
	wetness = 0
	icing = 0
	crew_health = 100
	last_tick.clear()
	fatal_position = null
	fatal_weather.clear()
	rep = 0
	legs = 0
	cars.clear()
	modules.clear()
	next_car_uid = 1
	next_module_uid = 1
	routes.clear()
	destination = {}
	travel_schedule.clear()
	draft.clear()
	unlocked_blueprints.clear()
	unlocked_techs.clear()
	phase = "station"
	remaining = 0
	distance = 0
	gather_left = 4
	extra_gather = 0
	end_reason = ""
	last_order = ""
	log.clear()
	generate_world()
	station = world_stations["start"]
	visited.clear()
	visited.append(station["name"])
	var first_car = add_car("standard")
	var second_car = add_car("standard")
	for id in Data.STARTERS:
		unlocked_blueprints.append(id)
	var uid = add_module("generator")
	place_module(uid, first_car, Vector2i(0, 0))
	uid = add_module("material")
	place_module(uid, first_car, Vector2i(2, 0))
	uid = add_module("chemical")
	place_module(uid, first_car, Vector2i(4, 0))
	uid = add_module("heater")
	place_module(uid, first_car, Vector2i(0, 2))
	uid = add_module("assembly")
	place_module(uid, second_car, Vector2i.ZERO)
	uid = add_module("heater")
	place_module(uid, second_car, Vector2i(4, 0))
	if origin_id == "salvage":
		unlocked_blueprints.append("recovery")
		change_stock("scrap", 4)
		credits -= 15
	elif origin_id == "research":
		unlocked_blueprints.append("precision")
		change_stock("quartz", 2)
		change_stock("ewaste", 2)
		credits -= 15
	initial_draft = true
	make_draft(true)
	record("冻雨纪元 · 铁路生命线远征开始。冰雨禁区会立即摧毁列车！提前撤离，解冻后使用破冰采掘机回收物资。")

func record(message: String):
	log.push_front(message)
	if log.size() > 50:
		log.pop_back()

func stock(id: String) -> int:
	return int(inventory.get(id, 0))

func change_stock(id: String, delta: int):
	inventory[id] = clampi(stock(id) + delta, 0, power_capacity()) if id == "power" else stock(id) + delta

func allocated() -> int:
	var total = 0
	for module in modules.values():
		if module["car_uid"] != -1:
			total += int(module["workers"])
	return total

func car_index(uid: int) -> int:
	for i in range(cars.size()):
		if cars[i]["uid"] == uid:
			return i
	return -1

func car_for(uid: int) -> Dictionary:
	var index = car_index(uid)
	return cars[index] if index >= 0 else {}

func car_size(uid: int) -> Vector2i:
	var car = car_for(uid)
	return Data.CARRIAGES[car["id"]]["size"] if not car.is_empty() else Vector2i.ZERO

func add_car(id: String) -> int:
	var uid = next_car_uid
	next_car_uid += 1
	cars.append({"uid": uid, "id": id, "temp": 18.0})
	return uid

func add_module(id: String) -> int:
	var uid = next_module_uid
	next_module_uid += 1
	modules[uid] = {"id": id, "uid": uid, "car_uid": -1, "pos": Vector2i.ZERO, "rotated": false,
		"workers": 0, "recipe": 0, "material_mode": -1, "enabled": true, "last": "待安装"}
	return uid

func module_size(uid: int, rotated: bool) -> Vector2i:
	var dim: Vector2i = Data.MODULES[modules[uid]["id"]]["size"]
	return Vector2i(dim.y, dim.x) if rotated else dim

func modules_in_car(uid: int) -> Array:
	var result: Array = []
	for module in modules.values():
		if module["car_uid"] == uid:
			result.append(module)
	result.sort_custom(func(a, b):
		var ap: Vector2i = a["pos"]
		var bp: Vector2i = b["pos"]
		return ap.y < bp.y if ap.x == bp.x else ap.x < bp.x
	)
	return result

func stored_modules() -> Array:
	return modules_in_car(-1)

func occupied_cells(car_uid: int) -> int:
	var total = 0
	for module in modules_in_car(car_uid):
		var dim = module_size(module["uid"], module["rotated"])
		total += dim.x * dim.y
	return total

func module_at(car_uid: int, cell: Vector2i) -> int:
	for module in modules_in_car(car_uid):
		var rect = Rect2i(module["pos"], module_size(module["uid"], module["rotated"]))
		if rect.has_point(cell):
			return int(module["uid"])
	return -1

func can_place(uid: int, car_uid: int, pos: Vector2i, rotated: bool) -> bool:
	if phase != "station" or not modules.has(uid) or car_index(car_uid) < 0:
		return false
	var dim = module_size(uid, rotated)
	var bounds = Rect2i(Vector2i.ZERO, car_size(car_uid))
	var rect = Rect2i(pos, dim)
	if not bounds.encloses(rect):
		return false
	for other in modules_in_car(car_uid):
		if other["uid"] == uid:
			continue
		if rect.intersects(Rect2i(other["pos"], module_size(other["uid"], other["rotated"]))):
			return false
	return true

func place_module(uid: int, car_uid: int, pos: Vector2i) -> bool:
	if not modules.has(uid):
		return false
	var module = modules[uid]
	if not can_place(uid, car_uid, pos, module["rotated"]):
		return false
	var was_stored = module["car_uid"] == -1
	module["car_uid"] = car_uid
	module["pos"] = pos
	if was_stored:
		module["workers"] = mini(int(Data.MODULES[module["id"]]["slots"]), mini(1, maxi(0, crew - allocated())))
		module["last"] = "已安装 · 等待生产"
	record("%s #%d %s至第 %d 节车厢 (%d, %d)。" % [Data.MODULES[module["id"]]["name"], uid,
		"安装" if was_stored else "移动", car_index(car_uid) + 1, pos.x + 1, pos.y + 1])
	return true

func can_rotate(uid: int) -> bool:
	if phase != "station" or not modules.has(uid):
		return false
	var module = modules[uid]
	return module["car_uid"] == -1 or can_place(uid, module["car_uid"], module["pos"], not module["rotated"])

func rotate_module(uid: int) -> bool:
	if not can_rotate(uid):
		return false
	modules[uid]["rotated"] = not modules[uid]["rotated"]
	return true

func uninstall_module(uid: int) -> bool:
	if phase != "station" or not modules.has(uid) or modules[uid]["car_uid"] == -1:
		return false
	var module = modules[uid]
	module["car_uid"] = -1
	module["workers"] = 0
	module["last"] = "待安装 · 配方已保留"
	if stock("power") > power_capacity():
		inventory["power"] = power_capacity()
		record("拆除储电架，超出新容量的电力已舍弃。")
	record("拆卸 %s #%d，设备已回到模块库，工人已释放。" % [Data.MODULES[module["id"]]["name"], uid])
	return true

func production_order() -> Array[int]:
	var result: Array[int] = []
	for car in cars:
		for module in modules_in_car(car["uid"]):
			result.append(int(module["uid"]))
	return result

func make_draft(first: bool = false):
	draft.clear()
	var pool: Array = []
	for id in Data.MODULES:
		if not unlocked_blueprints.has(id):
			pool.append(id)
	if not first:
		for id in Data.TECHS:
			if not unlocked_techs.has(id) and unlocked_blueprints.has(Data.TECHS[id]["module"]):
				pool.append(id)
	while not pool.is_empty() and draft.size() < 3:
		var index = rng.randi_range(0, pool.size() - 1)
		draft.append(pool.pop_at(index))

func choose_blueprint(id: String):
	if phase != "station" or not draft.has(id):
		return
	if Data.TECHS.has(id):
		unlocked_techs.append(id)
		record("工艺蓝图已解锁：%s。" % Data.TECHS[id]["name"])
	elif Data.MODULES.has(id):
		unlocked_blueprints.append(id)
		record("模块蓝图已解锁：%s。可重复制造，安装在有空间的车厢。" % Data.MODULES[id]["name"])
	else:
		return
	draft.clear()
	var starter = initial_draft
	initial_draft = false
	if starter or routes.is_empty():
		generate_routes()

func build_shortfall(cost: Dictionary) -> Dictionary:
	var shortage = {}
	var missing_credits = maxi(0, int(cost["credits"]) - credits)
	if missing_credits > 0:
		shortage["credits"] = missing_credits
	for item_id in cost["materials"]:
		var missing = maxi(0, int(cost["materials"][item_id]) - stock(item_id))
		if missing > 0:
			shortage[item_id] = missing
	return shortage

func pay_cost(cost: Dictionary):
	credits -= int(cost["credits"])
	for item_id in cost["materials"]:
		change_stock(item_id, -int(cost["materials"][item_id]))

func can_build_car(id: String) -> bool:
	return phase == "station" and Data.CARRIAGES.has(id) and cars.size() < MAX_CARS and build_shortfall(Data.CARRIAGES[id]).is_empty()

func build_car(id: String) -> int:
	if not can_build_car(id):
		return -1
	pay_cost(Data.CARRIAGES[id])
	var uid = add_car(id)
	record("建成%s。新车厢为空，可安装生产模块。" % Data.CARRIAGES[id]["name"])
	return uid

func can_build_module(id: String) -> bool:
	return phase == "station" and Data.MODULE_COSTS.has(id) and unlocked_blueprints.has(id) and build_shortfall(Data.MODULE_COSTS[id]).is_empty()

func build_module(id: String) -> int:
	if not can_build_module(id):
		return -1
	pay_cost(Data.MODULE_COSTS[id])
	var uid = add_module(id)
	record("制造 %s #%d。已进入模块库，请安装至车厢。" % [Data.MODULES[id]["name"], uid])
	return uid

func make_station(definition: Dictionary, order: Dictionary) -> Dictionary:
	var result = definition.duplicate(true)
	var deposits = {}
	for id in definition["raw"]:
		deposits[id] = rng.randi_range(5, 10)
	var market = {"power": 100 if definition.get("kind") == "能源站" else 65}
	for id in Data.RAW:
		market[id] = rng.randi_range(4, 8) if deposits.has(id) else rng.randi_range(0, 2)
	for id in Data.MATERIALS:
		market[id] = rng.randi_range(1, 3)
	market["coal"] = maxi(4, int(market["coal"]))
	market["wood"] = maxi(3, int(market["wood"]))
	for id in Data.GOODS:
		market[id] = 0
	# Trade stops carry one unit of common products; contracts still reward production.
	for id in definition.get("demand", []):
		market[id] = 1
	if definition.get("kind", "") == "区域终点":
		for id in Data.REBUILD_NEEDS:
			market[id] = 1
	result["deposits"] = deposits
	result["market"] = market
	result["order"] = order.duplicate(true)
	result["order_done"] = order.is_empty()
	return result

func has_icebreaker() -> bool:
	for uid in modules:
		if modules[uid]["car_uid"] != -1 and role(uid) == "icebreaker":
			return true
	return false

func can_collect(id: String) -> bool:
	return phase == "station" and gather_left > 0 and int(station["deposits"].get(id, 0)) > 0 and gather_rate() > 0

func collect(id: String):
	if not can_collect(id):
		return
	var weather = current_weather()
	var amount = mini(gather_rate(), int(station["deposits"][id]))
	if weather["thaw"]:
		change_stock("power", -2)
	gather_left -= 1
	advance_station()
	if phase != "station":
		return
	station["deposits"][id] -= amount
	change_stock(id, amount)
	record("%s %s ×%d，剩余采集 %d 次。" % ["破冰采集" if weather["thaw"] else "采集", Data.item_name(id), amount, gather_left])

func extend_stop():
	if phase != "station" or extra_gather >= 2 or credits < 6 or final_station():
		return
	credits -= 6
	extra_gather += 1
	gather_left += 1
	record("延长一次停靠作业，支付 6C。剩余采集 %d 次。" % gather_left)

func recipe_for(uid: int) -> Dictionary:
	var module = modules[uid]
	var recipes: Array = Data.MODULES[module["id"]]["recipes"]
	if recipes.is_empty():
		return {}
	var recipe: Dictionary = recipes[module["recipe"]]
	for id in unlocked_techs:
		if Data.TECHS[id]["module"] == module["id"]:
			var efficient = recipe.duplicate(true)
			efficient["energy"] = maxi(1, int(recipe["energy"]) - 1)
			return efficient
	return recipe

func set_recipe(uid: int, recipe_index: int):
	if phase == "ended" or not modules.has(uid) or modules[uid]["car_uid"] == -1:
		return
	var list = Data.MODULES[modules[uid]["id"]]["recipes"]
	if recipe_index >= 0 and recipe_index < list.size():
		modules[uid]["recipe"] = recipe_index
		modules[uid]["material_mode"] = -1
		modules[uid]["last"] = "配方已设置 · 自动替代"

func set_material_mode(uid: int, mode: int):
	if phase == "ended" or not modules.has(uid) or modules[uid]["car_uid"] == -1:
		return
	var recipe = recipe_for(uid)
	if recipe.is_empty():
		return
	var plans = Data.material_plans(recipe)
	if mode < -1 or mode >= plans.size():
		return
	modules[uid]["material_mode"] = mode
	modules[uid]["last"] = "用料已设置：自动替代" if mode == -1 else "用料已设置：" + str(plans[mode]["name"])

func missing_materials(inputs: Dictionary) -> Dictionary:
	var missing = {}
	for id in inputs:
		var deficit = int(inputs[id]) - stock(id)
		if deficit > 0:
			missing[id] = deficit
	return missing

func _fits_materials(inputs: Dictionary, available: Dictionary) -> bool:
	for id in inputs:
		if int(available.get(id, 0)) < int(inputs[id]):
			return false
	return true

func _choose_material_plan(plans: Array, mode: int, available: Dictionary) -> int:
	if mode >= 0:
		if mode < plans.size() and _fits_materials(plans[mode]["input"], available):
			return mode
		return -1
	for i in range(plans.size()):
		if _fits_materials(plans[i]["input"], available):
			return i
	return -1

func role(uid: int) -> String:
	return str(Data.MODULES[modules[uid]["id"]].get("role", "production"))

func set_enabled(uid: int, enabled: bool):
	if phase != "ended" and modules.has(uid) and modules[uid]["car_uid"] != -1 and role(uid) in ["heater", "generator"]:
		modules[uid]["enabled"] = enabled

func power_capacity() -> int:
	var capacity = BASE_POWER_CAPACITY
	for uid in modules:
		if modules[uid]["car_uid"] != -1 and role(uid) == "storage":
			capacity += 20
	return capacity

func train_position() -> Vector2:
	if fatal_position != null:
		return fatal_position
	if phase == "travel" and distance > 0:
		var pos: Vector2 = station["pos"]
		return pos.lerp(destination["pos"], float(distance - remaining) / distance)
	return station.get("pos", Vector2.ZERO)

func current_weather() -> Dictionary:
	if not fatal_weather.is_empty():
		return fatal_weather
	if phase == "travel" and remaining < distance:
		return travel_schedule[distance - remaining - 1]["weather"]
	return Weather.at(station, clock)

func next_weather() -> Dictionary:
	if phase == "travel" and remaining > 0:
		return travel_schedule[distance - remaining]["weather"]
	return Weather.at(station, clock + 1)

func gather_rate() -> int:
	var weather = current_weather()
	if weather["thaw"] and (not has_icebreaker() or stock("power") < 2):
		return 0
	return Weather.gather_yield(weather)

func route_schedule(index: int, departure_tick: int = -1) -> Array:
	var route = routes[index]
	var target = route["station"]
	var ticks = int(route["ticks"])
	var pos: Vector2 = station["pos"]
	var schedule = []
	var departure = clock if departure_tick < 0 else departure_tick
	for t in range(1, ticks + 1):
		var fraction = float(t) / ticks
		var bias = roundi(lerpf(float(station.get("bias", 0)), float(target.get("bias", 0)), fraction))
		var weather = Weather.at_position(pos.lerp(target["pos"], fraction), departure + t, bias, world.front_offset)
		var impact = {}
		var impact_pos = Vector2.ZERO
		if t == 1:
			var departure_weather = Weather.at(station, departure)
			if departure_weather["fatal"]:
				impact = departure_weather
				impact_pos = pos
		# Subdivide a travel tick to avoid skipping a narrow lethal corridor.
		for sub in range(1, 9):
			if not impact.is_empty():
				break
			var sub_fraction = (float(t - 1) + float(sub) / 8.0) / ticks
			var sample = pos.lerp(target["pos"], sub_fraction)
			var sample_bias = roundi(lerpf(float(station.get("bias", 0)), float(target.get("bias", 0)), sub_fraction))
			var sample_weather = Weather.at_position(sample, departure + t, sample_bias, world.front_offset)
			if sample_weather["fatal"]:
				impact = sample_weather
				impact_pos = sample
				break
		schedule.append({"weather": weather, "cost": 1, "impact": impact, "impact_pos": impact_pos})
	return schedule

func forecast_route(index: int, departure_tick: int = -1) -> Dictionary:
	var low = 999
	var phases: Array[String] = []
	var traction = 0
	var first_fatal = 0
	var schedule = route_schedule(index, departure_tick)
	for i in range(schedule.size()):
		var step_data = schedule[i]
		var weather = step_data["weather"]
		low = mini(low, int(weather["outside"]))
		if not step_data["impact"].is_empty():
			if first_fatal == 0:
				first_fatal = i + 1
			phases.append("致命冰雨")
			low = mini(low, int(step_data["impact"]["outside"]))
		else:
			phases.append(weather["name"])
		traction += int(step_data["cost"])
	var ending = schedule.back()["weather"]
	return {"low": low, "safe": first_fatal == 0, "first_fatal": first_fatal, "phases": phases,
		"arrival": ending["name"], "arrival_temp": ending["outside"], "traction": traction}

func has_safe_route(departure_tick: int = -1) -> bool:
	for i in range(routes.size()):
		if forecast_route(i, departure_tick)["safe"]:
			return true
	return false

func remaining_traction() -> int:
	var total = 0
	if phase == "travel":
		for i in range(distance - remaining, distance):
			total += int(travel_schedule[i]["cost"])
	return total

func deice():
	if phase != "station" or stock("power") < 2 or (icing == 0 and wetness == 0):
		return
	change_stock("power", -2)
	icing = 0
	wetness = 0
	record("站台除冰完成，消耗2电力。")

func wait_station():
	if phase == "station":
		record("停靠等待一回合，继续发电与供暖；工业设备不生产。")
		advance_station()

func _execute_recipe_once(recipe: Dictionary, plans: Array, mode: int, available: Dictionary, reserve: int) -> int:
	var plan_index = _choose_material_plan(plans, mode, available)
	if plan_index < 0:
		return -1
	var energy = int(recipe.get("energy", 1))
	if energy > 0 and int(available.get("power", 0)) - reserve < energy:
		return -2
	var charge = int(recipe["output"].get("power", 0))
	if charge > 0 and int(available.get("power", 0)) + charge > power_capacity():
		return -3
	available["power"] -= energy
	for id in plans[plan_index]["input"]:
		available[id] = int(available.get(id, 0)) - int(plans[plan_index]["input"][id])
	for id in recipe["output"]:
		available[id] = int(available.get(id, 0)) + int(recipe["output"][id])
	return plan_index

func run_jobs(uid: int, available: Dictionary, reserve: int, max_jobs: int) -> Dictionary:
	var module = modules[uid]
	var recipe = recipe_for(uid)
	var plans = Data.material_plans(recipe)
	var uses = {}
	var completed = 0
	var status = "待机 · 未分配工人"
	for _worker in range(max_jobs):
		var plan_index = _execute_recipe_once(recipe, plans, int(module["material_mode"]), available, reserve)
		if plan_index < 0:
			status = "缺少原料" if plan_index == -1 else ("电力不足 · 保留牵引" if plan_index == -2 else "储电容量不足 · 停止发电")
			break
		uses[plan_index] = int(uses.get(plan_index, 0)) + 1
		completed += 1
	if completed > 0:
		var output = {}
		for id in recipe["output"]:
			output[id] = int(recipe["output"][id]) * completed
		status = "执行 %d 次 · 产出 %s\n用料：%s" % [completed, Data.amount_text(output), material_usage_text(recipe, uses)]
	return {"count": completed, "uses": uses, "status": status}

func simulate_tick(weather: Dictionary, traveling: bool, reserve: int, available: Dictionary, traction_cost: int = 1) -> Dictionary:
	# The preview and actual tick use the same deterministic calculation. Only
	# apply_tick writes back simulated stock, heat, exposure and worker health.
	var exposure = Weather.exposure(weather, wetness, icing)
	var temps = {}
	var results = {}
	var order = production_order()
	var generated = 0
	var heated = 0
	var industrial_energy = 0
	var jobs = 0
	if traveling:
		available["power"] -= traction_cost
	for car in cars:
		var layers = 0
		for module in modules_in_car(car["uid"]):
			if role(module["uid"]) == "insulation":
				layers += 1
		temps[car["uid"]] = Weather.lose_heat(float(car["temp"]), float(weather["outside"]), layers, exposure["ice"])
	# Generator first: finite stock is consumed and both charge and heat are produced.
	for uid in order:
		if role(uid) != "generator":
			continue
		var module = modules[uid]
		if not module["enabled"]:
			results[uid] = {"count": 0, "uses": {}, "status": "发电机已关闭"}
			continue
		var result = run_jobs(uid, available, reserve, int(module["workers"]))
		results[uid] = result
		var recipe = recipe_for(uid)
		generated += int(result["count"]) * int(recipe["output"].get("power", 0))
		temps[module["car_uid"]] = minf(24.0, float(temps[module["car_uid"]]) + float(recipe.get("heat", 0)) * int(result["count"]))
	# Heater priority follows carriage order. Traction reserve is never consumed.
	for uid in order:
		var module = modules[uid]
		var car_uid = module["car_uid"]
		match role(uid):
			"heater":
				var status = "温度达标 · 待机"
				var count = 0
				if not module["enabled"]:
					status = "供暖已关闭"
				elif float(temps[car_uid]) < 12.0:
					if int(available["power"]) - reserve >= 1:
						available["power"] -= 1
						temps[car_uid] = minf(22.0, float(temps[car_uid]) + 20.0)
						heated += 1
						count = 1
						status = "供暖中 · 消耗1电力"
					else:
						status = "供暖暂停 · 保留牵引电力"
				results[uid] = {"count": count, "uses": {}, "status": status}
			"insulation":
				results[uid] = {"count": 0, "uses": {}, "status": "被动保温 · 减少本车散热"}
			"storage":
				results[uid] = {"count": 0, "uses": {}, "status": "储电架 · 容量+20"}
			"icebreaker":
				results[uid] = {"count": 0, "uses": {}, "status": "已就绪 · 解冻期停站破冰"}
	# Industrial production only runs en route, with thermal derating.
	for uid in order:
		if role(uid) != "production":
			continue
		var module = modules[uid]
		var car_uid = module["car_uid"]
		if not traveling:
			results[uid] = {"count": 0, "uses": {}, "status": "停靠 · 待发车生产"}
			continue
		var workers = int(module["workers"])
		var temp = float(temps[car_uid])
		if temp < -20:
			results[uid] = {"count": 0, "uses": {}, "status": "设备冻结 · 暂停生产"}
			continue
		if temp < 0:
			workers = mini(workers, 1)
		var result = run_jobs(uid, available, reserve, workers)
		results[uid] = result
		jobs += int(result["count"])
		industrial_energy += int(result["count"]) * int(recipe_for(uid)["energy"])
		# Each running job releases a small, bounded heat credit, never electricity.
		temps[car_uid] = minf(24.0, float(temps[car_uid]) + 1.5 * int(result["count"]))
	var coldest = 24.0
	for i in range(cars.size()):
		var car_uid = cars[i]["uid"]
		var occupied = i == 0
		for module in modules_in_car(car_uid):
			occupied = occupied or int(module["workers"]) > 0
		if occupied:
			coldest = minf(coldest, float(temps[car_uid]))
	var health = crew_health
	if coldest < -20:
		health -= 8
	elif coldest < 0:
		health -= 2
	elif coldest >= 10:
		health += 1
	return {"stock": available, "temps": temps, "results": results, "weather": weather,
		"wet": exposure["wet"], "ice": exposure["ice"], "health": clampi(health, 0, 100),
		"generated": generated, "heated": heated, "jobs": jobs, "industry": industrial_energy}

func succumb_to_ice_rain(weather: Dictionary, pos: Vector2):
	clock += 1
	fatal_weather = weather.duplicate()
	fatal_position = pos
	crew_health = 0
	end(false, "列车未能及时撤出冰雨禁区，移动文明全军覆没。")

func apply_tick(weather: Dictionary, traveling: bool, reserve: int, traction_cost: int = 1):
	if weather.get("fatal", false):
		succumb_to_ice_rain(weather, train_position())
		return
	var outcome = simulate_tick(weather, traveling, reserve, inventory.duplicate(), traction_cost)
	inventory = outcome["stock"]
	for car in cars:
		car["temp"] = outcome["temps"][car["uid"]]
	for uid in outcome["results"]:
		modules[uid]["last"] = outcome["results"][uid]["status"]
	clock += 1
	wetness = outcome["wet"]
	icing = outcome["ice"]
	crew_health = outcome["health"]
	last_tick = {"generated": outcome["generated"], "heated": outcome["heated"], "jobs": outcome["jobs"], "industry": outcome["industry"]}
	if crew_health <= 0:
		end(false, "持续低温导致乘员状态耗尽，列车远征终止。")

func advance_station():
	if phase == "station":
		apply_tick(Weather.at(station, clock + 1), false, 0)
		if phase != "ended":
			var weather = current_weather()
			record("停靠时钟 %d · %s %d°C · 电力 %d / 健康 %d" % [clock, weather["name"], weather["outside"], stock("power"), crew_health])

func preview_production(uid: int) -> Dictionary:
	var empty = {"count": 0, "uses": {}}
	if phase == "ended" or (phase == "station" and routes.is_empty()):
		return empty
	var route_index = -1
	if phase == "station":
		for i in range(routes.size()):
			if forecast_route(i)["safe"]:
				route_index = i
				break
		if route_index < 0:
			return empty
	var schedule = travel_schedule if phase == "travel" else route_schedule(route_index)
	var index = distance - remaining if phase == "travel" else 0
	var total = remaining_traction() if phase == "travel" else route_cost(route_index)
	if not schedule[index]["impact"].is_empty():
		return empty
	var available = inventory.duplicate()
	if int(available["power"]) < total:
		return empty
	var cost = int(schedule[index]["cost"])
	var outcome = simulate_tick(schedule[index]["weather"], true, total - cost, available, cost)
	return outcome["results"].get(uid, empty)

func material_usage_text(recipe: Dictionary, uses: Dictionary) -> String:
	var plans = Data.material_plans(recipe)
	var descriptions: Array[String] = []
	for i in range(plans.size()):
		if uses.has(i):
			descriptions.append("%s ×%d" % [plans[i]["name"], uses[i]])
	return " / ".join(descriptions)

func adjust_worker(uid: int, delta: int):
	if phase == "ended" or not modules.has(uid) or modules[uid]["car_uid"] == -1:
		return
	var module = modules[uid]
	var count = int(module["workers"])
	var cap = int(Data.MODULES[module["id"]]["slots"])
	var free_workers = maxi(0, crew - allocated())
	module["workers"] = clampi(count + mini(delta, free_workers) if delta > 0 else count + delta, 0, cap)

func move_car(index: int, delta: int):
	if phase != "station":
		return
	var other = index + delta
	if index < 0 or index >= cars.size() or other < 0 or other >= cars.size():
		return
	var value = cars[index]
	cars[index] = cars[other]
	cars[other] = value
	record("调整编组。生产依次按车厢、从左到右、从上到下的模块位置结算。")

func hire():
	if phase != "station" or crew >= MAX_CREW or credits < 30:
		return
	credits -= 30
	crew += 1
	record("招募一名工人，当前工人 %d 名。" % crew)

func generate_world():
	world.generate(rng, Data.STATIONS)
	world_stations.clear()
	for id in world.nodes:
		var node = world.nodes[id]
		var definition: Dictionary
		var order = {}
		if id == "start":
			definition = {"name": "零号铁路港", "faction": "轨道联盟", "kind": "起点", "raw": ["ice", "iron_ore", "coal", "wood", "scrap", "plastic_scrap"], "bias": 4, "desc": "移动工业列车在天气窗口中连接聚落。"}
		elif id == "goal":
			definition = {"name": "新生铁路枢纽", "faction": "轨道联盟", "kind": "区域终点", "raw": ["scrap", "iron_ore", "ice"], "demand": ["structure", "insulation", "repair"], "bias": 8, "desc": "提供结构件、保温与维修物资，恢复区域铁路生命线。"}
		else:
			definition = Data.STATIONS[node["template"]].duplicate(true)
			definition["name"] += " · " + id
			var preferred = ["structure", "insulation", "repair"] if node["pos"].x <= 2 else definition["demand"]
			var item = preferred[rng.randi_range(0, preferred.size() - 1)]
			var amount = 1 if node["pos"].x <= 2 else 2
			order = {"item": item, "qty": amount, "pay": int(Data.ITEMS[item]["price"]) * amount + 20, "rep": 2}
		definition.merge(node, true)
		world_stations[id] = make_station(definition, order)
	for id in world_stations["start"]["deposits"]:
		world_stations["start"]["deposits"][id] = 12

func generate_routes():
	routes.clear()
	if legs >= MAX_LEGS or phase != "station" or initial_draft:
		return
	for link in world.adjacent(station["id"]):
		var target = world_stations[link["id"]]
		var delta = target["pos"].x - station["pos"].x
		var route_label = "前进线路" if delta > 0 else ("绕行线路" if delta == 0 else "返回线路")
		routes.append({"station": target, "ticks": link["ticks"], "overhead": 0, "label": route_label})
	routes.sort_custom(func(a, b): return a["station"]["pos"].x > b["station"]["pos"].x)

func buy_price(id: String) -> int:
	if id == "power":
		return 2
	# Local extraction makes raw supply cheaper, but buy remains above sell.
	return sell_price(id) + 1

func sell_price(id: String) -> int:
	if id == "power":
		return 1
	var base = int(Data.ITEMS[id]["price"])
	if station.get("deposits", {}).has(id):
		base = maxi(1, base - 1)
	var order = station.get("order", {})
	if not order.is_empty() and order["item"] == id and not station.get("order_done", false):
		base += 3
	var weather = current_weather()
	if id in ["coal", "wood", "refined_fuel", "fuel_pack", "ration", "medkit", "insulation"]:
		if weather["thaw"]:
			base += 2
		elif weather["phase"] == Weather.WARNING:
			base += 1
	elif weather["thaw"] and id in ["scrap", "ewaste", "cell"]:
		base = maxi(1, base - 1)
	return base

func buy(id: String, qty: int):
	if phase != "station" or qty <= 0 or not Data.ITEMS.has(id):
		return
	if id == "power" and stock("power") + qty > power_capacity():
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
	if phase != "station" or qty <= 0 or not Data.ITEMS.has(id) or stock(id) < qty:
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
	if not final_station() and draft.is_empty():
		make_draft()

func route_cost(index: int) -> int:
	return int(forecast_route(index)["traction"])

func can_depart(index: int) -> bool:
	return phase == "station" and not initial_draft and draft.is_empty() and legs < MAX_LEGS and index >= 0 and index < routes.size() and stock("power") >= route_cost(index) and forecast_route(index)["safe"]

func depart(index: int):
	if not can_depart(index):
		return
	var route = routes[index]
	travel_schedule = route_schedule(index)
	destination = route["station"]
	distance = int(route["ticks"])
	remaining = distance
	phase = "travel"
	record("驶向 %s，需行驶 %d 回合。先发电、供暖，再工业生产。" % [destination["name"], distance])

func step():
	if phase != "travel":
		return
	var step_data = travel_schedule[distance - remaining]
	var cost = int(step_data["cost"])
	if not step_data["impact"].is_empty():
		succumb_to_ice_rain(step_data["impact"], step_data["impact_pos"])
		return
	if stock("power") < cost:
		end(false, "牵引电力耗尽，列车停在荒野。")
		return
	apply_tick(next_weather(), true, remaining_traction() - cost, cost)
	remaining -= 1
	if phase == "ended":
		return
	var weather = current_weather()
	record("行驶 %d/%d · %s %d°C · 工业 %d 次 · 发电 +%d · 供暖 %d · 电力 %d" % [
		distance - remaining, distance, weather["name"], weather["outside"], last_tick["jobs"], last_tick["generated"], last_tick["heated"], stock("power")])
	if remaining <= 0:
		arrive()

func arrive():
	station = destination
	destination = {}
	visited.append(station["name"])
	legs += 1
	gather_left = 3
	extra_gather = 0
	phase = "station"
	record("抵达 %s。可补给、采集、交易与交付订单。" % station["name"])
	generate_routes()
	if final_station():
		record("抵达区域枢纽：交付最终重建清单才能获胜。")
	elif legs >= MAX_LEGS:
		end(false, "远征航段预算已耗尽，尚未抵达重建枢纽。")

func run_to_station():
	# The bound prevents an accidental loop if the phase changes.
	for _i in range(distance):
		if phase != "travel":
			break
		step()

func end(success: bool, reason: String):
	if phase == "ended":
		return
	archive["runs"] += 1
	if success:
		archive["wins"] += 1
	archive["best_rep"] = maxi(int(archive["best_rep"]), rep)
	if persist_archive:
		var config = ConfigFile.new()
		for key in archive:
			config.set_value("archive", key, archive[key])
		config.save(archive_path)
	phase = "ended"
	end_reason = reason
	last_order = "胜利" if success else "远征终止"
	record(reason)
