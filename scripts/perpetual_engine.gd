extends RefCounted
## Fictional core: infinite operating life, finite electrical throughput per turn.
const BASE_OUTPUT = 12
const MODES = {
	"eco": {"name": "经济", "draw": 2, "speed": 0.67},
	"normal": {"name": "巡航", "draw": 3, "speed": 1.0},
	"express": {"name": "疾行", "draw": 6, "speed": 1.5},
}

static func output(techs: Array) -> int:
	return BASE_OUTPUT + (4 if techs.has("tech_engine_distribution") else 0)

static func duration(mode: String, base_ticks: int) -> int:
	return maxi(1, ceili(float(base_ticks) / float(MODES[mode]["speed"])))

static func traction(mode: String, techs: Array) -> int:
	return maxi(1, int(MODES[mode]["draw"]) - (1 if techs.has("tech_engine_traction") else 0))
