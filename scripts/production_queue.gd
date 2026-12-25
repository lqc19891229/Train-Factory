extends RefCounted
## Mutates only actual production state; previews merely call limit().
static func enqueue(module: Dictionary, recipe: int, mode: int, jobs: int, key: String):
	if jobs <= 0:
		return
	if not module.has("queue"):
		module["queue"] = []
	module["queue_mode"] = true
	module["queue"].append({"recipe": recipe, "mode": mode, "remaining": jobs, "key": key})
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
