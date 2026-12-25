extends RefCounted
## Independent 8×4 underground room; implements the shared grid's layout interface.
const Cargo = preload("res://scripts/cargo.gd")
const Queue = preload("res://scripts/production_queue.gd")
const Data = preload("res://scripts/game_data.gd")
const SIZE = Vector2i(8, 4)
const BASE_POWER = 40
const WORKERS = 3
var city_id = ""
var specialization = "general"
var inventory: Dictionary = {}
var modules: Dictionary = {}
var next_uid = 1
var total_jobs = 0
var last_jobs = 0
var editable = false
var phase: String:
	get: return "station" if editable else "read_only"

func _init(id: String = ""):
	city_id = id
	for item in Data.ITEMS:
		inventory[item] = 0

func stock(id: String) -> int:
	return int(inventory.get(id, 0))

func cargo_capacity() -> int:
	return Cargo.BASE_CAPACITY

func cargo_used() -> int:
	return Cargo.used(inventory)

func cargo_free() -> int:
	return maxi(0, cargo_capacity() - cargo_used())

func recipe_energy(recipe: Dictionary, module_id: String, techs: Array) -> int:
	var energy = int(recipe["energy"])
	for tech in techs:
		if Data.TECHS[tech]["module"] == module_id:
			energy = maxi(1, energy - 1) if energy > 0 else 0
			break
	if specialization != "general" and energy > 1:
		for item in recipe["output"]:
			if Data.ITEMS[item].get("industry", "") == specialization:
				energy -= 1
				break
	return energy

func power_capacity() -> int:
	var cap = BASE_POWER
	for module in modules.values():
		if module["car_uid"] != -1 and module["id"] == "storage":
			cap += 20
	return cap

func car_index(uid: int) -> int:
	return 0 if uid == 1 else -1

func car_size(uid: int) -> Vector2i:
	return SIZE if uid == 1 else Vector2i.ZERO

func module_size(uid: int, rotated: bool) -> Vector2i:
	var dim: Vector2i = Data.MODULES[modules[uid]["id"]]["size"]
	return Vector2i(dim.y, dim.x) if rotated else dim

func modules_in_car(uid: int) -> Array:
	var result = []
	for module in modules.values():
		if module["car_uid"] == uid:
			result.append(module)
	result.sort_custom(func(a,b): return a["pos"].x < b["pos"].x if a["pos"].x != b["pos"].x else a["pos"].y < b["pos"].y)
	return result

func stored_modules() -> Array:
	return modules_in_car(-1)

func allocated() -> int:
	var amount = 0
	for module in modules_in_car(1):
		amount += int(module["workers"])
	return amount

func module_at(uid: int, cell: Vector2i) -> int:
	for module in modules_in_car(uid):
		if Rect2i(module["pos"], module_size(module["uid"], module["rotated"])).has_point(cell):
			return int(module["uid"])
	return -1

func can_place(uid: int, car_uid: int, pos: Vector2i, rotated: bool) -> bool:
	if not editable or car_uid != 1 or not modules.has(uid):
		return false
	var rect = Rect2i(pos, module_size(uid, rotated))
	if not Rect2i(Vector2i.ZERO, SIZE).encloses(rect):
		return false
	for module in modules_in_car(1):
		if module["uid"] != uid and rect.intersects(Rect2i(module["pos"], module_size(module["uid"], module["rotated"]))):
			return false
	return true

func place_module(uid: int, car_uid: int, pos: Vector2i) -> bool:
	if not modules.has(uid) or not can_place(uid, car_uid, pos, modules[uid]["rotated"]):
		return false
	var module = modules[uid]
	if module["car_uid"] == -1:
		module["workers"] = mini(int(Data.MODULES[module["id"]]["slots"]), mini(1, WORKERS - allocated()))
	module["car_uid"] = 1
	module["pos"] = pos
	return true

func can_rotate(uid: int) -> bool:
	if not editable or not modules.has(uid):
		return false
	var module = modules[uid]
	return module["car_uid"] == -1 or can_place(uid, 1, module["pos"], not module["rotated"])

func rotate_module(uid: int) -> bool:
	if not can_rotate(uid):
		return false
	modules[uid]["rotated"] = not modules[uid]["rotated"]
	return true

func uninstall_module(uid: int) -> bool:
	if not editable or not modules.has(uid) or modules[uid]["car_uid"] == -1:
		return false
	modules[uid]["car_uid"] = -1
	modules[uid]["workers"] = 0
	inventory["power"] = mini(stock("power"), power_capacity())
	return true

func add_module(id: String) -> int:
	var uid = next_uid
	next_uid += 1
	modules[uid] = {"id": id, "uid": uid, "car_uid": -1, "pos": Vector2i.ZERO, "rotated": false,
		"workers": 0, "recipe": 0, "material_mode": -1, "enabled": true, "last": "待安装"}
	return uid

func tick(techs: Array):
	last_jobs = 0
	var order = modules_in_car(1)
	var active_stages = Queue.stages(modules)
	# The same module recipes and alternatives as on the train, but no traction or heat cost underground.
	for role in ["generator", "production"]:
		for module in order:
			var spec = Data.MODULES[module["id"]]
			if spec["role"] != role:
				continue
			module["last"] = "待机 · 停用" if not module["enabled"] else "待机 · 缺工人"
			if not module["enabled"] or int(module["workers"]) <= 0:
				continue
			if not Queue.ready(module, active_stages):
				module["last"] = "上游工序尚未完成"
				continue
			var recipe = spec["recipes"][module["recipe"]]
			var plans = Data.material_plans(recipe)
			var energy = recipe_energy(recipe, module["id"], techs)
			var made = 0
			for _worker in range(Queue.limit(module, int(module["workers"]))):
				var chosen = -1
				for i in range(plans.size()):
					if module["material_mode"] >= 0 and i != module["material_mode"]:
						continue
					var fits = true
					for item in plans[i]["input"]:
						if stock(item) < int(plans[i]["input"][item]):
							fits = false
							break
					if fits:
						chosen = i
						break
				if chosen < 0:
					module["last"] = "缺少原料"
					break
				if stock("power") < energy or stock("power") - energy + int(recipe["output"].get("power", 0)) > power_capacity():
					module["last"] = "电力不足 / 电池已满"
					break
				if cargo_used() + Cargo.delta(plans[chosen]["input"], recipe["output"]) > cargo_capacity():
					module["last"] = "地下仓储已满 · 暂停生产"
					break
				inventory["power"] -= energy
				for item in plans[chosen]["input"]:
					inventory[item] -= int(plans[chosen]["input"][item])
				for item in recipe["output"]:
					inventory[item] += int(recipe["output"][item])
				made += 1
				if role == "production":
					total_jobs += 1
					last_jobs += 1
			if made > 0:
				module["last"] = "本回合执行 %d 次" % made
			if role == "production":
				Queue.consume(module, made)
				if module.get("queue_mode", false) and module.get("queue", []).is_empty():
					module["last"] = "计划完成 · 待机"

func snapshot() -> Dictionary:
	return {"city_id": city_id, "specialization": specialization, "inventory": inventory.duplicate(true), "modules": modules.duplicate(true),
		"next_uid": next_uid, "total_jobs": total_jobs, "last_jobs": last_jobs}

func restore(data: Dictionary):
	city_id = data["city_id"]
	specialization = data.get("specialization", "general")
	inventory = data["inventory"].duplicate(true)
	modules = data["modules"].duplicate(true)
	next_uid = int(data["next_uid"])
	total_jobs = int(data["total_jobs"])
	last_jobs = int(data["last_jobs"])
