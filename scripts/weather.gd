extends RefCounted
## A moving rain front, with a frozen wake. All positions share one world clock.
const NAMES = ["平静", "降雨来临", "持续降雨", "骤冷预警", "冰潮降临", "持续冰封", "开始解冻", "恢复平静"]
const TEMPS = [8, 6, 3, -12, -55, -65, -25, 5]
const CYCLE = 26

static func front_x(tick: int, offset: int = 0) -> float:
	return -2.2 + 0.45 * posmod(tick + offset, CYCLE)

static func raining(pos: Vector2, tick: int, offset: int = 0) -> bool:
	var projected = pos.x + (pos.y - 1.0) * 0.5
	var front = front_x(tick, offset)
	return projected <= front and projected >= front - 1.3

static func at_position(pos: Vector2, tick: int, bias: int = 0, offset: int = 0) -> Dictionary:
	var index = 0
	if raining(pos, tick, offset):
		index = 2 if tick > 0 and raining(pos, tick - 1, offset) else 1
	else:
		for age in range(1, mini(tick, 6) + 1):
			if raining(pos, tick - age, offset):
				index = [0, 3, 4, 5, 5, 6, 7][age]
				break
	return {"phase": index, "name": NAMES[index], "outside": TEMPS[index] + bias,
		"rain": index in [1, 2], "freeze": index in [3, 4, 5], "thaw": index in [6, 7]}

static func at(region: Dictionary, tick: int) -> Dictionary:
	return at_position(region.get("pos", Vector2.ZERO), tick, int(region.get("bias", 0)), int(region.get("front_offset", 0)))

static func gather_yield(weather: Dictionary) -> int:
	var phase = int(weather["phase"])
	if phase in [4, 5]:
		return 1
	if phase in [1, 2, 3, 6]:
		return 2
	return 3

static func exposure(weather: Dictionary, wet: int, ice: int) -> Dictionary:
	if weather["rain"]:
		wet = mini(4, wet + 2)
	elif weather["freeze"]:
		ice = mini(6, ice + wet + 1)
		wet = 0
	elif weather["thaw"]:
		ice = maxi(0, ice - 2)
		wet = maxi(0, wet - 1)
	else:
		wet = maxi(0, wet - 1)
		ice = maxi(0, ice - 1)
	return {"wet": wet, "ice": ice}

static func lose_heat(temp: float, outside: float, layers: int, icing: int) -> float:
	# Game coefficient, not a physical heat-transfer simulation.
	var loss = maxf(0.07, 0.18 - 0.045 * layers) + float(icing) * 0.007
	return lerpf(temp, outside, loss)
