extends RefCounted
## Original game-unit recipes; not real manufacturing procedures.
const ITEMS = {
	"iron_ore": {"name": "铁矿石", "price": 4, "kind": "raw", "industry": "metal"},
	"scrap": {"name": "废钢", "price": 5, "kind": "raw", "industry": "metal"},
	"steel": {"name": "钢材", "price": 9, "kind": "material", "industry": "metal"},
	"structure": {"name": "结构组件", "price": 29, "kind": "goods", "industry": "metal"},
	"repair": {"name": "维修组件", "price": 23, "kind": "goods", "industry": "metal"},
	"ewaste": {"name": "电子废品", "price": 6, "kind": "raw", "industry": "electronics"},
	"cell": {"name": "废旧电池", "price": 7, "kind": "raw", "industry": "electronics"},
	"conductor": {"name": "铜线", "price": 8, "kind": "material", "industry": "electronics"},
	"board": {"name": "电路板", "price": 12, "kind": "material", "industry": "electronics"},
	"battery": {"name": "电池模块", "price": 32, "kind": "goods", "industry": "electronics"},
	"coal": {"name": "煤炭", "price": 3, "kind": "raw", "industry": "energy"},
	"wood": {"name": "木材", "price": 3, "kind": "raw", "industry": "energy"},
	"crude": {"name": "原油", "price": 5, "kind": "raw", "industry": "energy"},
	"refined_fuel": {"name": "精炼燃油", "price": 8, "kind": "material", "industry": "energy"},
	"fuel_pack": {"name": "燃料组件", "price": 27, "kind": "goods", "industry": "energy"},
	"quartz": {"name": "石英矿", "price": 4, "kind": "raw", "industry": "chemical"},
	"plastic_scrap": {"name": "塑料废料", "price": 3, "kind": "raw", "industry": "chemical"},
	"polymer": {"name": "聚合物", "price": 7, "kind": "material", "industry": "chemical"},
	"glass": {"name": "玻璃", "price": 8, "kind": "material", "industry": "chemical"},
	"insulation": {"name": "保温材料", "price": 22, "kind": "goods", "industry": "chemical"},
	"ice": {"name": "水冰", "price": 2, "kind": "raw", "industry": "survival"},
	"biomass": {"name": "生物质", "price": 4, "kind": "raw", "industry": "survival"},
	"water": {"name": "净水", "price": 4, "kind": "material", "industry": "survival"},
	"ration": {"name": "食品", "price": 18, "kind": "goods", "industry": "survival"},
	"medkit": {"name": "药品", "price": 24, "kind": "goods", "industry": "survival"},
	"power": {"name": "电力", "price": 2, "kind": "power"},
}
const RAW = ["iron_ore", "scrap", "ewaste", "cell", "coal", "wood", "crude", "quartz", "plastic_scrap", "ice", "biomass"]
const MATERIALS = ["steel", "conductor", "board", "refined_fuel", "polymer", "glass", "water"]
const GOODS = ["structure", "repair", "battery", "fuel_pack", "insulation", "ration", "medkit"]
const BASIC_GOODS = ["structure", "repair", "insulation", "ration"]
const ADVANCED_GOODS = ["battery", "fuel_pack", "medkit"]
const STARTERS = ["rolling", "material", "chemical", "assembly", "generator", "heater", "icebreaker"]
const INDUSTRIES = {
	"metal": ["iron_ore", "scrap", "steel", "structure", "repair"],
	"electronics": ["ewaste", "cell", "conductor", "board", "battery"],
	"energy": ["coal", "wood", "crude", "refined_fuel", "fuel_pack"],
	"chemical": ["quartz", "plastic_scrap", "polymer", "glass", "insulation"],
	"survival": ["ice", "biomass", "water", "ration", "medkit"],
}
const MODULES = {
	"rolling": {
		"name": "重型轧钢机", "tag": "轧钢", "size": Vector2i(4, 2),
		"color": Color("#edb759"), "slots": 2, "role": "production",
		"desc": "批量轧制全钢结构件，无需聚合物。占地较大。",
		"recipes": [{"name": "全钢结构轧制", "grade": 3, "input": {"steel": 5}, "output": {"structure": 2}, "energy": 3, "alternatives": []}],
	},
	"material": {
		"name": "材料加工机",
		"size": Vector2i(2, 2),
		"tag": "冶金",
		"color": Color("#df9858"),
		"slots": 2,
		"role": "production",
		"desc": "将原矿或废钢加工成钢材；可替代原料。",
		"recipes": [
			{"name": "钢材冶炼", "grade": 2, "input": {"iron_ore": 2, "coal": 1}, "output": {"steel": 2}, "energy": 2, "alternatives": [{"name": "废钢翻炼", "input": {"scrap": 2}}, {"name": "混合炉料", "input": {"iron_ore": 1, "scrap": 1, "coal": 1}}]},
		],
	},
	"chemical": {
		"name": "化学加工机",
		"size": Vector2i(2, 2),
		"tag": "化工",
		"color": Color("#a68be4"),
		"slots": 2,
		"role": "production",
		"desc": "处理化工材料、玻璃与净水。",
		"recipes": [
			{"name": "聚合物加工", "grade": 2, "input": {"crude": 2}, "output": {"polymer": 1}, "energy": 1, "alternatives": [{"name": "塑料回收", "input": {"plastic_scrap": 2}}]},
			{"name": "玻璃加工", "grade": 2, "input": {"quartz": 2}, "output": {"glass": 1}, "energy": 1, "alternatives": []},
			{"name": "融冰净水", "grade": 2, "input": {"ice": 1}, "output": {"water": 2}, "energy": 1, "alternatives": []},
		],
	},
	"assembly": {
		"name": "工业装配机",
		"size": Vector2i(3, 2),
		"tag": "装配",
		"color": Color("#78b9bd"),
		"slots": 2,
		"role": "production",
		"desc": "制造铁路重建、保温与维修所需工业品。",
		"recipes": [
			{"name": "结构组件装配", "grade": 3, "input": {"steel": 2, "polymer": 1}, "output": {"structure": 1}, "energy": 2, "alternatives": []},
			{"name": "维修组件装配", "grade": 3, "input": {"steel": 1, "conductor": 1}, "output": {"repair": 1}, "energy": 2, "alternatives": [{"name": "废钢翻修", "input": {"scrap": 3}}]},
			{"name": "保温材料加工", "grade": 3, "input": {"polymer": 2, "glass": 1}, "output": {"insulation": 1}, "energy": 2, "alternatives": [{"name": "木材保温板", "input": {"wood": 3, "polymer": 1}}]},
		],
	},
	"precision": {
		"name": "电子加工机",
		"size": Vector2i(2, 2),
		"tag": "电子",
		"color": Color("#58bdb9"),
		"slots": 2,
		"role": "production",
		"desc": "从废弃电子产品中回收导体并制造控制电路。",
		"recipes": [
			{"name": "铜线回收", "grade": 2, "input": {"ewaste": 1}, "output": {"conductor": 1}, "energy": 1, "alternatives": [{"name": "废电池回收", "input": {"cell": 2}}]},
			{"name": "电路板制造", "grade": 2, "input": {"conductor": 1, "polymer": 1}, "output": {"board": 1}, "energy": 1, "alternatives": [{"name": "废板翻修", "input": {"ewaste": 2}}]},
		],
	},
	"bio": {
		"name": "生物工坊",
		"size": Vector2i(2, 3),
		"tag": "生存",
		"color": Color("#83bc7e"),
		"slots": 2,
		"role": "production",
		"desc": "以可食生物质及净水制造生活物资。",
		"recipes": [
			{"name": "食品加工", "grade": 3, "input": {"biomass": 2, "water": 1}, "output": {"ration": 1}, "energy": 1, "alternatives": [{"name": "浓缩生物质", "input": {"biomass": 4}}]},
			{"name": "药品加工", "grade": 3, "input": {"biomass": 2, "water": 1, "polymer": 1}, "output": {"medkit": 1}, "energy": 2, "alternatives": []},
		],
	},
	"energy": {
		"name": "能源工坊",
		"size": Vector2i(2, 2),
		"tag": "燃料",
		"color": Color("#e3c76e"),
		"slots": 2,
		"role": "production",
		"desc": "精炼原油、封装燃料、回收电池。电池商品不是凭空生成电力的燃料。",
		"recipes": [
			{"name": "燃油精炼", "grade": 2, "input": {"crude": 1}, "output": {"refined_fuel": 2}, "energy": 1, "alternatives": []},
			{"name": "燃料组件装配", "grade": 3, "input": {"refined_fuel": 2, "steel": 1}, "output": {"fuel_pack": 1}, "energy": 1, "alternatives": []},
			{"name": "电池模块翻新", "grade": 3, "input": {"cell": 1, "conductor": 1, "polymer": 1}, "output": {"battery": 1}, "energy": 2, "alternatives": []},
		],
	},
	"recovery": {
		"name": "回收拆解机",
		"size": Vector2i(2, 2),
		"tag": "回收",
		"color": Color("#e07991"),
		"slots": 2,
		"role": "production",
		"desc": "拆卸耐用品以回收少量原料，存在损耗。",
		"recipes": [
			{"name": "结构件拆解", "grade": 2, "input": {"structure": 1}, "output": {"scrap": 1}, "energy": 1, "alternatives": []},
			{"name": "维修件拆解", "grade": 2, "input": {"repair": 1}, "output": {"scrap": 1}, "energy": 1, "alternatives": []},
			{"name": "电池拆解", "grade": 2, "input": {"battery": 1}, "output": {"cell": 1}, "energy": 1, "alternatives": []},
			{"name": "燃料组件拆包", "grade": 2, "input": {"fuel_pack": 1}, "output": {"refined_fuel": 1}, "energy": 1, "alternatives": []},
			{"name": "保温板回收", "grade": 2, "input": {"insulation": 1}, "output": {"plastic_scrap": 1}, "energy": 1, "alternatives": []},
		],
	},
	"generator": {
		"name": "燃料发电机",
		"size": Vector2i(2, 2),
		"tag": "发电",
		"color": Color("#e0aa57"),
		"slots": 1,
		"role": "generator",
		"desc": "仅限地下据点；先于加工执行，消耗真实库存燃料产生电力，容量不足时停止。",
		"recipes": [
			{"name": "煤炭发电", "grade": 1, "input": {"coal": 1}, "output": {"power": 5}, "energy": 0, "alternatives": [{"name": "木材发电", "input": {"wood": 2}}], "heat": 6},
			{"name": "燃油发电", "grade": 2, "input": {"refined_fuel": 1}, "output": {"power": 7}, "energy": 0, "alternatives": [], "heat": 5},
			{"name": "组件发电", "grade": 3, "input": {"fuel_pack": 1}, "output": {"power": 12}, "energy": 0, "alternatives": [], "heat": 9},
		],
	},
	"heater": {
		"name": "车厢供热器",
		"size": Vector2i(2, 1),
		"tag": "供暖",
		"color": Color("#e47d4a"),
		"slots": 0,
		"role": "heater",
		"desc": "自动供暖，不占工位；本车降到目标温度以下时按需用电。可手动关闭。",
		"recipes": [
		],
	},
	"insulator": {
		"name": "保温隔层",
		"size": Vector2i(1, 2),
		"tag": "保温",
		"color": Color("#a5c5cf"),
		"slots": 0,
		"role": "insulation",
		"desc": "减少本车每回合散热；不消耗电力。可叠加，存在最低散热率。",
		"recipes": [
		],
	},
	"icebreaker": {
		"name": "破冰采掘机",
		"size": Vector2i(2, 2),
		"tag": "破冰",
		"color": Color("#67c7db"),
		"slots": 0,
		"role": "icebreaker",
		"desc": "基础蓝图保证解锁。安装后可在解冻期采集被冻结的矿藏、废料等；每次耗电2，最多获得2件。不保护列车免受冰雨。",
		"recipes": [],
	},
	"storage": {
		"name": "储电架",
		"size": Vector2i(2, 1),
		"tag": "储电",
		"color": Color("#6b96e9"),
		"slots": 0,
		"role": "storage",
		"desc": "每台提升20单位电力储存上限。若拆除，将超过新容量的电力舍弃。",
		"recipes": [
		],
	},
}
const MODULE_COSTS = {
	"rolling": {"credits": 28, "materials": {"steel": 4, "polymer": 1}},
	"material": {"credits": 14, "materials": {"steel": 2}},
	"chemical": {"credits": 14, "materials": {"steel": 2, "polymer": 1}},
	"assembly": {"credits": 18, "materials": {"steel": 3, "polymer": 1}},
	"precision": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"bio": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"energy": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"recovery": {"credits": 14, "materials": {"steel": 2, "polymer": 1}},
	"generator": {"credits": 20, "materials": {"steel": 2, "conductor": 1}},
	"heater": {"credits": 8, "materials": {"steel": 1, "conductor": 1}},
	"insulator": {"credits": 8, "materials": {"insulation": 1}},
	"icebreaker": {"credits": 12, "materials": {"steel": 2, "conductor": 1}},
	"storage": {"credits": 14, "materials": {"battery": 1, "steel": 1}},
}
const EXTENSIONS = {
	"length": {"credits": 16, "materials": {"steel": 2}},
	"width": {"credits": 20, "materials": {"steel": 2, "polymer": 1}},
}
const UPGRADES = {
	1: {"credits": 18, "materials": {"steel": 2}},
	2: {"credits": 38, "materials": {"structure": 2, "polymer": 1}},
}
const CARRIAGES = {
	"smelter": {"cargo": 55, "name": "冶炼车厢", "size": Vector2i(8, 4), "color": Color("#d98149"), "credits": 34, "materials": {"steel": 4, "structure": 1}},
	"chemistry": {"cargo": 50, "name": "化工车厢", "size": Vector2i(7, 4), "color": Color("#ad88d8"), "credits": 32, "materials": {"steel": 3, "polymer": 2}},
	"electronics": {"cargo": 40, "name": "电子制造车厢", "size": Vector2i(6, 4), "color": Color("#51bfb9"), "credits": 36, "materials": {"steel": 3, "conductor": 2}},
	"food": {"cargo": 60, "name": "食品加工车厢", "size": Vector2i(7, 3), "color": Color("#8fb86f"), "credits": 30, "materials": {"steel": 3, "glass": 2}},
	"workshop": {"cargo": 65, "name": "宽体工业车厢", "size": Vector2i(10, 5), "color": Color("#be8750"), "credits": 42, "materials": {"structure": 2, "steel": 3}},
	"light": {"cargo": 45, "name": "轻型车厢", "size": Vector2i(6, 3), "color": Color("#9aaeb2"), "credits": 16, "materials": {"steel": 2}},
	"standard": {"cargo": 70, "name": "标准车厢", "size": Vector2i(8, 4), "color": Color("#75a7ad"), "credits": 22, "materials": {"steel": 3, "polymer": 1}},
	"heavy": {"cargo": 100, "name": "重型车厢", "size": Vector2i(10, 4), "color": Color("#c69a66"), "credits": 32, "materials": {"structure": 2, "steel": 2}},
	"freight": {"cargo": 180, "name": "专用货运车厢", "size": Vector2i(4, 3), "color": Color("#c7a65d"), "credits": 30, "materials": {"steel": 4, "polymer": 2}},
}
# Stages follow the original extension flags so existing purchases remain valid.
const CAR_PATHS = {
	"smelter": {"steps": ["length", "width", "final"], "cargo": [0, 10, 25, 45],
		"machines": ["material", "rolling"], "stages": ["连铸工段", "轧制工段"], "name": "联合冶金车", "extra": Vector2i.ZERO,
		"cost": {"credits": 72, "materials": {"structure": 4, "repair": 3}}},
	"chemistry": {"steps": ["width", "length", "final"], "cargo": [0, 10, 20, 40],
		"machines": ["chemical"], "stages": ["分离工段", "合成工段"], "name": "精细化工车", "extra": Vector2i.ZERO,
		"cost": {"credits": 65, "materials": {"polymer": 5, "glass": 3, "board": 1}}},
	"electronics": {"steps": ["length", "width", "final"], "cargo": [0, 5, 15, 30],
		"machines": ["precision"], "stages": ["布线工段", "贴装工段"], "name": "精密电子车", "extra": Vector2i.ZERO,
		"cost": {"credits": 75, "materials": {"board": 3, "conductor": 4}}},
	"food": {"steps": ["width", "length", "final"], "cargo": [0, 15, 30, 50],
		"machines": ["bio"], "stages": ["净化工段", "封装工段"], "name": "生物制品车", "extra": Vector2i.ZERO,
		"cost": {"credits": 60, "materials": {"glass": 3, "structure": 2, "polymer": 3}}},
	"light": {"steps": ["length", "width", "final"], "cargo": [0, 5, 10, 20],
		"name": "轻型多用途车", "extra": Vector2i(2, 0), "effect": "额外加长 2 列",
		"cost": {"credits": 24, "materials": {"steel": 3, "polymer": 2}}},
	"standard": {"steps": ["length", "width", "final"], "cargo": [0, 10, 25, 50],
		"name": "综合作业车", "extra": Vector2i(0, 1), "effect": "额外加宽 1 行",
		"cost": {"credits": 40, "materials": {"structure": 2, "polymer": 2}}},
	"heavy": {"steps": ["width", "length", "final"], "cargo": [0, 20, 50, 100],
		"name": "重工制造车", "extra": Vector2i.ZERO, "effect": "已配员的材料加工机、轧钢机、工业装配机各 +1 批/回合",
		"cost": {"credits": 64, "materials": {"structure": 4, "repair": 2}}},
	"freight": {"steps": ["length", "width", "final"], "cargo": [0, 50, 110, 220],
		"name": "大宗物流车", "extra": Vector2i.ZERO, "effect": "单车仓储达到 400 件",
		"cost": {"credits": 58, "materials": {"steel": 6, "structure": 3}}},
	"workshop": {"steps": ["width", "length", "final"], "cargo": [0, 5, 15, 25],
		"name": "自动化工厂车", "extra": Vector2i.ZERO, "effect": "已配员的生产设备各 +1 批/回合",
		"cost": {"credits": 82, "materials": {"structure": 4, "board": 3}}},
}

static func car_level(car: Dictionary) -> int:
	return 1 + int(car.get("length", false)) + int(car.get("width", false)) + int(car.get("final", false))

static func car_cargo(car: Dictionary) -> int:
	return CARRIAGES[car.id].cargo + CAR_PATHS[car.id].cargo[car_level(car) - 1]

static func car_dimensions(car: Dictionary) -> Vector2i:
	var extra = CAR_PATHS[car.id].extra if car.get("final", false) else Vector2i.ZERO
	return CARRIAGES[car.id].size + extra + Vector2i(2 if car.get("length", false) else 0, 1 if car.get("width", false) else 0)

static func car_name(car: Dictionary) -> String:
	return CAR_PATHS[car.id].name if car.get("final", false) else CARRIAGES[car.id].name

static func car_route(car: Dictionary) -> Array:
	var path = CAR_PATHS[car.id]
	var state = {"id": car.id}
	var rows = [{"name": "基础车体", "size": car_dimensions(state), "cargo": car_cargo(state)}]
	# A legacy car may have bought the second axis first. Show that actual history.
	var steps = path.steps.duplicate()
	if car.get(steps[1], false) and not car.get(steps[0], false):
		steps = [steps[1], steps[0], "final"]
	for step in steps:
		state[step] = true
		var title = path.name if step == "final" else ("加长 2 列" if step == "length" else "加宽 1 行")
		if path.has("stages") and step != "final":
			title = path.stages[rows.size() - 1] + " · " + title
		rows.append({"step": step, "name": title, "size": car_dimensions(state), "cargo": car_cargo(state),
			"cost": path.cost if step == "final" else EXTENSIONS[step]})
	return rows

const STATIONS = [
	{"name": "红锈矿站", "faction": "轨道联盟", "kind": "矿业站", "raw": ["iron_ore", "coal", "scrap"], "demand": ["repair", "structure", "insulation"], "bias": 0, "desc": "旧矿站在解冻窗口开放矿坑。"},
	{"name": "白盐冰原", "faction": "冰原拾荒者", "kind": "矿业站", "raw": ["ice", "quartz", "coal"], "demand": ["insulation", "fuel_pack", "structure"], "bias": -5, "desc": "露天采石场易被冻雨封闭。"},
	{"name": "菌光温室", "faction": "地热居民", "kind": "农业站", "raw": ["biomass", "ice", "wood"], "demand": ["ration", "insulation", "medkit"], "bias": 3, "desc": "密封温室为铁路文明供应可食生物质。"},
	{"name": "沉寂数据塔", "faction": "气象研究所", "kind": "科研遗址", "raw": ["ewaste", "cell", "plastic_scrap"], "demand": ["battery", "repair", "structure"], "bias": -1, "desc": "解冻时可进入旧时代数据中心回收设备。"},
	{"name": "余烬地热站", "faction": "地热居民", "kind": "能源站", "raw": ["crude", "coal", "wood"], "demand": ["battery", "fuel_pack", "insulation"], "bias": 12, "desc": "地热供电使这里成为重要的冬季补给站。"},
	{"name": "铜岭回收场", "faction": "冰原拾荒者", "kind": "回收站", "raw": ["ewaste", "scrap", "quartz"], "demand": ["repair", "structure", "battery"], "bias": 0, "desc": "废线缆与旧设备沉积在被冰封的物流场。"},
	{"name": "霓虹旧市", "faction": "移动工业商团", "kind": "贸易站", "raw": ["plastic_scrap", "ewaste", "biomass"], "demand": ["medkit", "ration", "repair"], "bias": 2, "desc": "移动商团在安全天气窗口交换货物。"},
	{"name": "白噪回收港", "faction": "冰原拾荒者", "kind": "废墟站", "raw": ["scrap", "cell", "plastic_scrap"], "demand": ["repair", "insulation", "structure"], "bias": -3, "desc": "解冻期间可进入货运仓库。"},
	{"name": "远岸物流城", "faction": "轨道联盟", "kind": "工业城市", "raw": ["wood", "crude", "biomass"], "demand": ["ration", "medkit", "structure"], "bias": 3, "desc": "轨道联盟正在恢复这一枢纽。"},
]
const REBUILD_NEEDS = {"structure": 2, "insulation": 2, "repair": 1}
const TECHS = {
	"tech_engine_distribution": {"name": "零号引擎配电升级", "module": "locomotive", "desc": "引擎每回合最大输出 +4，可提高工业配额。"},
	"tech_engine_traction": {"name": "高效牵引传动", "module": "locomotive", "desc": "所有行驶模式的牵引功率 -1（最低1），已出发行程不变。"},
	"tech_material": {"name": "高效炉料", "module": "material", "desc": "材料加工配方耗电 -1（最低1）。"},
	"tech_assembly": {"name": "精益工业装配", "module": "assembly", "desc": "工业装配耗电 -1（最低1）。"},
	"tech_bio": {"name": "生化节能工艺", "module": "bio", "desc": "生物工坊耗电 -1（最低1）。"},
	"tech_energy": {"name": "节能精炼", "module": "energy", "desc": "能源工坊耗电 -1（最低1）。"},
}

static func item_name(id: String) -> String:
	if ITEMS.has(id):
		return ITEMS[id]["name"]
	return id

static func amount_text(parts: Dictionary) -> String:
	var text: Array[String] = []
	for id in parts:
		text.append("%s ×%d" % [item_name(id), int(parts[id])])
	return " + ".join(text)

static func module_cost_text(id: String) -> String:
	if not MODULE_COSTS.has(id):
		return "无建造配方"
	var cost = MODULE_COSTS[id]
	return "%dC + %s" % [cost["credits"], amount_text(cost["materials"])]

static func cost_text(cost: Dictionary) -> String:
	return "%dC + %s" % [cost["credits"], amount_text(cost["materials"])]

static func size_text(dim: Vector2i) -> String:
	return "%d×%d" % [dim.x, dim.y]

# Recipe output is unchanged across material plans. The default plan is tried
# first in auto mode; alternatives are tried in their declared order.
static func material_plans(recipe: Dictionary) -> Array:
	var plans: Array = [{"name": "标准材料", "input": recipe["input"]}]
	for alternative in recipe.get("alternatives", []):
		plans.append(alternative)
	return plans
