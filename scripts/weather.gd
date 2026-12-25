extends RefCounted
## Fictional regional weather cycle. Regional offsets and biases are fixed when
## a station is generated, so forecasts do not reroll after gathering.
const NAMES = ["平静", "降雨来临", "持续降雨", "骤冷预警", "冰潮降临", "持续冰封", "开始解冻", "恢复平静"]
const TEMPS = [8, 6, 3, -12, -55, -65, -25, 5]

static func at(region: Dictionary, tick: int) -> Dictionary:
	var index = posmod(tick + int(region.get("weather_offset", 0)), NAMES.size())
	return {"phase": index, "name": NAMES[index], "outside": TEMPS[index] + int(region.get("bias", 0)),
		"rain": index in [1, 2], "freeze": index in [3, 4, 5], "thaw": index in [6, 7]}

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
