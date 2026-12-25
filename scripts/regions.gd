extends RefCounted
## Seeded terrain variation inside a deliberately legible industrial geography.
const NAMES = ["西部矿冶带", "地热与温室带", "联邦枢纽带", "东部再生电子带", "新生工业带"]
# Template indexes correspond to Data.STATIONS. Every campaign has all industry types.
const TEMPLATE_FAMILIES = [
	[[0], [1], [5, 7]],
	[[4], [2], [4, 2]],
	[[8], [6], [6, 8]],
	[[3], [5], [7]],
	[[8], [2], [3, 6]],
]
const SPECIALTY = {
	"矿业站": "metal", "农业站": "survival", "科研遗址": "electronics",
	"能源站": "energy", "回收站": "electronics", "废墟站": "chemical",
	"工业城市": "chemical", "贸易站": "general", "起点": "general",
	"区域终点": "metal", "首府": "general",
}
const NAMES_BY_INDUSTRY = {"metal":"矿冶", "survival":"生存物资", "electronics":"电子回收", "energy":"燃料能源", "chemical":"化工材料", "general":"综合枢纽"}

static func template(x: int, y: int, roll: int) -> int:
	var family = TEMPLATE_FAMILIES[x - 1][y]
	return int(family[posmod(roll, family.size())])

static func assign(city: Dictionary):
	var x = clampi(roundi(city["pos"].x), 1, 5)
	city["region"] = x - 1
	city["region_name"] = NAMES[x - 1]
	city["specialty"] = SPECIALTY.get(city["kind"], "general")

static func matches(city: Dictionary, item: String, catalog: Dictionary) -> bool:
	var specialty = city.get("specialty", "general")
	return specialty != "general" and catalog[item].get("industry", "") == specialty
