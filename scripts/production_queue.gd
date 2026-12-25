extends RefCounted
## Mutates only actual production state; previews merely call limit().
static func enqueue(module: Dictionary, recipe: int, mode: int, jobs: int, key: String, stage: int = 0):
	if jobs <= 0:
		return
	if not module.has("queue"):
		module["queue"] = []
	module["queue_mode"] = true
	module["queue"].append({"recipe": recipe, "mode": mode, "remaining": jobs, "key": key, "stage": stage})
	if module["queue"].size() == 1:
		activate(module)

static func activate(module: Dictionary):
	if not module["queue"].is_empty():
		module["recipe"] = module["queue"][0]["recipe"]
		module["material_mode"] = module["queue"][0]["mode"]

static func limit(module: Dictionary, workers: int) -> int:
	if not module.get("queue_mode", false):
		return workers
	if module.get("queue", []).is_empty():
		return 0
	return mini(workers, int(module["queue"][0]["remaining"]))

static func consume(module: Dictionary, count: int):
	if count <= 0 or not module.get("queue_mode", false) or module.get("queue", []).is_empty():
		return
	module["queue"][0]["remaining"] -= count
	if int(module["queue"][0]["remaining"]) <= 0:
		module["queue"].pop_front()
		activate(module)

static func clear(module: Dictionary):
	module["queue"] = []
	module["queue_mode"] = false

## Snapshot earliest remaining stage per chain. It does not change during one
## production tick, so preview and actual executions use identical dependencies.
static func stages(modules: Dictionary) -> Dictionary:
	var result = {}
	for module in modules.values():
		for task in module.get("queue", []):
			var stage = int(task.get("stage", 0))
			result[task["key"]] = mini(int(result.get(task["key"], stage)), stage)
	return result

static func ready(module: Dictionary, active: Dictionary) -> bool:
	if module.get("queue", []).is_empty():
		return true
	var task = module["queue"][0]
	return int(task.get("stage", 0)) <= int(active.get(task["key"], 0))

## Editing one member cancels its entire chain locally, not just a dependency.
static func clear_chains(modules: Dictionary, uid: int):
	var keys = []
	for task in modules[uid].get("queue", []):
		if not keys.has(task["key"]):
			keys.append(task["key"])
	for module in modules.values():
		var retained = []
		for task in module.get("queue", []):
			if not keys.has(task["key"]):
				retained.append(task)
		if retained.size() != module.get("queue", []).size():
			module["queue"] = retained
			activate(module)
	clear(modules[uid])

## Cancel one contract/work order without affecting unrelated queued work.
static func remove_key(modules: Dictionary, key: String):
	for module in modules.values():
		var retained = []
		for task in module.get("queue", []):
			if task["key"] != key:
				retained.append(task)
		if retained.size() != module.get("queue", []).size():
			module["queue"] = retained
			activate(module)
