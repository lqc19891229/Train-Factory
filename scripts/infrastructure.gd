extends RefCounted
## Public railway infrastructure, distinct from city economic development and
## the player's privately owned industrial facilities. All values are game units.
const Weather = preload("res://scripts/weather.gd")
const Data = preload("res://scripts/game_data.gd")
const CAPACITY = 60
const TIERS = {1: {"name": "基础铁路", "speed": 1.0, "damage": 28}, 2: {"name": "加固铁路", "speed": 1.25, "damage": 16}, 3: {"name": "高标准铁路", "speed": 1.5, "damage": 8}}
const WORKS = {
	"repair": {"name": "铁路维修", "needs": {"steel": 3, "repair": 1}, "turns": 2},
	"restore": {"name": "中断线路复修", "needs": {"steel": 8, "structure": 3, "repair": 2}, "turns": 4},
	"reinforce": {"name": "加固铁路", "needs": {"steel": 12, "structure": 5, "insulation": 4}, "turns": 6},
	"upgrade": {"name": "高标准铁路", "needs": {"steel": 20, "structure": 8, "board": 4}, "turns": 10},
	"maintenance": {"name": "车站维修站", "needs": {"steel": 6, "structure": 2, "repair": 2}, "turns": 4},
	"depot": {"name": "公共中转仓库", "needs": {"steel": 6, "structure": 4, "board": 1}, "turns": 5},
}

static func key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func edge_fatal(world, edge: Dictionary, tick: int) -> bool:
	var a: Vector2 = world.nodes[edge["a"]]["pos"]
	var b: Vector2 = world.nodes[edge["b"]]["pos"]
	for i in range(9):
		if Weather.at_position(a.lerp(b, float(i) / 8.0), tick, 0, world.front_offset)["fatal"]:
			return true
	return false

static func initialize(world, tick: int) -> Dictionary:
	# A connected spanning tree is protected from complete structural closure,
	# not weather. Even these edges can become very slow and lethal.
	var protected = {}
	var covered = {"start": true}
	var queue = ["start"]
	while not queue.is_empty():
		var here = queue.pop_front()
		for edge in world.adjacent(here):
			var next = edge["id"]
			if covered.has(next):
				continue
			covered[next] = true
			protected[key(here, next)] = true
			queue.append(next)
	var result = {}
	for edge in world.edges:
		var id = key(edge["a"], edge["b"])
		result[id] = {"a": edge["a"], "b": edge["b"], "ticks": edge["ticks"], "tier": 1,
			"condition": 100, "protected": protected.has(id), "ice_active": edge_fatal(world, edge, tick), "events": 0}
	return result

static func damage_step(track: Dictionary, world, tick: int) -> bool:
	var fatal = edge_fatal(world, track, tick)
	var changed = fatal and not bool(track["ice_active"])
	if changed:
		var minimum = 15 if track["protected"] else 0
		track["condition"] = maxi(minimum, int(track["condition"]) - int(TIERS[track["tier"]]["damage"]))
		track["events"] += 1
	track["ice_active"] = fatal
	return changed

static func ticks(track: Dictionary) -> int:
	if track.is_empty() or int(track["condition"]) <= 0:
		return 0
	var multiplier = 1.5 if int(track["condition"]) <= 30 else (1.25 if int(track["condition"]) <= 70 else 1.0)
	return maxi(1, ceili(float(track["ticks"]) * multiplier / float(TIERS[track["tier"]]["speed"])))

static func options(track: Dictionary) -> Array:
	if int(track["condition"]) == 0:
		return ["restore"]
	var result = []
	if int(track["condition"]) < 100:
		result.append("repair")
	if int(track["condition"]) >= 70:
		if int(track["tier"]) == 1:
			result.append("reinforce")
		elif int(track["tier"]) == 2:
			result.append("upgrade")
	return result

static func request_id(project: Dictionary, item: String) -> int:
	return -10000 - int(project["id"]) * 100 - Data.ITEMS.keys().find(item)

static func remaining(project: Dictionary, item: String) -> int:
	return maxi(0, int(project.get("needs", {}).get(item, 0)) - int(project.get("delivered", {}).get(item, 0)))

static func request(project: Dictionary, item: String) -> Dictionary:
	return {"id": request_id(project, item), "item": item, "qty": remaining(project, item), "pay": 0, "rep": 0, "kind": "infrastructure",
		"state": "accepted", "remaining": 1, "deadline": -1, "issued": 0, "development_project": true,
		"infrastructure_project": true, "project_id": project["id"], "project": WORKS[project["kind"]]["name"]}
