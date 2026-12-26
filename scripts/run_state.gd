extends RefCounted
const Development = preload("res://scripts/city_development.gd")
const CAPITAL_ID = Development.CAPITAL
const Cargo = preload("res://scripts/cargo.gd")
const Logistics = preload("res://scripts/logistics.gd")
const Data = preload("res://scripts/game_data.gd")
const Weather = preload("res://scripts/weather.gd")
const BASE_POWER_CAPACITY = 80
const EngineCore = preload("res://scripts/perpetual_engine.gd")
const Infra = preload("res://scripts/infrastructure.gd")
const RailPlanner = preload("res://scripts/rail_planner.gd")
const Regions = preload("res://scripts/regions.gd")
const WorldMap = preload("res://scripts/world_map.gd")
const Survival = preload("res://scripts/city_survival.gd")
const CityEconomy = preload("res://scripts/city_economy.gd")
const Planner = preload("res://scripts/production_planner.gd")
const Queue = preload("res://scripts/production_queue.gd")
const Outpost = preload("res://scripts/outpost.gd")
const SAVE_PATH = "user://train_factory_v17_campaign.save"
const MAX_CARS = 7
const MAX_CREW = 10
const ARCHIVE_PATH = "user://train_factory_archive_v17.cfg"
var rng = RandomNumberGenerator.new()
var inventory = {}
var cars: Array = []
var modules: Dictionary = {}
var next_car_uid = 1
var next_module_uid = 1
var credits = 145
var crew = 6
var rep = 0
var legs = 0
var station: Dictionary = {}
var routes: Array = []
var destination: Dictionary = {}
var draft: Array = []
var unlocked_blueprints: Array[String] = []
var unlocked_techs: Array[String] = []
var initial_draft = false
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
var stock_targets: Dictionary = {}
var stock_floors: Dictionary = {}
var fatal_position: Variant = null
var fatal_weather: Dictionary = {}
var outposts: Dictionary = {}
var guide: Dictionary = {}
var trade_delivered = 0
var business = {}
var shipments: Array = []
var next_shipment_id = 1
var research_project: Dictionary = {}
var engine_mode = "normal"
var heat_budget = 2
var industry_limit = 12
var rail_cache = {}
var rail_cache_context = ""
var tracks = {}
var infrastructure_projects = []
var facilities = {}
var depots = {}
var next_infra_id = 1
var infra_tick = 0
var infra_revision = 0
var projection_cache = {}
var projection_clock = -1


func _init(file_path: String = ARCHIVE_PATH):
	archive_path = file_path
	var config = ConfigFile.new()
	if config.load(archive_path) == OK:
		for key in archive:
			archive[key] = maxi(0, int(config.get_value("archive", key, 0)))

func origin_unlocked(id: String) -> bool:
	return id == "standard" or (id == "salvage" and int(archive["wins"]) >= 1) or (id == "research" and int(archive["wins"]) >= 2)

func stage_name() -> String:
	if outposts.is_empty():
		return "移动工厂"
	if outposts.size() < 3:
		return "地下企业"
	return "铁路工业集团"

func start(seed_override: int = -1, origin: String = "standard"):
	if seed_override == -1:
		rng.randomize()
	else:
		rng.seed = seed_override
	origin_id = origin if origin_unlocked(origin) else "standard"
	rail_cache.clear()
	rail_cache_context = ""
	inventory.clear()
	for id in Data.ITEMS:
		inventory[id] = 0
	# Starter blueprints cover the final manifest, even without optional draws.
	var supplies = {"ice": 3, "biomass": 2, "coal": 8, "wood": 5, "iron_ore": 5, "quartz": 3,
		"scrap": 4, "crude": 3, "plastic_scrap": 4, "ewaste": 2, "cell": 1,
		"power": 38, "steel": 6, "polymer": 6, "glass": 3, "conductor": 2, "refined_fuel": 2}
	for id in supplies:
		inventory[id] = supplies[id]
	credits = 145
	crew = 6
	outposts.clear()
	shipments.clear()
	next_shipment_id = 1
	research_project.clear()
	engine_mode = "normal"
	heat_budget = 2
	industry_limit = EngineCore.BASE_OUTPUT
	guide = {}
	trade_delivered = 0
	business = {"purchases": 0, "sales": 0, "contract_income": 0, "completed": 0, "expired": 0, "units": 0}
	clock = 0
	wetness = 0
	icing = 0
	crew_health = 100
	last_tick.clear()
	stock_targets.clear()
	stock_floors.clear()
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
	tracks = Infra.initialize(world, clock)
	infrastructure_projects.clear()
	facilities.clear()
	depots.clear()
	next_infra_id = 1
	infra_tick = clock
	infra_revision = 0
	projection_cache.clear()
	projection_clock = -1
	station = world_stations[CAPITAL_ID]
	visited.clear()
	visited.append(station["name"])
	var first_car = add_car("standard")
	var second_car = add_car("standard")
	for id in Data.STARTERS:
		unlocked_blueprints.append(id)
	var uid = add_module("material")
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
	initial_draft = false
	generate_routes()
	record("曙光联邦首府 · 零号永动引擎启动。唯一不依赖燃料的移动工业核心，承担城邦重建与运输。")

func record(message: String):
	log.push_front(message)
	if log.size() > 50:
		log.pop_back()

func stock(id: String) -> int:
	return int(inventory.get(id, 0))

func change_stock(id: String, delta: int):
	inventory[id] = clampi(stock(id) + delta, 0, power_capacity()) if id == "power" else stock(id) + delta

func cargo_capacity() -> int:
	var total = 0
	for car in cars:
		total += Data.car_cargo(car)
	return total

func freight_onboard() -> int:
	var total = 0
	for plan in shipments:
		total += int(plan["onboard"])
	return total

func cargo_used() -> int:
	return Cargo.used(inventory) + freight_onboard()

func cargo_free() -> int:
	return maxi(0, cargo_capacity() - cargo_used())

func can_create_shipment(source: String, target: String, item: String, qty: int, source_kind: String = "base", target_kind: String = "base", max_buy: int = 0, min_sell: int = 0) -> bool:
	return Logistics.can_create(self, source, target, item, qty, source_kind, target_kind, max_buy, min_sell)

func create_shipment(source: String, target: String, item: String, qty: int, source_kind: String = "base", target_kind: String = "base", max_buy: int = 0, min_sell: int = 0) -> bool:
	if not can_create_shipment(source, target, item, qty, source_kind, target_kind, max_buy, min_sell):
		return false
	shipments.append({"id": next_shipment_id, "source": source, "target": target, "item": item, "qty": qty, "source_kind": source_kind, "target_kind": target_kind, "max_buy": max_buy, "min_sell": min_sell, "onboard": 0, "delivered": 0, "spent": 0, "earned": 0, "trips": 0, "status": "待装货", "enabled": true})
	next_shipment_id += 1
	record("建立循环物流计划：%s → %s，%s ×%d" % [world_stations[source]["name"], world_stations[target]["name"], Data.item_name(item), qty])
	return true

func shipment_source_available(city: String, kind: String, item: String) -> int:
	return Logistics.source_available(self, city, kind, item)

func shipment_target_space(city: String, kind: String, item: String) -> int:
	return Logistics.target_space(self, city, kind, item)

func set_shipment_prices(id: int, max_buy: int, min_sell: int):
	if phase == "ended":
		return
	for plan in shipments:
		if plan["id"] == id:
			if plan["source_kind"] == "market":
				plan["max_buy"] = clampi(max_buy, 1, 100)
			if plan["target_kind"] == "market":
				plan["min_sell"] = clampi(min_sell, 1, 100)
			return

func service_logistics():
	if phase == "station" and not current_weather().get("fatal", false):
		Logistics.service(self)

func toggle_shipment(id: int):
	if phase == "ended":
		return
	for plan in shipments:
		if plan["id"] == id:
			plan["enabled"] = not plan["enabled"]
			return

func cancel_shipment(id: int):
	if phase != "station":
		return
	for plan in shipments.duplicate():
		if plan["id"] == id:
			# Cargo already occupies train slots; release the consignment into ordinary stock.
			change_stock(plan["item"], int(plan["onboard"]))
			shipments.erase(plan)
			record("取消物流 #%d · 未交付货物转入列车库存" % id)
			return

func shipment_suggestion(plan: Dictionary) -> Dictionary:
	return Logistics.suggestion(self, plan)

func specialize_outpost(city_id: String, industry: String) -> bool:
	if not can_edit_outpost(city_id) or (industry != "general" and not Data.INDUSTRIES.has(industry)) or credits < 20:
		return false
	var base = outposts[city_id]
	if base.specialization == industry:
		return false
	credits -= 20
	base.specialization = industry
	record("地下工厂专业化改造完成 · 20C")
	return true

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
	if car.is_empty():
		return Vector2i.ZERO
	return Data.car_dimensions(car)

func next_car_upgrade(uid: int) -> Dictionary:
	var car = car_for(uid)
	if car.is_empty() or Data.car_level(car) >= 4:
		return {}
	return Data.car_route(car)[Data.car_level(car)]

func can_extend_car(uid: int, axis: String) -> bool:
	var next = next_car_upgrade(uid)
	return phase == "station" and not next.is_empty() and next.step == axis and build_shortfall(next.cost).is_empty()

func extend_car(uid: int, axis: String) -> bool:
	if not can_extend_car(uid, axis):
		return false
	var car = car_for(uid)
	pay_cost(next_car_upgrade(uid).cost)
	car[axis] = true
	record("第 %d 车 · %s Lv.%d · %s 格 · 仓储 %d" % [car_index(uid) + 1, Data.car_name(car), Data.car_level(car), Data.size_text(car_size(uid)), Data.car_cargo(car)])
	return true

func car_batch_bonus(uid: int) -> int:
	var m = modules[uid]
	var car = car_for(m.car_uid)
	if m.workers <= 0 or role(uid) != "production" or car.is_empty():
		return 0
	var path = Data.CAR_PATHS[car.id]
	if m.id in path.get("machines", []):
		return 2 if car.get("final", false) else 1
	if not car.get("final", false):
		return 0
	return int(car.id == "workshop" or (car.id == "heavy" and m.id in ["material", "rolling", "assembly"]))

func can_upgrade_machine(uid: int) -> bool:
	if phase != "station" or not modules.has(uid) or role(uid) != "production" or modules[uid]["car_uid"] == -1:
		return false
	var level = modules[uid].get("level", 1)
	return Data.UPGRADES.has(level) and build_shortfall(Data.UPGRADES[level]).is_empty()

func upgrade_machine(uid: int) -> bool:
	if not can_upgrade_machine(uid):
		return false
	var m = modules[uid]
	var level = m.get("level", 1)
	pay_cost(Data.UPGRADES[level])
	m["level"] = level + 1
	record("%s #%d 升至 Lv.%d" % [Data.MODULES[m.id].name, uid, m.level])
	return true

func specialized(uid: int) -> bool:
	var m = modules[uid]
	if m.car_uid == -1 or m.workers <= 0 or role(uid) != "production":
		return false
	for other in modules.values():
		if other.uid != uid and other.car_uid == m.car_uid and other.id == m.id and other.workers > 0:
			return true
	return false

func batch_capacity(uid: int) -> int:
	var m = modules[uid]
	if m.car_uid == -1 or m.workers <= 0:
		return 0
	return m.workers + car_batch_bonus(uid) + int(m.get("level", 1) >= 2) + int(specialized(uid)) + int(m.id == "recovery" and m.get("level", 1) == 3)

func industrial_recipe(uid: int, index: int) -> Dictionary:
	var m = modules[uid]
	var recipe = Data.MODULES[m.id].recipes[index]
	if m.get("level", 1) < 3 or m.id == "recovery":
		return recipe
	# Keep shared blueprints immutable, including alternative inputs.
	var improved = recipe.duplicate(true)
	for item in improved.output:
		improved.output[item] += 1
	return improved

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
	if role(uid) == "generator":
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

# Prefer the current orientation, then minimum Manhattan distance in row order.
func layout_target(uid: int, car_uid: int, turn_only: bool = false) -> Dictionary:
	if phase != "station" or not modules.has(uid) or car_index(car_uid) < 0:
		return {}
	var m = modules[uid]
	var origin: Vector2i = m["pos"] if m["car_uid"] == car_uid else Vector2i.ZERO
	var orientations = [not m["rotated"]] if turn_only else [m["rotated"], not m["rotated"]]
	for rotated in orientations:
		var limit = car_size(car_uid) - module_size(uid, rotated)
		var best = {}
		var distance = INF
		for y in range(limit.y + 1):
			for x in range(limit.x + 1):
				var pos = Vector2i(x, y)
				var cost = abs(x - origin.x) + abs(y - origin.y)
				if cost < distance and can_place(uid, car_uid, pos, rotated):
					best = {"pos": pos, "rotated": rotated}
					distance = cost
		if not best.is_empty():
			return best
	return {}

func arrange_module(uid: int, car_uid: int, turn_only: bool = false) -> bool:
	var target = layout_target(uid, car_uid, turn_only)
	if target.is_empty():
		return false
	var previous = modules[uid]["rotated"]
	modules[uid]["rotated"] = target["rotated"]
	if place_module(uid, car_uid, target["pos"]):
		return true
	modules[uid]["rotated"] = previous
	return false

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

func set_stock_rule(item: String, qty: int, floor_only: bool = false):
	if phase == "ended" or qty < 0 or qty > 999 or not Data.ITEMS.has(item) or item == "power":
		return
	if not floor_only and item not in Data.MATERIALS and item not in Data.GOODS:
		return
	var rules = stock_floors if floor_only else stock_targets
	if qty == 0:
		rules.erase(item)
	else:
		rules[item] = qty

func set_dispatch(uid: int, auto: bool, priority: int):
	if phase == "ended" or not modules.has(uid) or role(uid) != "production" or modules[uid].car_uid == -1:
		return
	modules[uid]["auto_stock"] = auto
	modules[uid]["priority"] = clampi(priority, 0, 2)

func dispatch_rank(uid: int) -> int:
	var m = modules[uid]
	var rank = int(m.get("priority", 1))
	if not m.get("queue", []).is_empty():
		rank += 3 if m.queue[0].key.begins_with("stock:") else 6
	return rank

# Probe copies only. All machines see the stock left by earlier machines this tick.
func auto_choice(uid: int, available: Dictionary, reserve: int) -> Dictionary:
	var best = {}
	var largest = 0
	var failure = 0
	for index in range(Data.MODULES[modules[uid].id].recipes.size()):
		var recipe = recipe_for(uid, index)
		for item in recipe.output:
			var gap = int(stock_targets.get(item, 0)) - int(available.get(item, 0))
			if gap <= largest:
				continue
			var test = _execute_recipe_once(recipe, Data.material_plans(recipe), -1, available.duplicate(), reserve)
			if test < 0:
				failure = test
				continue
			largest = gap
			best = {"index": index, "limit": ceili(float(gap) / recipe.output[item])}
	if best.is_empty():
		best["status"] = job_failure(failure) if failure < 0 else "自动待机 · 目标已满足或未设置"
	return best

func job_failure(code: int) -> String:
	match code:
		-1: return "缺少原料"
		-2: return "功率预算或电力不足"
		-3: return "储电容量不足 · 停止发电"
		-5: return "原料已达保底 · 暂停生产"
	return "货舱已满 · 暂停生产"

func production_order() -> Array[int]:
	var result: Array[int] = []
	for car in cars:
		for module in modules_in_car(car["uid"]):
			result.append(int(module["uid"]))
	# Stable insertion: ties retain physical order. Keep utility slots unchanged.
	var machines: Array[int] = []
	for uid in result:
		if role(uid) == "production":
			var at = machines.size()
			while at > 0 and dispatch_rank(machines[at - 1]) < dispatch_rank(uid):
				at -= 1
			machines.insert(at, uid)
	var cursor = 0
	for i in range(result.size()):
		if role(result[i]) == "production":
			result[i] = machines[cursor]
			cursor += 1
	return result

func city_development(id: String) -> Dictionary:
	return Development.current(world_stations.get(id, {}))

func development_remaining(id: String, item: String) -> int:
	return Development.remaining(world_stations.get(id, {}), item)

func development_request_id(id: String, item: String) -> int:
	return Development.request_id(world_stations[id], item)

func can_contribute_development(id: String, item: String, qty: int) -> bool:
	return phase == "station" and station["id"] == id and Data.ITEMS.has(item) and qty > 0 and qty <= development_remaining(id, item) and stock(item) >= qty and not current_weather()["fatal"]

func contribute_development(id: String, item: String, qty: int) -> bool:
	if not can_contribute_development(id, item, qty):
		return false
	var city = world_stations[id]
	var stage = Development.current(city)
	var key = id + ":" + str(Development.request_id(city, item)) + ":" + str(city["development"])
	change_stock(item, -qty)
	var completed = Development.contribute(city, item, qty)
	record("%s · 建设投入 %s ×%d（无贸易收入）" % [city["name"], Data.item_name(item), qty])
	if completed or development_remaining(id, item) == 0:
		remove_work_key(key)
	if completed:
		rep += 2
		record("%s 完成%s，发展等级%d，声望+2。新工坊的原料需求将自动进入经济系统。" % [city["name"], stage["name"], city["development"]])
	return true

func research_price(id: String) -> int:
	return 45 if Data.TECHS.has(id) else 28

func research_materials(id: String) -> Dictionary:
	return {"board":1, "conductor":1, "polymer":1} if Data.TECHS.has(id) else {"steel":1, "polymer":1}

func research_required_level(id: String) -> int:
	return 2 if Data.TECHS.has(id) else 1

func research_duration(id: String) -> int:
	var base = 5 if Data.TECHS.has(id) else 3
	return maxi(1, base - maxi(0, int(world_stations[CAPITAL_ID]["development"]) - 2))

func can_research(id: String) -> bool:
	if phase != "station" or station["id"] != CAPITAL_ID or not research_project.is_empty() or credits < research_price(id):
		return false
	if int(station["development"]) < research_required_level(id):
		return false
	if Data.TECHS.has(id):
		if rep < 2 or unlocked_techs.has(id) or (Data.TECHS[id]["module"] != "locomotive" and not unlocked_blueprints.has(Data.TECHS[id]["module"])):
			return false
	elif not Data.MODULES.has(id) or unlocked_blueprints.has(id):
		return false
	for item in research_materials(id):
		if stock(item) < int(research_materials(id)[item]):
			return false
	return true

func research_blueprint(id: String):
	if not can_research(id):
		return
	credits -= research_price(id)
	for item in research_materials(id):
		change_stock(item, -int(research_materials(id)[item]))
	research_project = {"id": id, "remaining": research_duration(id), "total": research_duration(id)}
	record("首府开始科研项目：%s · %d 回合" % [id, research_duration(id)])

func tick_research():
	if research_project.is_empty():
		return
	research_project["remaining"] -= 1
	if research_project["remaining"] > 0:
		return
	var id: String = research_project["id"]
	if Data.TECHS.has(id):
		unlocked_techs.append(id)
		record("首府科研完成：%s。" % Data.TECHS[id]["name"])
	else:
		unlocked_blueprints.append(id)
		record("首府科研完成：%s 制造许可。" % Data.MODULES[id]["name"])
	research_project.clear()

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
	return phase == "station" and id != "generator" and Data.MODULE_COSTS.has(id) and unlocked_blueprints.has(id) and build_shortfall(Data.MODULE_COSTS[id]).is_empty()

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
	var market = {"power": 18 if definition.get("kind") == "能源站" else 8}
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
	return phase == "station" and gather_left > 0 and int(station["deposits"].get(id, 0)) > 0 and gather_rate() > 0 and cargo_free() > 0

func collect(id: String):
	if not can_collect(id):
		return
	var weather = current_weather()
	var amount = mini(cargo_free(), mini(gather_rate(), int(station["deposits"][id])))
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
	if phase != "station" or extra_gather >= 2 or credits < 6:
		return
	credits -= 6
	extra_gather += 1
	gather_left += 1
	record("延长一次停靠作业，支付 6C。剩余采集 %d 次。" % gather_left)

func recipe_for(uid: int, index: int = -1) -> Dictionary:
	var module = modules[uid]
	var recipes: Array = Data.MODULES[module["id"]]["recipes"]
	if recipes.is_empty():
		return {}
	var recipe: Dictionary = industrial_recipe(uid, module["recipe"] if index < 0 else index)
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
		Queue.clear_chains(modules, uid)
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
	Queue.clear_chains(modules, uid)
	modules[uid]["material_mode"] = mode
	modules[uid]["last"] = "用料已设置：自动替代" if mode == -1 else "用料已设置：" + str(plans[mode]["name"])

func missing_materials(inputs: Dictionary) -> Dictionary:
	var missing = {}
	for id in inputs:
		var deficit = int(inputs[id]) - maxi(0, stock(id) - int(stock_floors.get(id, 0)))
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

func engine_output() -> int:
	return EngineCore.output(unlocked_techs)

func traction_draw() -> int:
	return EngineCore.traction(engine_mode, unlocked_techs)

func track_profile(a: String, b: String, when: int = -1) -> Dictionary:
	var key = Infra.key(a, b)
	if not tracks.has(key):
		return {}
	var track = tracks[key]
	if when <= clock:
		return track
	if projection_clock != clock:
		projection_clock = clock
		projection_cache.clear()
	if not projection_cache.has(key):
		projection_cache[key] = [track.duplicate(true)]
	var states: Array = projection_cache[key]
	# Project deterministic weather deterioration, not uncompleted construction.
	while states.size() <= when - clock:
		var next = states.back().duplicate(true)
		Infra.damage_step(next, world, clock + states.size())
		states.append(next)
	return states[when - clock]

func rail_base_ticks(a: String, b: String, when: int = -1) -> int:
	return Infra.ticks(track_profile(a, b, when))

func route_duration(index: int) -> int:
	var base = rail_base_ticks(station["id"], routes[index]["station"]["id"])
	return EngineCore.duration(engine_mode, base) if base > 0 else 0

func invalidate_infrastructure():
	infra_revision += 1
	projection_cache.clear()
	projection_clock = -1
	rail_cache.clear()

func rail_status(key: String) -> Dictionary:
	return tracks.get(key, {})

func has_facility(city: String, kind: String) -> bool:
	return bool(facilities.get(city, {}).get(kind, false))

func depot_stock(city: String, item: String) -> int:
	return int(depots.get(city, {}).get(item, 0))

func depot_free(city: String) -> int:
	return maxi(0, Infra.CAPACITY - Cargo.used(depots[city])) if depots.has(city) else 0

func can_depot_transfer(city: String, item: String, qty: int, to_depot: bool) -> bool:
	return phase == "station" and station["id"] == city and not current_weather()["fatal"] and depots.has(city) and Data.ITEMS.has(item) and item != "power" and qty > 0 and (stock(item) >= qty and depot_free(city) >= qty if to_depot else depot_stock(city, item) >= qty and cargo_free() >= qty)

func depot_transfer(city: String, item: String, qty: int, to_depot: bool):
	if not can_depot_transfer(city, item, qty, to_depot):
		return
	depots[city][item] = depot_stock(city, item) + (qty if to_depot else -qty)
	change_stock(item, -qty if to_depot else qty)
	record("中转仓库 %s %s ×%d。" % ["入库" if to_depot else "出库", Data.item_name(item), qty])

func infrastructure_project(id: int) -> Dictionary:
	for project in infrastructure_projects:
		if project["id"] == id:
			return project
	return {}

func active_infrastructure(target: String) -> Dictionary:
	for project in infrastructure_projects:
		if project["target"] == target and project["state"] != "completed":
			return project
	return {}

func can_start_infrastructure(target: String, kind: String, site: String) -> bool:
	if phase == "ended" or not world_stations.has(site) or not Infra.WORKS.has(kind) or not active_infrastructure(target).is_empty():
		return false
	if kind in ["maintenance", "depot"]:
		return target == site + ":" + kind and not has_facility(site, kind)
	if not tracks.has(target):
		return false
	var track = tracks[target]
	return site in [track["a"], track["b"]] and kind in Infra.options(track)

func start_infrastructure(target: String, kind: String, site: String) -> bool:
	if not can_start_infrastructure(target, kind, site):
		return false
	var spec = Infra.WORKS[kind]
	var turns = int(spec["turns"])
	if kind in ["repair", "restore", "reinforce", "upgrade"] and has_facility(site, "maintenance"):
		turns = maxi(1, turns - 1)
	infrastructure_projects.append({"id": next_infra_id, "target": target, "kind": kind, "site": site, "needs": spec["needs"].duplicate(true), "delivered": {},
		"work_total": turns, "work_left": turns, "state": "materials", "paused": false})
	next_infra_id += 1
	record("登记公共工程：%s · 交货于%s。" % [spec["name"], world_stations[site]["name"]])
	return true

func can_contribute_infrastructure(id: int, item: String, qty: int) -> bool:
	var project = infrastructure_project(id)
	return phase == "station" and not current_weather()["fatal"] and not project.is_empty() and project["state"] == "materials" and station["id"] == project["site"] and qty > 0 and qty <= Infra.remaining(project, item) and stock(item) >= qty

func contribute_infrastructure(id: int, item: String, qty: int) -> bool:
	if not can_contribute_infrastructure(id, item, qty):
		return false
	var project = infrastructure_project(id)
	change_stock(item, -qty)
	project["delivered"][item] = int(project["delivered"].get(item, 0)) + qty
	record("工程 #%d 投入 %s ×%d（无贸易收入）。" % [id, Data.item_name(item), qty])
	if Infra.remaining(project, item) == 0:
		remove_work_key(project["site"] + ":" + str(Infra.request_id(project, item)) + ":1")
	for resource in project["needs"]:
		if Infra.remaining(project, resource) > 0:
			return true
	project["state"] = "building"
	record("工程 #%d 材料齐备，城邦施工队开始施工。" % id)
	return true

func cancel_infrastructure(id: int):
	var project = infrastructure_project(id)
	if phase == "ended" or project.is_empty() or project["state"] != "materials" or not project["delivered"].is_empty():
		return
	for item in project["needs"]:
		remove_work_key(project["site"] + ":" + str(Infra.request_id(project, item)) + ":1")
	infrastructure_projects.erase(project)
	record("取消尚未投入材料的工程 #%d。" % id)

func tick_infrastructure():
	# Actual time advances one tick normally. Repeated economy calls at the same
	# clock cannot create extra damage or extra public construction work.
	if clock <= infra_tick:
		return
	for tick in range(infra_tick + 1, clock + 1):
		for key in tracks:
			var track = tracks[key]
			var before = int(track["condition"])
			if Infra.damage_step(track, world, tick) and int(track["condition"]) != before:
				if int(track["condition"]) == 0:
					record("冰雨损伤：%s—%s 铁路中断。" % [track["a"], track["b"]])
		for project in infrastructure_projects:
			if project["state"] != "building":
				continue
			var blocked = Infra.edge_fatal(world, tracks[project["target"]], tick) if tracks.has(project["target"]) else Weather.at(world_stations[project["site"]], tick)["fatal"]
			project["paused"] = blocked
			if blocked:
				continue
			project["work_left"] -= 1
			if int(project["work_left"]) > 0:
				continue
			if tracks.has(project["target"]):
				var track = tracks[project["target"]]
				track["condition"] = 100
				if project["kind"] == "reinforce":
					track["tier"] = 2
				elif project["kind"] == "upgrade":
					track["tier"] = 3
			else:
				var site = project["site"]
				if not facilities.has(site):
					facilities[site] = {}
				facilities[site][project["kind"]] = true
				if project["kind"] == "depot":
					depots[site] = {}
					for item in Data.RAW + Data.MATERIALS + Data.GOODS:
						depots[site][item] = 0
			project["state"] = "completed"
			rep += 1
			record("公共工程完成：%s · 声望+1。" % Infra.WORKS[project["kind"]]["name"])
	infra_tick = clock
	invalidate_infrastructure()

func set_engine_mode(mode: String) -> bool:
	if phase != "station" or not EngineCore.MODES.has(mode):
		return false
	engine_mode = mode
	record("零号引擎：%s模式，路线预报已更新。" % EngineCore.MODES[mode]["name"])
	return true

func adjust_heat_budget(delta: int):
	if phase != "ended":
		heat_budget = clampi(heat_budget + delta, 0, engine_output())

func adjust_industry_limit(delta: int):
	if phase != "ended":
		industry_limit = clampi(industry_limit + delta, 0, engine_output())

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
	var tick = clock if departure_tick < 0 else departure_tick
	var base = rail_base_ticks(station["id"], route["station"]["id"], tick)
	return RailPlanner.schedule(station, route["station"], base, engine_mode, unlocked_techs, tick, world.front_offset, int(route["ticks"])) if base > 0 else []

func rail_plan(target: String) -> Dictionary:
	# Topology and forecast are deterministic; cache only the current navigation context.
	var context = str([clock, phase, station["id"], destination.get("id", ""), remaining, engine_mode, infra_revision])
	if context != rail_cache_context:
		rail_cache_context = context
		rail_cache.clear()
	if not rail_cache.has(target):
		rail_cache[target] = RailPlanner.search(self, target)
	return rail_cache[target]

func follow_rail_plan(target: String) -> bool:
	if phase != "station":
		return false
	var plan = rail_plan(target)
	if not plan["found"] or plan["actions"].is_empty():
		return false
	if plan["actions"][0]["kind"] == "wait":
		if next_weather()["fatal"]:
			return false
		wait_station()
		return true
	if int(plan["route"]) >= 0 and can_depart(plan["route"]):
		depart(plan["route"])
		return true
	return false

func forecast_route(index: int, departure_tick: int = -1) -> Dictionary:
	var low = 999
	var phases: Array[String] = []
	var traction = 0
	var first_fatal = 0
	var schedule = route_schedule(index, departure_tick)
	if schedule.is_empty():
		return {"low": 0, "safe": false, "closed": true, "first_fatal": 0, "phases": ["铁路中断"], "arrival": "无法通行", "arrival_temp": 0, "traction": 0}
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
	return {"low": low, "safe": first_fatal == 0, "closed": false, "first_fatal": first_fatal, "phases": phases,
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
		record("停靠等待一回合：地下据点与城邦继续运作，车载普通工业暂停。")
		advance_station()

func _execute_recipe_once(recipe: Dictionary, plans: Array, mode: int, available: Dictionary, reserve: int) -> int:
	var usable = available if stock_floors.is_empty() else available.duplicate()
	for item in stock_floors:
		usable[item] = maxi(0, int(available.get(item, 0)) - stock_floors[item])
	var plan_index = _choose_material_plan(plans, mode, usable)
	if plan_index < 0:
		return -5 if not stock_floors.is_empty() and _choose_material_plan(plans, mode, available) >= 0 else -1
	var energy = int(recipe.get("energy", 1))
	if energy > 0 and int(available.get("power", 0)) - reserve < energy:
		return -2
	var charge = int(recipe["output"].get("power", 0))
	if charge > 0 and int(available.get("power", 0)) + charge > power_capacity():
		return -3
	if Cargo.used(available) + freight_onboard() + Cargo.delta(plans[plan_index]["input"], recipe["output"]) > cargo_capacity():
		return -4
	available["power"] -= energy
	for id in plans[plan_index]["input"]:
		available[id] = int(available.get(id, 0)) - int(plans[plan_index]["input"][id])
	for id in recipe["output"]:
		available[id] = int(available.get(id, 0)) + int(recipe["output"][id])
	return plan_index

func run_jobs(uid: int, available: Dictionary, reserve: int, max_jobs: int) -> Dictionary:
	var module = modules[uid]
	var recipe = recipe_for(uid)
	if not Queue.ready(module, Queue.stages(modules)):
		return {"count": 0, "uses": {}, "status": "上游工序尚未完成"}
	var mode = int(module["material_mode"])
	var index = int(module.recipe)
	var automatic = module.get("auto_stock", false) and module.get("queue", []).is_empty()
	if automatic:
		var choice = auto_choice(uid, available, reserve)
		if not choice.has("index"):
			return {"count": 0, "uses": {}, "status": choice.status}
		index = choice.index
		recipe = recipe_for(uid, index)
		mode = -1
		max_jobs = mini(max_jobs, choice.limit)
	else:
		max_jobs = Queue.limit(module, max_jobs)
	if not automatic and module.get("queue_mode", false) and max_jobs == 0 and module.get("queue", []).is_empty():
		return {"count": 0, "uses": {}, "status": "计划完成 · 待机"}
	var plans = Data.material_plans(recipe)
	var uses = {}
	var completed = 0
	var status = "待机 · 未分配工人"
	var inputs = {}
	var output = {}
	for _worker in range(max_jobs):
		var plan_index = _execute_recipe_once(recipe, plans, mode, available, reserve)
		if plan_index < 0:
			status = job_failure(plan_index)
			break
		uses[plan_index] = int(uses.get(plan_index, 0)) + 1
		for item in plans[plan_index]["input"]:
			inputs[item] = inputs.get(item, 0) + plans[plan_index]["input"][item]
		completed += 1
	var blocked = status if completed < max_jobs else ""
	if completed > 0:
		for id in recipe["output"]:
			output[id] = int(recipe["output"][id]) * completed
		status = "执行 %d 次 · 产出 %s\n用料：%s" % [completed, Data.amount_text(output), material_usage_text(recipe, uses)]
		if not blocked.is_empty():
			status += "\n剩余批次：" + blocked
	return {"recipe_index": index, "recipe_name": recipe.name, "count": completed, "uses": uses, "status": status, "inputs": inputs,
		"outputs": output, "energy": completed * int(recipe.get("energy", 1)), "blocked": blocked}

func simulate_tick(weather: Dictionary, traveling: bool, _reserve: int, available: Dictionary, traction_cost: int = -1) -> Dictionary:
	# The preview and actual tick use the same deterministic calculation. Only
	# apply_tick writes back simulated stock, heat, exposure and worker health.
	var exposure = Weather.exposure(weather, wetness, icing)
	var temps = {}
	var results = {}
	var order = production_order()
	var output = engine_output()
	var initial_power = int(available["power"])
	var traction = (traction_draw() if traction_cost < 0 else traction_cost) if traveling else 0
	available["power"] += output - traction
	var heated = 0
	var industrial_energy = 0
	var jobs = 0
	for car in cars:
		var layers = 0
		for module in modules_in_car(car["uid"]):
			if role(module["uid"]) == "insulation":
				layers += 1
		temps[car["uid"]] = Weather.lose_heat(float(car["temp"]), float(weather["outside"]), layers, exposure["ice"])
	# The core supplies traction first, then heating; unused heat allocation can be used by industry.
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
					if heated < mini(heat_budget, output - traction):
						available["power"] -= 1
						temps[car_uid] = minf(22.0, float(temps[car_uid]) + 20.0)
						heated += 1
						count = 1
						status = "供暖中 · 消耗1电力"
					else:
						status = "供暖暂停 · 功率预算不足"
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
		var workers = batch_capacity(uid)
		var temp = float(temps[car_uid])
		if temp < -20:
			results[uid] = {"count": 0, "uses": {}, "status": "设备冻结 · 暂停生产"}
			continue
		if temp < 0:
			workers = mini(workers, 1)
		var budget = maxi(0, mini(industry_limit, output - traction - heated) - industrial_energy)
		var result = run_jobs(uid, available, maxi(0, int(available["power"]) - budget), workers)
		results[uid] = result
		jobs += int(result["count"])
		industrial_energy += int(result.get("energy", 0))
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
	var overflow = maxi(0, int(available["power"]) - power_capacity())
	available["power"] = mini(int(available["power"]), power_capacity())
	return {"stock": available, "temps": temps, "results": results, "weather": weather,
		"wet": exposure["wet"], "ice": exposure["ice"], "health": clampi(health, 0, 100),
		"generated": output - overflow, "output": output, "traction": traction, "wasted": overflow, "buffer_delta": int(available["power"]) - initial_power, "heated": heated, "jobs": jobs, "industry": industrial_energy}

func succumb_to_ice_rain(weather: Dictionary, pos: Vector2):
	clock += 1
	fatal_weather = weather.duplicate()
	fatal_position = pos
	crew_health = 0
	end(false, "列车未能及时撤出冰雨禁区，本次经营终止。")

func apply_tick(weather: Dictionary, traveling: bool, reserve: int, traction_cost: int = -1):
	if weather.get("fatal", false):
		succumb_to_ice_rain(weather, train_position())
		return
	var outcome = simulate_tick(weather, traveling, reserve, inventory.duplicate(), traction_cost)
	if traveling and outcome.jobs > 0:
		guide["produced"] = true
	inventory = outcome["stock"]
	var flows = {}
	for car in cars:
		car["temp"] = outcome["temps"][car["uid"]]
	for uid in outcome["results"]:
		modules[uid]["last"] = outcome["results"][uid]["status"]
		if role(uid) == "production":
			var flow = outcome["results"][uid]
			flow["capacity"] = batch_capacity(uid)
			flow["recipe_name"] = flow.get("recipe_name", recipe_for(uid)["name"])
			flow["car_number"] = car_index(modules[uid]["car_uid"]) + 1
			flows[uid] = flow
			Queue.consume(modules[uid], int(flow["count"]))
	clock += 1
	advance_economy()
	wetness = outcome["wet"]
	icing = outcome["ice"]
	crew_health = outcome["health"]
	last_tick = {"flows": flows, "clock": clock}
	for key in ["generated", "output", "traction", "wasted", "buffer_delta", "heated", "jobs", "industry"]:
		last_tick[key] = outcome[key]
	if crew_health <= 0:
		end(false, "持续低温导致乘员状态耗尽，列车经营终止。")

func advance_station():
	if phase == "station":
		apply_tick(Weather.at(station, clock + 1), false, 0)
		if phase != "ended":
			var weather = current_weather()
			record("停靠时钟 %d · %s %d°C · 电力 %d / 健康 %d" % [clock, weather["name"], weather["outside"], stock("power"), crew_health])

func preview_production(uid: int) -> Dictionary:
	return preview_jobs().get(uid, {"count": 0, "uses": {}})

func preview_jobs() -> Dictionary:
	if phase == "ended" or (phase == "station" and routes.is_empty()):
		return {}
	var route_index = -1
	if phase == "station":
		for i in range(routes.size()):
			if forecast_route(i)["safe"]:
				route_index = i
				break
		if route_index < 0:
			return {}
	var schedule = travel_schedule if phase == "travel" else route_schedule(route_index)
	var index = distance - remaining if phase == "travel" else 0
	if not schedule[index]["impact"].is_empty():
		return {}
	var available = inventory.duplicate()
	var cost = int(schedule[index]["cost"])
	var outcome = simulate_tick(schedule[index]["weather"], true, 0, available, cost)
	return outcome["results"]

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
	var ordinal = 0
	for id in world.nodes:
		var node = world.nodes[id]
		var definition: Dictionary
		if id == "start":
			definition = {"name": "零号铁路港", "faction": "轨道联盟", "kind": "起点", "raw": ["ice", "iron_ore", "coal", "wood", "scrap", "plastic_scrap"], "bias": 4, "desc": "铁路港的地下城邦欢迎独立工业集团。"}
		elif id == CAPITAL_ID:
			definition = {"name": "曙光联邦首府", "faction": "地下联邦", "kind": "首府", "raw": ["ice", "iron_ore", "coal", "wood", "scrap", "plastic_scrap"], "bias": 4, "desc": "地图中央的联邦首府；推进首府发展可提高全局科研能力。"}
		elif id == "goal":
			definition = {"name": "新生铁路枢纽", "faction": "轨道联盟", "kind": "区域终点", "raw": ["scrap", "iron_ore", "ice"], "demand": ["structure", "insulation", "repair"], "bias": 8, "desc": "曾是区域交通中心的地下工业商港。"}
		else:
			definition = Data.STATIONS[node["template"]].duplicate(true)
			definition["name"] += " · " + id
		definition.merge(node, true)
		var city = make_station(definition, {})
		CityEconomy.initialize(city, ordinal)
		world_stations[id] = city
		ordinal += 1
	for id in world_stations["start"]["deposits"]:
		world_stations["start"]["deposits"][id] = 12
	for id in world_stations[CAPITAL_ID]["deposits"]:
		world_stations[CAPITAL_ID]["deposits"][id] = 12

func advance_economy():
	tick_infrastructure()
	for city in world_stations.values():
		for order in city["contracts"]:
			if clock > int(order["deadline"]):
				remove_work_key(city["id"] + ":" + str(order["id"]) + ":" + str(order["remaining"]))
		var before = int(city["population"])
		var missed = CityEconomy.tick_city(city, clock)
		if before != int(city["population"]) and city["id"] == station["id"]:
			record("%s：人口 %d → %d（%s）。" % [city["name"], before, city["population"], Survival.status(city)])
		if missed > 0:
			business["expired"] += missed
			rep = maxi(0, rep - missed)
			record("%s：%d 份已接受合同逾期，声望 -%d" % [city["name"], missed, missed])
	for base in outposts.values():
		base.tick(unlocked_techs)
	tick_research()

func active_order(city: Dictionary) -> bool:
	return not city["order_done"] and not city["order"].is_empty() and clock <= int(city["order"]["deadline"])

func can_buy_outpost() -> bool:
	return phase == "station" and not outposts.has(station["id"]) and credits >= int(station["land_price"])

func buy_outpost():
	if not can_buy_outpost():
		return false
	credits -= int(station["land_price"])
	station["treasury"] += int(station["land_price"])
	outposts[station["id"]] = Outpost.new(station["id"])
	record("购置 %s 地下工业地块（8×4）。仓储与生产独立于列车。" % station["name"])
	return true

func get_outpost(id: String):
	return outposts.get(id, null)

func can_edit_outpost(id: String) -> bool:
	return phase == "station" and station["id"] == id and outposts.has(id)

func can_build_outpost_module(city_id: String, id: String) -> bool:
	if not can_edit_outpost(city_id) or not unlocked_blueprints.has(id) or not Data.MODULE_COSTS.has(id) or Data.MODULES[id]["role"] not in ["generator", "production", "storage"]:
		return false
	var base = outposts[city_id]
	var cost = Data.MODULE_COSTS[id]
	if credits < int(cost["credits"]):
		return false
	for item in cost["materials"]:
		if base.stock(item) < int(cost["materials"][item]):
			return false
	return true

func build_outpost_module(city_id: String, id: String) -> int:
	if not can_build_outpost_module(city_id, id):
		return -1
	var base = outposts[city_id]
	var cost = Data.MODULE_COSTS[id]
	credits -= int(cost["credits"])
	for item in cost["materials"]:
		base.inventory[item] -= int(cost["materials"][item])
	var uid = base.add_module(id)
	record("%s · 制造 %s，请安装到地下房间。" % [world_stations[city_id]["name"], Data.MODULES[id]["name"]])
	return uid

func outpost_place(city_id: String, uid: int, _room: int, pos: Vector2i) -> bool:
	if not can_edit_outpost(city_id):
		return false
	var base = outposts[city_id]
	base.editable = true
	return base.place_module(uid, 1, pos)

func outpost_rotate(city_id: String, uid: int):
	if can_edit_outpost(city_id):
		outposts[city_id].editable = true
		outposts[city_id].rotate_module(uid)

func outpost_uninstall(city_id: String, uid: int):
	if can_edit_outpost(city_id):
		outposts[city_id].editable = true
		outposts[city_id].uninstall_module(uid)

func outpost_recipe(city_id: String, uid: int, index: int):
	if not can_edit_outpost(city_id):
		return
	var base = outposts[city_id]
	if not base.modules.has(uid):
		return
	var module = base.modules[uid]
	if index >= 0 and index < Data.MODULES[module["id"]]["recipes"].size():
		Queue.clear_chains(base.modules, uid)
		module["recipe"] = index
		module["material_mode"] = -1

func outpost_material(city_id: String, uid: int, index: int):
	if not can_edit_outpost(city_id):
		return
	var base = outposts[city_id]
	if not base.modules.has(uid):
		return
	var module = base.modules[uid]
	var recipes = Data.MODULES[module["id"]]["recipes"]
	if not recipes.is_empty() and index >= -1 and index < Data.material_plans(recipes[module["recipe"]]).size():
		Queue.clear_chains(base.modules, uid)
		module["material_mode"] = index

func outpost_workers(city_id: String, uid: int, delta: int):
	if not can_edit_outpost(city_id) or abs(delta) != 1:
		return
	var base = outposts[city_id]
	if not base.modules.has(uid) or base.modules[uid]["car_uid"] == -1:
		return
	var module = base.modules[uid]
	var max_workers = mini(int(Data.MODULES[module["id"]]["slots"]), int(module["workers"]) + Outpost.WORKERS - base.allocated())
	module["workers"] = clampi(int(module["workers"]) + delta, 0, max_workers)

func outpost_enable(city_id: String, uid: int):
	if can_edit_outpost(city_id) and outposts[city_id].modules.has(uid):
		var module = outposts[city_id].modules[uid]
		module["enabled"] = not module["enabled"]

func can_transfer(city_id: String, id: String, qty: int, to_base: bool) -> bool:
	if not can_edit_outpost(city_id) or not Data.ITEMS.has(id) or qty <= 0:
		return false
	var base = outposts[city_id]
	if to_base:
		return stock(id) >= qty and (base.stock(id) + qty <= base.power_capacity() if id == "power" else qty <= base.cargo_free())
	return base.stock(id) >= qty and (stock(id) + qty <= power_capacity() if id == "power" else qty <= cargo_free())

func transfer(city_id: String, id: String, qty: int, to_base: bool):
	if not can_transfer(city_id, id, qty, to_base):
		return
	var base = outposts[city_id]
	change_stock(id, -qty if to_base else qty)
	base.inventory[id] += qty if to_base else -qty
	record("%s %s ×%d" % ["装入据点" if to_base else "装入列车", Data.item_name(id), qty])

func generate_routes():
	routes.clear()
	if phase != "station":
		return
	for link in world.adjacent(station["id"]):
		var target = world_stations[link["id"]]
		var delta = target["pos"].x - station["pos"].x
		var route_label = "前进线路" if delta > 0 else ("绕行线路" if delta == 0 else "返回线路")
		routes.append({"station": target, "ticks": link["ticks"], "overhead": 0, "label": route_label})
	routes.sort_custom(func(a, b): return a["station"]["pos"].x > b["station"]["pos"].x)

func trade_opportunities(item: String, desired: int = 5) -> Array:
	var result = []
	if not Data.ITEMS.has(item) or item == "power" or desired <= 0:
		return result
	# Market snapshots, not reservations. Only positive gross spreads shown.
	for source in world_stations:
		var available = mini(desired, market_available(source, item))
		if available <= 0:
			continue
		for target in world_stations:
			if source == target:
				continue
			var city = world_stations[target]
			var qty = mini(available, CityEconomy.MARKET_LIMIT - int(city["market"][item]))
			var funds = int(city["treasury"]) - CityEconomy.reserved(city)
			while qty > 0 and market_quote(target, item, qty, false) > funds:
				qty -= 1
			if qty <= 0:
				continue
			var buy_cost = market_quote(source, item, qty, true)
			var sell_value = market_quote(target, item, qty, false)
			if sell_value <= buy_cost:
				continue
			var ticks = Planner.distance(world, source, target, engine_mode, self)
			result.append({"source": source, "target": target, "item": item, "qty": qty, "buy": buy_cost, "sell": sell_value, "margin": sell_value - buy_cost,
				"max_buy": buy_cost - market_quote(source, item, qty - 1, true),
				"min_sell": sell_value - market_quote(target, item, qty - 1, false),
				"ticks": ticks, "score": float(sell_value - buy_cost) / maxi(1, ticks)})
	result.sort_custom(func(a,b): return a["score"] > b["score"] if a["score"] != b["score"] else a["margin"] > b["margin"])
	return result.slice(0, 8)

func market_unit_for(city: Dictionary, id: String, amount: int, needs: Dictionary = {}) -> int:
	if id == "power":
		return 1
	var base = int(Data.ITEMS[id]["price"])
	if id in city.get("raw", []):
		base -= 1
	if id in city.get("products", []):
		base -= 2
	var target = int(needs.get(id, {}).get("target", 0))
	if target > 0:
		base += mini(4, maxi(0, ceili(float(target - amount) / 3.0)))
	base += 3 if amount <= 2 else (1 if amount <= 5 else (-2 if amount >= 15 else 0))
	var weather = Weather.at(city, clock)
	if id in ["coal", "wood", "refined_fuel", "fuel_pack", "ration", "medkit", "insulation"]:
		base += 2 if weather["thaw"] else (1 if weather["phase"] == Weather.WARNING else 0)
	return maxi(1, base)

func market_unit(id: String, amount: int) -> int:
	return market_unit_for(station, id, amount, CityEconomy.requirements(station))

func market_quote(city_id: String, id: String, qty: int, buying: bool) -> int:
	var city = world_stations[city_id]
	var amount = int(city["market"].get(id, 0))
	var needs = CityEconomy.requirements(city)
	var total = 0
	for i in range(qty):
		total += market_unit_for(city, id, amount - i - 1 if buying else amount + i, needs) + (1 if buying else 0)
	return total

func trade_quote(id: String, qty: int, buying: bool) -> int:
	return market_quote(station["id"], id, qty, buying)

func buy_price(id: String) -> int:
	return trade_quote(id, 1, true)

func sell_price(id: String) -> int:
	return trade_quote(id, 1, false)

func market_available(city_id: String, id: String) -> int:
	var city = world_stations[city_id]
	# Goods currently requested by a city's own live orders cannot be bought back
	# at that same market and immediately delivered for the contract premium.
	for order in city["contracts"]:
		if order["item"] == id:
			return 0
	return maxi(0, int(city["market"].get(id, 0)) - Survival.reserve(city, id))

func can_buy(id: String, qty: int) -> bool:
	return phase == "station" and Data.ITEMS.has(id) and qty > 0 and market_available(station["id"], id) >= qty and credits >= trade_quote(id, qty, true) and (stock(id) + qty <= power_capacity() if id == "power" else qty <= cargo_free())

func can_sell(id: String, qty: int) -> bool:
	return phase == "station" and id != "power" and Data.ITEMS.has(id) and qty > 0 and stock(id) >= qty and int(station["market"].get(id, 0)) + qty <= (100 if id == "power" else CityEconomy.MARKET_LIMIT) and int(station["treasury"]) - CityEconomy.reserved(station) >= trade_quote(id, qty, false)

func can_supply_city_power(qty: int) -> bool:
	return phase == "station" and qty > 0 and stock("power") >= qty and int(station["market"]["power"]) + qty <= 100

func supply_city_power(qty: int) -> bool:
	if not can_supply_city_power(qty):
		return false
	change_stock("power", -qty)
	station["market"]["power"] += qty
	station["power_received"] = int(station.get("power_received", 0)) + qty
	record("向 %s 的地下电网供给 %d 电力，无交易收入。" % [station["name"], qty])
	return true

func buy(id: String, qty: int):
	if not can_buy(id, qty):
		return
	var cost = trade_quote(id, qty, true)
	credits -= cost
	business["purchases"] += cost
	station["treasury"] += cost
	station["market"][id] -= qty
	change_stock(id, qty)
	record("购入 %s ×%d，支付 %dC。" % [Data.item_name(id), qty, cost])

func sell(id: String, qty: int):
	if not can_sell(id, qty):
		return
	var pay = trade_quote(id, qty, false)
	change_stock(id, -qty)
	credits += pay
	business["sales"] += pay
	station["treasury"] -= pay
	station["market"][id] += qty
	record("出售 %s ×%d，获得 %dC。" % [Data.item_name(id), qty, pay])

func contract(city_id: String, id: int) -> Dictionary:
	if id <= -10000:
		for project in infrastructure_projects:
			if project["site"] == city_id and project["state"] == "materials":
				for item in project["needs"]:
					if Infra.request_id(project, item) == id and Infra.remaining(project, item) > 0:
						return Infra.request(project, item)
		return {}
	if id <= -100:
		return Development.request(world_stations.get(city_id, {}), id)
	return CityEconomy.find(world_stations.get(city_id, {}), id)

func accept_contract(city_id: String, id: int) -> bool:
	var order = contract(city_id, id)
	if phase == "ended" or order.is_empty() or order["state"] != "open" or clock > int(order["deadline"]):
		return false
	order["state"] = "accepted"
	guide["accepted"] = true
	CityEconomy.sync_summary(world_stations[city_id])
	record("接受 %s · %s ×%d" % [world_stations[city_id]["name"], Data.item_name(order["item"]), order["qty"]])
	return true

func max_delivery(id: int) -> int:
	if phase != "station":
		return 0
	var order = contract(station["id"], id)
	if order.is_empty() or order["state"] != "accepted" or clock > int(order["deadline"]):
		return 0
	if order.get("development_project", false):
		return 0
	return maxi(0, mini(CityEconomy.outstanding(order), mini(stock(order["item"]), CityEconomy.MARKET_LIMIT - int(station["market"][order["item"]]))))

func can_fulfill(id: int = -1, quantity: int = -1) -> bool:
	if phase != "station" or current_weather()["fatal"]:
		return false
	var order = station["order"] if id == -1 else contract(station["id"], id)
	if not order.is_empty() and order.get("infrastructure_project", false):
		return can_contribute_infrastructure(order["project_id"], order["item"], order["qty"])
	if not order.is_empty() and order.get("development_project", false):
		return can_contribute_development(station["id"], order["item"], order["qty"])
	if order.is_empty() or order["state"] != "accepted" or clock > int(order["deadline"]):
		return false
	var qty = CityEconomy.outstanding(order) if quantity == -1 else quantity
	return qty > 0 and qty <= max_delivery(order["id"]) and int(station["treasury"]) >= CityEconomy.payment_for(order, qty)

func fulfill(id: int = -1, quantity: int = -1):
	if not can_fulfill(id, quantity):
		return
	var order = station["order"] if id == -1 else contract(station["id"], id)
	if order.get("infrastructure_project", false):
		contribute_infrastructure(order["project_id"], order["item"], order["qty"])
		return
	if order.get("development_project", false):
		contribute_development(station["id"], order["item"], order["qty"])
		return
	var qty = CityEconomy.outstanding(order) if quantity == -1 else quantity
	var key = station["id"] + ":" + str(order["id"]) + ":" + str(order["remaining"])
	change_stock(order["item"], -qty)
	var result = CityEconomy.fulfill(station, clock, order, qty)
	credits += int(result["pay"])
	business["contract_income"] += int(result["pay"])
	business["units"] += qty
	if result["installment_done"]:
		rep += int(order["rep"])
		trade_delivered += 1
		remove_work_key(key)
	if result["finished"]:
		business["completed"] += 1
	last_order = Data.item_name(order["item"])
	record("合同 #%d：%s ×%d。到账 %dC%s。" % [order["id"], last_order, qty, result["pay"], " · 本期完成" if result["installment_done"] else " · 部分交付"])

func remove_work_key(key: String):
	Queue.remove_key(modules, key)
	for base in outposts.values():
		Queue.remove_key(base.modules, key)

func cancel_contract_plan(city_id: String, id: int):
	var order = contract(city_id, id)
	if not order.is_empty() and phase != "ended":
		remove_work_key(city_id + ":" + str(id) + ":" + str(order["remaining"]))
		record("已撤销合同生产计划，已生产的货物保留。")

func plan_contract(city_id: String, id: int, location: String = "train") -> Dictionary:
	return Planner.plan(self, city_id, id, location)

func plan_stock(item: String, quantity: int, location: String = "train") -> Dictionary:
	return Planner.stock_plan(self, item, quantity, location)

func queue_stock(item: String, quantity: int, location: String = "train") -> bool:
	if phase == "ended" or (location != "train" and not can_edit_outpost(location)):
		return false
	var plan = plan_stock(item, quantity, location)
	if not plan.get("can_queue", false):
		return false
	var target_modules = modules if location == "train" else outposts[location].modules
	for stage in plan["steps"]:
		Queue.enqueue(target_modules[stage["uid"]], stage["recipe"], stage["mode"], stage["jobs"], plan["key"], stage["stage"])
	record("备货计划：%s · 目标库存%d · %d批。" % [Data.item_name(item), quantity, plan["total_jobs"]])
	return true

func cancel_stock_plan(item: String, location: String):
	if phase != "ended" and (location == "train" or can_edit_outpost(location)):
		remove_work_key("stock:" + location + ":" + item)

func queue_contract(city_id: String, id: int, location: String = "train") -> bool:
	var order = contract(city_id, id)
	if phase == "ended" or order.is_empty() or order["state"] != "accepted":
		return false
	if location != "train" and not can_edit_outpost(location):
		return false
	var plan = plan_contract(city_id, id, location)
	if not plan.get("can_queue", false):
		return false
	var target_modules = modules if location == "train" else outposts[location].modules
	var key = city_id + ":" + str(id) + ":" + str(order["remaining"])
	for stage in plan["steps"]:
		var module = target_modules[stage["uid"]]
		Queue.enqueue(module, stage["recipe"], stage["mode"], stage["jobs"], key, stage["stage"])
		if location == "train":
			var tasks = module.queue
			var task = tasks.pop_back()
			var at = tasks.size()
			while at > 0 and tasks[at - 1].key.begins_with("stock:"):
				at -= 1
			tasks.insert(at, task)
			Queue.activate(module)
	record("多级生产计划：%s · %d 道工序 / %d 批" % [Data.item_name(order["item"]), plan["steps"].size(), plan["total_jobs"]])
	return true

func clear_production_queue(location: String, uid: int):
	if phase == "ended" or (location != "train" and not can_edit_outpost(location)):
		return
	var target_modules = modules if location == "train" else outposts[location].modules
	if target_modules.has(uid):
		Queue.clear_chains(target_modules, uid)

func route_cost(index: int) -> int:
	return int(forecast_route(index)["traction"])

func can_depart(index: int) -> bool:
	return phase == "station" and index >= 0 and index < routes.size() and traction_draw() <= engine_output() and forecast_route(index)["safe"]

func city_snapshot(city: Dictionary) -> Dictionary:
	var quotes = {}
	for item in city.raw + city.products:
		if item != "power" and market_available(city.id, item) > 0:
			quotes[item] = market_quote(city.id, item, 1, true)
	return {"clock": clock, "population": city.population, "level": city.development,
		"stability": city.survival.stability, "quotes": quotes}

func city_changes(city: Dictionary) -> String:
	var old = city.get("departure_snapshot", {})
	if old.is_empty():
		return ""
	return "距上次离站 %d 回合 · 人口 %+d · 稳定度 %+d · 发展等级 %+d" % [
		clock - old.clock, city.population - old.population, city.survival.stability - old.stability, city.development - old.level]

func depart(index: int):
	if not can_depart(index):
		return
	station["departure_snapshot"] = city_snapshot(station)
	var route = routes[index]
	travel_schedule = route_schedule(index)
	destination = route["station"]
	distance = travel_schedule.size()
	remaining = distance
	phase = "travel"
	for base in outposts.values():
		base.editable = false
	record("驶向 %s，需行驶 %d 回合。先发电、供暖，再工业生产。" % [destination["name"], distance])

func step():
	if phase != "travel":
		return
	var step_data = travel_schedule[distance - remaining]
	var cost = int(step_data["cost"])
	if not step_data["impact"].is_empty():
		succumb_to_ice_rain(step_data["impact"], step_data["impact_pos"])
		return
	if cost > engine_output():
		end(false, "牵引功率超过引擎极限，经营终止。")
		return
	apply_tick(next_weather(), true, 0, cost)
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
	if station.has("departure_snapshot"):
		record(city_changes(station))
	generate_routes()
	service_logistics()

func run_to_station():
	# The bound prevents an accidental loop if the phase changes.
	for _i in range(distance):
		if phase != "travel":
			break
		step()

const SAVE_FIELDS = ["inventory", "cars", "modules", "next_car_uid", "next_module_uid", "credits", "crew", "rep", "legs", "unlocked_blueprints", "unlocked_techs", "gather_left", "extra_gather", "clock", "wetness", "icing", "crew_health", "last_tick", "visited", "origin_id", "trade_delivered", "last_order", "shipments", "next_shipment_id", "research_project", "engine_mode", "heat_budget", "industry_limit", "business", "tracks", "infrastructure_projects", "facilities", "depots", "next_infra_id", "infra_tick", "infra_revision"]

func save_campaign(path: String = SAVE_PATH) -> bool:
	if phase != "station":
		record("仅可在安全停靠站保存经营进度。")
		return false
	var data = {"version": 17, "guide": guide, "stock_targets": stock_targets, "stock_floors": stock_floors, "station_id": station["id"], "nodes": world.nodes, "edges": world.edges,
		"front_offset": world.front_offset, "cities": world_stations, "rng_state": rng.state, "bases": {}}
	for key in SAVE_FIELDS:
		data[key] = get(key)
	for id in outposts:
		data["bases"][id] = outposts[id].snapshot()
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		record("存档失败。")
		return false
	file.store_var(data)
	file.close()
	record("经营存档已保存。")
	return true

func load_campaign(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		record("没有 V0.17 经营存档。")
		return false
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version") != 17 or not data.get("cities") is Dictionary or not data["cities"].has(data.get("station_id", "")) or not data.get("nodes") is Dictionary or not data.get("edges") is Array or not data.get("bases") is Dictionary or not data.has("front_offset") or not data.has("rng_state"):
		record("存档不兼容或已损坏。")
		return false
	for key in SAVE_FIELDS:
		if not data.has(key):
			record("存档数据不完整。")
			return false
	for key in SAVE_FIELDS:
		set(key, data[key])
	guide = data.get("guide", {"hidden": true, "produced": last_tick.get("jobs", 0) > 0})
	stock_targets = data.get("stock_targets", {})
	stock_floors = data.get("stock_floors", {})
	if not unlocked_blueprints.has("rolling"):
		unlocked_blueprints.append("rolling")
	rail_cache.clear()
	rail_cache_context = ""
	projection_cache.clear()
	projection_clock = -1
	world.nodes = data["nodes"]
	world.edges = data["edges"]
	world.front_offset = int(data["front_offset"])
	world_stations = data["cities"]
	for city in world_stations.values():
		CityEconomy.sync_summary(city)
	rng.state = int(data["rng_state"])
	station = world_stations[data["station_id"]]
	outposts.clear()
	for id in data["bases"]:
		var base = Outpost.new(id)
		base.restore(data["bases"][id])
		outposts[id] = base
	phase = "station"
	remaining = 0
	distance = 0
	destination = {}
	travel_schedule.clear()
	fatal_position = null
	fatal_weather.clear()
	end_reason = ""
	log.clear()
	draft.clear()
	initial_draft = false
	generate_routes()
	record("已读取 V0.17 经营存档。")
	return true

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
	last_order = "经营完成" if success else "经营终止"
	record(reason)
