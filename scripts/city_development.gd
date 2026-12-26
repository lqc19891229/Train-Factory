extends RefCounted
## Independent underground cities have a fixed, local three-stage development path.
## Pledged building goods are sunk into infrastructure, not resold in the market.
const Data = preload("res://scripts/game_data.gd")
const CAPITAL = "3B"
const MAX_LEVEL = 4
const ROUTES = {
	"矿业站": [
		{"name":"矿井复通", "needs":{"structure":3,"repair":2,"insulation":1}, "unlock":["repair"], "desc":"恢复矿井空调及维修系统，开设维修工坊。"},
		{"name":"深层冶金基地", "needs":{"structure":5,"board":2,"fuel_pack":2}, "unlock":["structure"], "desc":"矿产吞吐量提升，增设结构件制造能力。"},
		{"name":"重工业矿区", "needs":{"structure":7,"battery":2,"repair":4}, "unlock":["conductor"], "desc":"大型矿井及金属回收车间全面投产。"}],
	"农业站": [
		{"name":"温室复苏", "needs":{"structure":2,"glass":3,"insulation":2}, "unlock":[], "desc":"恢复温室保温与供水，提高食品供应。"},
		{"name":"地下农业园", "needs":{"structure":4,"polymer":4,"board":2}, "unlock":["medkit"], "desc":"增设药品加工，发展生物工业。"},
		{"name":"封闭生态农业城", "needs":{"glass":5,"battery":2,"medkit":3}, "unlock":["polymer"], "desc":"建立大型生存资源基地及材料循环。"}],
	"科研遗址": [
		{"name":"遗址实验室", "needs":{"repair":3,"glass":2,"power":5}, "unlock":["battery"], "desc":"修复电子设备，开设电池模块工坊。"},
		{"name":"精密工业中心", "needs":{"board":4,"structure":3,"insulation":2}, "unlock":["repair"], "desc":"发展精密维修与高端电子供应。"},
		{"name":"高技术城", "needs":{"battery":3,"board":6,"medkit":2}, "unlock":["medkit"], "desc":"电子产业与医疗技术协同发展。"}],
	"能源站": [
		{"name":"精炼设施修复", "needs":{"repair":3,"steel":4,"insulation":2}, "unlock":[], "desc":"提升炼油及当地供电能力。"},
		{"name":"储能工业园", "needs":{"structure":4,"conductor":3,"board":2}, "unlock":["battery"], "desc":"新增电池模块产业。"},
		{"name":"区域能源枢纽", "needs":{"battery":4,"structure":6,"fuel_pack":3}, "unlock":["repair"], "desc":"建成区域储能与设备维护基地。"}],
	"回收站": [
		{"name":"废件分选中心", "needs":{"repair":2,"structure":3,"conductor":2}, "unlock":["polymer"], "desc":"塑料回收与金属回收联合生产。"},
		{"name":"循环材料工厂", "needs":{"structure":4,"board":3,"polymer":4}, "unlock":["board"], "desc":"建立回收电子元件制造线。"},
		{"name":"资源再生枢纽", "needs":{"structure":6,"battery":2,"repair":4}, "unlock":["repair"], "desc":"成为区域废件修复供应中心。"}],
	"废墟站": [
		{"name":"遗迹清理", "needs":{"repair":3,"insulation":2,"steel":3}, "unlock":["glass"], "desc":"重建遗址材料加工设施。"},
		{"name":"地下重建工场", "needs":{"structure":4,"glass":3,"board":2}, "unlock":["repair"], "desc":"建立稳定的维修产业。"},
		{"name":"废墟再生城", "needs":{"structure":6,"battery":2,"medkit":2}, "unlock":["structure"], "desc":"进入大规模重建时代。"}],
	"贸易站": [
		{"name":"地下集散市场", "needs":{"structure":2,"repair":2,"ration":3}, "unlock":["ration"], "desc":"改善聚落补给与物资集散。"},
		{"name":"区域物资中心", "needs":{"structure":4,"insulation":3,"board":2}, "unlock":["insulation"], "desc":"新增保温材料供应。"},
		{"name":"大型商贸枢纽", "needs":{"structure":6,"fuel_pack":3,"battery":2}, "unlock":["repair"], "desc":"扩大区域物资与维修服务。"}],
	"工业城市": [
		{"name":"工业园复工", "needs":{"repair":3,"steel":4,"insulation":2}, "unlock":["repair"], "desc":"恢复装配及维修设备。"},
		{"name":"重建产品基地", "needs":{"structure":4,"board":3,"fuel_pack":2}, "unlock":["structure"], "desc":"扩建结构件生产线。"},
		{"name":"综合工业城", "needs":{"structure":7,"battery":3,"insulation":4}, "unlock":["insulation"], "desc":"形成多品类工业产品供应。"}],
	"起点": [
		{"name":"铁路港复修", "needs":{"structure":3,"repair":2,"insulation":1}, "unlock":["repair"], "desc":"恢复铁路维修服务。"},
		{"name":"货运工业港", "needs":{"structure":5,"board":2,"fuel_pack":2}, "unlock":["structure"], "desc":"扩建铁路工业产能。"},
		{"name":"区域铁路物流港", "needs":{"structure":7,"battery":3,"fuel_pack":3}, "unlock":["fuel_pack"], "desc":"增加区域运输装备供应。"}],
	"区域终点": [
		{"name":"枢纽车站修复", "needs":{"structure":3,"repair":2,"insulation":2}, "unlock":["repair"], "desc":"恢复地下铁路设备维修。"},
		{"name":"铁路重建中心", "needs":{"structure":5,"board":3,"glass":3}, "unlock":["insulation"], "desc":"提供防寒铁路材料。"},
		{"name":"新生铁路都市", "needs":{"structure":8,"battery":3,"fuel_pack":3}, "unlock":["structure"], "desc":"形成区域大型铁路工业都市。"}],
	"首府": [
		{"name":"联邦科研站修复", "needs":{"structure":3,"repair":2,"board":2}, "unlock":["board"], "desc":"解锁节能工艺研发。"},
		{"name":"联邦科学院", "needs":{"structure":5,"battery":2,"board":4}, "unlock":["battery"], "desc":"科研耗时减少1回合。"},
		{"name":"先进技术中心", "needs":{"structure":7,"medkit":3,"battery":4}, "unlock":["medkit"], "desc":"科研耗时再减少1回合。"}],
}

static func initialize(city: Dictionary):
	city["development_progress"] = {}
	city["development_completed"] = []

static func route(city: Dictionary) -> Array:
	return ROUTES.get(city.get("kind", ""), ROUTES["贸易站"])

static func current(city: Dictionary) -> Dictionary:
	if city.is_empty():
		return {}
	var level = int(city.get("development", 1))
	if level >= MAX_LEVEL:
		return {}
	return route(city)[level - 1]

static func remaining(city: Dictionary, item: String) -> int:
	var stage = current(city)
	if stage.is_empty():
		return 0
	return maxi(0, int(stage["needs"].get(item, 0)) - int(city["development_progress"].get(item, 0)))

static func request_id(city: Dictionary, item: String) -> int:
	return -100 - int(city["development"]) * 100 - Data.ITEMS.keys().find(item)

static func request(city: Dictionary, id: int) -> Dictionary:
	if id > -100:
		return {}
	var stage = current(city)
	if stage.is_empty():
		return {}
	for item in stage["needs"]:
		if request_id(city, item) == id and remaining(city, item) > 0:
			return {"id": id, "item": item, "qty": remaining(city, item), "pay": 0, "rep": 0,
				"kind":"development", "state":"accepted", "remaining": int(city["development"]), "deadline":-1,
				"issued":0, "development_project":true, "project":stage["name"]}
	return {}

static func contribute(city: Dictionary, item: String, qty: int) -> bool:
	var stage = current(city)
	if stage.is_empty() or qty <= 0 or qty > remaining(city, item):
		return false
	city["development_progress"][item] = int(city["development_progress"].get(item, 0)) + qty
	for needed in stage["needs"]:
		if remaining(city, needed) > 0:
			return false
	city["development_completed"].append(stage["name"])
	city["development"] += 1
	# Housing capacity grows with development; population follows sustained public services.
	for product in stage["unlock"]:
		if not city["products"].has(product):
			city["products"].append(product)
	city["development_progress"] = {}
	return true

# Derive the scene from persisted simulation data, never from animation time.
static func district(city: Dictionary) -> Dictionary:
	var stage = current(city)
	var required = 0
	var delivered = 0
	for item in stage.get("needs", {}):
		required += stage.needs[item]
		delivered += stage.needs[item] - remaining(city, item)
	var active = 0
	var output = {}
	for product in city.last_industry:
		var amount = int(city.last_industry[product].output)
		if amount > 0:
			active += 1
			output[product] = amount
	var extracted = 0
	for amount in city.get("last_extraction", {}).values():
		extracted += amount
	var health = city.survival.health
	var stability = city.survival.stability
	var recovery = "危机" if mini(health, stability) < 40 else ("繁荣" if city.development >= 3 and mini(health, stability) >= 85 and active > 0 else ("复苏" if city.development >= 2 else "起步"))
	return {"level": city.development, "population": city.population, "kind": city.kind,
		"delivered": delivered, "required": required, "active": active, "output": output,
		"extracted": extracted, "orders": city.contracts.size(), "recovery": recovery}
