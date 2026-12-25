extends RefCounted
## Weather-constrained, time-expanded railway navigation. All actions are
## recommendations: actual departure still validates the current one-leg forecast.
const Weather = preload("res://scripts/weather.gd")
const EngineCore = preload("res://scripts/perpetual_engine.gd")
const HORIZON = 28

static func schedule(from: Dictionary, target: Dictionary, base_ticks: int, mode: String, techs: Array, departure: int, offset: int, original_ticks: int = -1) -> Array:
	var ticks = EngineCore.duration(mode, base_ticks)
	var pos: Vector2 = from["pos"]
	var result = []
	for t in range(1, ticks + 1):
		var fraction = float(t) / ticks
		var bias = roundi(lerpf(float(from.get("bias", 0)), float(target.get("bias", 0)), fraction))
		var weather = Weather.at_position(pos.lerp(target["pos"], fraction), departure + t, bias, offset)
		var impact = {}
		var impact_pos = Vector2.ZERO
		if t == 1:
			var at_start = Weather.at(from, departure)
			if at_start["fatal"]:
				impact = at_start
				impact_pos = pos
		var samples = maxi(8, ceili(8.0 * maxi(base_ticks, original_ticks) / ticks))
		for sub in range(1, samples + 1):
			if not impact.is_empty():
				break
			var fraction_sample = (float(t - 1) + float(sub) / samples) / ticks
			var sample = pos.lerp(target["pos"], fraction_sample)
			var sample_bias = roundi(lerpf(float(from.get("bias", 0)), float(target.get("bias", 0)), fraction_sample))
			var sample_weather = Weather.at_position(sample, departure + t, sample_bias, offset)
			if sample_weather["fatal"]:
				impact = sample_weather
				impact_pos = sample
		result.append({"weather": weather, "cost": EngineCore.traction(mode, techs), "impact": impact, "impact_pos": impact_pos})
	return result

static func safe_leg(from: Dictionary, target: Dictionary, base_ticks: int, mode: String, departure: int, offset: int, original_ticks: int = -1) -> bool:
	# Fast early-exit safety sampling, identical to schedule() above.
	if Weather.at(from, departure)["fatal"]:
		return false
	var ticks = EngineCore.duration(mode, base_ticks)
	var samples = maxi(8, ceili(8.0 * maxi(base_ticks, original_ticks) / ticks))
	var pos: Vector2 = from["pos"]
	for t in range(1, ticks + 1):
		for sub in range(1, samples + 1):
			var f = (float(t - 1) + float(sub) / samples) / ticks
			var bias = roundi(lerpf(float(from.get("bias", 0)), float(target.get("bias", 0)), f))
			if Weather.at_position(pos.lerp(target["pos"], f), departure + t, bias, offset)["fatal"]:
				return false
	return true

static func search(game, target: String, horizon: int = HORIZON) -> Dictionary:
	var transit = game.remaining if game.phase == "travel" else 0
	var origin: String = game.destination["id"] if game.phase == "travel" else game.station["id"]
	var start = game.clock + transit
	var fallback = {"found": false, "eta": -1, "origin": origin, "target": target, "start_tick": start, "actions": [], "waits": 0, "route": -1}
	if game.phase == "ended" or not game.world_stations.has(target) or Weather.at(game.world_stations[origin], start)["fatal"]:
		return fallback
	var buckets = []
	for _i in range(horizon + 1):
		buckets.append([])
	var initial = origin + ":" + str(start)
	buckets[0].append(origin)
	var seen = {initial: true}
	var parents = {}
	for elapsed in range(horizon + 1):
		var now = start + elapsed
		for here in buckets[elapsed]:
			var key = here + ":" + str(now)
			if here == target:
				var actions = []
				var cursor = key
				while parents.has(cursor):
					var parent = parents[cursor]
					actions.push_front(parent["action"])
					cursor = parent["previous"]
				var waits = 0
				for action in actions:
					if action["kind"] == "wait":
						waits += 1
				var route = -1
				if game.phase == "station" and not actions.is_empty() and actions[0]["kind"] == "travel":
					for i in range(game.routes.size()):
						if game.routes[i]["station"]["id"] == actions[0]["to"]:
							route = i
							break
				return {"found": true, "eta": transit + elapsed, "origin": origin, "target": target, "start_tick": start, "actions": actions, "waits": waits, "route": route}
			var city = game.world_stations[here]
			for edge in game.world.adjacent(here):
				var next: String = edge["id"]
				var base_ticks = game.rail_base_ticks(here, next, now)
				if base_ticks <= 0:
					continue
				var duration = EngineCore.duration(game.engine_mode, base_ticks)
				var end = elapsed + duration
				var next_key = next + ":" + str(now + duration)
				if end > horizon or seen.has(next_key):
					continue
				if not safe_leg(city, game.world_stations[next], base_ticks, game.engine_mode, now, game.world.front_offset, int(edge["ticks"])):
					continue
				seen[next_key] = true
				buckets[end].append(next)
				parents[next_key] = {"previous": key, "action": {"kind": "travel", "from": here, "to": next, "departure": now, "arrival": now + duration}}
			if elapsed < horizon and not Weather.at(city, now + 1)["fatal"]:
				var next_key = here + ":" + str(now + 1)
				if not seen.has(next_key):
					seen[next_key] = true
					buckets[elapsed + 1].append(here)
					parents[next_key] = {"previous": key, "action": {"kind": "wait", "from": here, "to": here, "departure": now, "arrival": now + 1}}
	return fallback
