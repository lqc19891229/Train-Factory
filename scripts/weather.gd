extends RefCounted
## Local, moving ice-rain corridor. A frozen wake remains lethal until thaw.
const CALM = 0
const WARNING = 1
const ICE_RAIN = 2
const THAW = 3
const CYCLE = 36
const WARNING_TICKS = 5
const THAW_END = 9
const NAMES = ["平静期", "骤冷预警", "冰雨期", "解冻期"]

static func front_x(tick: int, offset: int = 0) -> float:
	return -2.1 + 0.36 * posmod(tick + offset, CYCLE)

static func center_y(tick: int, offset: int = 0) -> float:
	# A meandering corridor leaves escape routes on either side.
	var cycle_id = floori(float(tick + offset) / CYCLE)
	return 1.0 + 0.85 * sin(front_x(tick, offset) * 0.95 + offset * 1.1 + cycle_id * 1.7)

static func raining(pos: Vector2, tick: int, offset: int = 0) -> bool:
	var projected = pos.x + (pos.y - 1.0) * 0.35
	var front = front_x(tick, offset)
	return projected <= front and projected >= front - 1.05 and absf(pos.y - center_y(tick, offset)) <= 0.82

static func at_position(pos: Vector2, tick: int, bias: int = 0, offset: int = 0) -> Dictionary:
	var index = CALM
	var outside = 8
	var rain = raining(pos, tick, offset)
	var frozen_wake = false
	var eta = -1
	if rain:
		index = ICE_RAIN
		outside = -55
	else:
		for age in range(1, mini(tick, THAW_END) + 1):
			if raining(pos, tick - age, offset):
				if age <= 2:
					index = ICE_RAIN
					frozen_wake = true
					outside = -65
				else:
					index = THAW
					outside = -12 if age <= 5 else 3
				break
		if index != ICE_RAIN:
			for ahead in range(1, WARNING_TICKS + 1):
				if raining(pos, tick + ahead, offset):
					eta = ahead
					# Warning supersedes thaw for evacuation; the thaw flag below
					# preserves the existing ice-covered deposits until they thaw.
					index = WARNING
					outside = -5
					break
	var thaw = false
	if index != ICE_RAIN:
		for age in range(1, mini(tick, THAW_END) + 1):
			if raining(pos, tick - age, offset):
				thaw = age >= 3
				break
	var title = "冰雨期 · 冰封禁区" if frozen_wake else NAMES[index]
	return {"phase": index, "name": title, "outside": outside + bias, "rain": rain,
		"freeze": index == ICE_RAIN, "fatal": index == ICE_RAIN, "thaw": thaw, "eta": eta}

static func at(region: Dictionary, tick: int) -> Dictionary:
	return at_position(region.get("pos", Vector2.ZERO), tick, int(region.get("bias", 0)), int(region.get("front_offset", 0)))

static func gather_yield(weather: Dictionary) -> int:
	if weather["fatal"]:
		return 0
	return 2 if weather["thaw"] else 3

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
	var loss = maxf(0.07, 0.18 - 0.045 * layers) + float(icing) * 0.007
	return lerpf(temp, outside, loss)
