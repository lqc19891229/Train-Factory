extends RefCounted
## Original game-unit compositions, not real chemical manufacturing formulae.
const ITEMS = {
	"ice": {"name": "水冰", "price": 3, "kind": "raw", "composition": {"H": 8, "O": 4}},
	"biomass": {"name": "生物质", "price": 6, "kind": "raw", "composition": {"C": 6, "H": 10, "O": 4, "N": 2}},
	"coal": {"name": "碳质矿石", "price": 4, "kind": "raw", "composition": {"C": 8, "H": 4, "O": 2}},
	"iron_ore": {"name": "铁矿石", "price": 6, "kind": "raw", "composition": {"Fe": 8, "O": 6}},
	"quartz": {"name": "石英矿石", "price": 5, "kind": "raw", "composition": {"Si": 4, "O": 8}},
	"copper_ore": {"name": "铜矿石", "price": 5, "kind": "raw", "composition": {"Cu": 4, "O": 4}},
	"lithium_ore": {"name": "含锂矿石", "price": 8, "kind": "raw", "composition": {"Li": 4, "Si": 2, "O": 6}},
	"cell": {"name": "废旧电池", "price": 7, "kind": "raw", "composition": {"Li": 2, "Cu": 2, "C": 4, "O": 4}},
	"gas_mix": {"name": "混合气体", "price": 5, "kind": "raw", "composition": {"N": 8, "O": 4, "C": 2}},
	"scrap": {"name": "工业废料", "price": 7, "kind": "raw", "composition": {"Fe": 6, "Cu": 4, "Si": 2, "C": 2}},
	"H": {"name": "氢 H", "price": 1, "kind": "element", "composition": {"H": 1}},
	"C": {"name": "碳 C", "price": 1, "kind": "element", "composition": {"C": 1}},
	"O": {"name": "氧 O", "price": 1, "kind": "element", "composition": {"O": 1}},
	"N": {"name": "氮 N", "price": 2, "kind": "element", "composition": {"N": 1}},
	"Fe": {"name": "铁 Fe", "price": 2, "kind": "element", "composition": {"Fe": 1}},
	"Si": {"name": "硅 Si", "price": 2, "kind": "element", "composition": {"Si": 1}},
	"Cu": {"name": "铜 Cu", "price": 2, "kind": "element", "composition": {"Cu": 1}},
	"Li": {"name": "锂 Li", "price": 3, "kind": "element", "composition": {"Li": 1}},
	"water": {"name": "工业水", "price": 3, "kind": "material", "composition": {"H": 2, "O": 1}},
	"oxygen": {"name": "氧气", "price": 3, "kind": "material", "composition": {"O": 2}},
	"hydrogen": {"name": "氢气", "price": 3, "kind": "material", "composition": {"H": 2}},
	"carbon_base": {"name": "碳基料", "price": 5, "kind": "material", "composition": {"C": 4}},
	"steel": {"name": "钢坯", "price": 9, "kind": "material", "composition": {"Fe": 4, "C": 1}},
	"glass": {"name": "玻璃基材", "price": 8, "kind": "material", "composition": {"Si": 2, "O": 4}},
	"conductor": {"name": "铜导体", "price": 9, "kind": "material", "composition": {"Cu": 4}},
	"wafer": {"name": "硅基片", "price": 10, "kind": "material", "composition": {"Si": 4}},
	"active": {"name": "电池活性材料", "price": 13, "kind": "material", "composition": {"Li": 2, "C": 2, "O": 4}},
	"polymer": {"name": "聚合物", "price": 7, "kind": "material", "composition": {"C": 2, "H": 4}},
	"culture": {"name": "生物培养基", "price": 15, "kind": "material", "composition": {"C": 4, "H": 8, "O": 4, "N": 2}},
	"nitrogen_base": {"name": "含氮基材", "price": 9, "kind": "material", "composition": {"N": 2, "H": 4, "O": 2}},
	"structure": {"name": "结构组件", "price": 32, "kind": "goods", "composition": {"Fe": 8, "C": 4, "H": 4}},
	"repair": {"name": "维修组件", "price": 31, "kind": "goods", "composition": {"Fe": 4, "C": 3, "Cu": 4, "H": 4}},
	"electronic": {"name": "电子组件", "price": 34, "kind": "goods", "composition": {"Si": 6, "Cu": 4, "O": 4}},
	"battery": {"name": "电池模块", "price": 44, "kind": "goods", "composition": {"Li": 2, "C": 8, "O": 4, "Cu": 4, "H": 4}},
	"fuel_can": {"name": "氢燃料罐", "price": 20, "kind": "goods", "composition": {"H": 4, "Fe": 4, "C": 1}},
	"oxygen_can": {"name": "氧气补给罐", "price": 20, "kind": "goods", "composition": {"O": 4, "Fe": 4, "C": 1}},
	"filter": {"name": "过滤芯", "price": 26, "kind": "goods", "composition": {"C": 6, "H": 4, "Si": 2, "O": 4}},
	"ration": {"name": "压缩口粮", "price": 40, "kind": "goods", "composition": {"C": 8, "H": 18, "O": 9, "N": 4}},
	"medkit": {"name": "医疗包", "price": 32, "kind": "goods", "composition": {"C": 6, "H": 14, "O": 5, "N": 2}},
	"agri": {"name": "农业培养包", "price": 35, "kind": "goods", "composition": {"N": 4, "H": 14, "O": 7, "C": 4}},
	"fuel": {"name": "能源", "price": 2, "kind": "fuel", "composition": {}},
}
const RAW = ["ice", "biomass", "coal", "iron_ore", "quartz", "copper_ore", "lithium_ore", "cell", "gas_mix", "scrap"]
const ELEMENTS = ["H", "C", "O", "N", "Fe", "Si", "Cu", "Li"]
const MATERIALS = ["water", "oxygen", "hydrogen", "carbon_base", "steel", "glass", "conductor", "wafer", "active", "polymer", "culture", "nitrogen_base"]
const GOODS = ["structure", "repair", "electronic", "battery", "fuel_can", "oxygen_can", "filter", "ration", "medkit", "agri"]
const BASIC_GOODS = ["structure", "repair", "filter", "oxygen_can", "fuel_can", "ration"]
const ADVANCED_GOODS = ["electronic", "battery", "medkit", "agri"]
const MODULES = {
	"recycler": {
		"name": "物质分解机",
		"size": Vector2i(2, 2),
		"tag": "分解",
		"color": Color("#b88a4c"),
		"slots": 2,
		"desc": "将采集物质转化为抽象基础元素，全部产物进入共享库存。",
		"recipes": [
			{"name": "水冰分解", "grade": 1, "input": {"ice": 1}, "output": {"H": 8, "O": 4}, "energy": 1, "alternatives": []},
			{"name": "生物质分解", "grade": 1, "input": {"biomass": 1}, "output": {"C": 6, "H": 10, "O": 4, "N": 2}, "energy": 1, "alternatives": []},
			{"name": "碳质矿石分解", "grade": 1, "input": {"coal": 1}, "output": {"C": 8, "H": 4, "O": 2}, "energy": 1, "alternatives": []},
			{"name": "铁矿石分解", "grade": 1, "input": {"iron_ore": 1}, "output": {"Fe": 8, "O": 6}, "energy": 1, "alternatives": []},
			{"name": "石英矿石分解", "grade": 1, "input": {"quartz": 1}, "output": {"Si": 4, "O": 8}, "energy": 1, "alternatives": []},
			{"name": "铜矿石分解", "grade": 1, "input": {"copper_ore": 1}, "output": {"Cu": 4, "O": 4}, "energy": 1, "alternatives": []},
			{"name": "含锂矿石分解", "grade": 1, "input": {"lithium_ore": 1}, "output": {"Li": 4, "Si": 2, "O": 6}, "energy": 2, "alternatives": []},
			{"name": "废旧电池分解", "grade": 1, "input": {"cell": 1}, "output": {"Li": 2, "Cu": 2, "C": 4, "O": 4}, "energy": 2, "alternatives": []},
			{"name": "混合气体分解", "grade": 1, "input": {"gas_mix": 1}, "output": {"N": 8, "O": 4, "C": 2}, "energy": 1, "alternatives": []},
			{"name": "工业废料分解", "grade": 1, "input": {"scrap": 1}, "output": {"Fe": 6, "Cu": 4, "Si": 2, "C": 2}, "energy": 2, "alternatives": []},
		],
	},
	"chemical": {
		"name": "化学合成机",
		"size": Vector2i(2, 2),
		"tag": "化工",
		"color": Color("#a68be4"),
		"slots": 2,
		"desc": "合成通用化学材料，部分配方允许等元素替代。",
		"recipes": [
			{"name": "聚合物合成", "grade": 2, "input": {"C": 2, "H": 4}, "output": {"polymer": 1}, "energy": 1, "alternatives": [{"name": "氢气原料", "input": {"C": 2, "hydrogen": 2}}]},
			{"name": "工业水合成", "grade": 2, "input": {"H": 2, "O": 1}, "output": {"water": 1}, "energy": 1, "alternatives": [{"name": "氢气原料", "input": {"hydrogen": 1, "O": 1}}]},
			{"name": "氧气合成", "grade": 2, "input": {"O": 2}, "output": {"oxygen": 1}, "energy": 1, "alternatives": []},
			{"name": "氢气合成", "grade": 2, "input": {"H": 2}, "output": {"hydrogen": 1}, "energy": 1, "alternatives": []},
			{"name": "含氮基材合成", "grade": 2, "input": {"N": 2, "H": 4, "O": 2}, "output": {"nitrogen_base": 1}, "energy": 1, "alternatives": [{"name": "工业水原料", "input": {"N": 2, "water": 2}}]},
		],
	},
	"material": {
		"name": "材料加工机",
		"size": Vector2i(2, 2),
		"tag": "材料",
		"color": Color("#df9858"),
		"slots": 2,
		"desc": "加工钢坯、玻璃和碳基材料。",
		"recipes": [
			{"name": "钢坯合成", "grade": 2, "input": {"Fe": 4, "C": 1}, "output": {"steel": 1}, "energy": 1, "alternatives": []},
			{"name": "碳基料合成", "grade": 2, "input": {"C": 4}, "output": {"carbon_base": 1}, "energy": 1, "alternatives": []},
			{"name": "玻璃基材合成", "grade": 2, "input": {"Si": 2, "O": 4}, "output": {"glass": 1}, "energy": 1, "alternatives": []},
		],
	},
	"assembly": {
		"name": "工业装配机",
		"size": Vector2i(3, 2),
		"tag": "装配",
		"color": Color("#78b9bd"),
		"slots": 2,
		"desc": "将中间材料装配成机械、电子与补给商品。",
		"recipes": [
			{"name": "结构组件装配", "grade": 3, "input": {"steel": 2, "polymer": 1}, "output": {"structure": 1}, "energy": 2, "alternatives": []},
			{"name": "维修组件装配", "grade": 3, "input": {"steel": 1, "conductor": 1, "polymer": 1}, "output": {"repair": 1}, "energy": 2, "alternatives": []},
			{"name": "电子组件装配", "grade": 3, "input": {"wafer": 1, "conductor": 1, "glass": 1}, "output": {"electronic": 1}, "energy": 2, "alternatives": []},
			{"name": "过滤芯装配", "grade": 3, "input": {"carbon_base": 1, "polymer": 1, "glass": 1}, "output": {"filter": 1}, "energy": 2, "alternatives": []},
			{"name": "氧气补给罐装配", "grade": 3, "input": {"oxygen": 2, "steel": 1}, "output": {"oxygen_can": 1}, "energy": 2, "alternatives": []},
			{"name": "氢燃料罐装配", "grade": 3, "input": {"hydrogen": 2, "steel": 1}, "output": {"fuel_can": 1}, "energy": 2, "alternatives": []},
		],
	},
	"precision": {
		"name": "精密加工机",
		"size": Vector2i(2, 2),
		"tag": "电子",
		"color": Color("#58bdb9"),
		"slots": 2,
		"desc": "加工铜导体和硅基片，开启电子产品生产。",
		"recipes": [
			{"name": "铜导体合成", "grade": 2, "input": {"Cu": 4}, "output": {"conductor": 1}, "energy": 1, "alternatives": []},
			{"name": "硅基片合成", "grade": 2, "input": {"Si": 4}, "output": {"wafer": 1}, "energy": 1, "alternatives": []},
		],
	},
	"bio": {
		"name": "生物反应器",
		"size": Vector2i(2, 3),
		"tag": "生化",
		"color": Color("#83bc7e"),
		"slots": 2,
		"desc": "合成培养基并制造民生产品。",
		"recipes": [
			{"name": "生物培养基合成", "grade": 2, "input": {"C": 4, "H": 8, "O": 4, "N": 2}, "output": {"culture": 1}, "energy": 2, "alternatives": [{"name": "工业水培养", "input": {"C": 4, "water": 4, "N": 2}}]},
			{"name": "压缩口粮装配", "grade": 3, "input": {"culture": 2, "water": 1}, "output": {"ration": 1}, "energy": 2, "alternatives": []},
			{"name": "医疗包装配", "grade": 3, "input": {"culture": 1, "water": 1, "polymer": 1}, "output": {"medkit": 1}, "energy": 2, "alternatives": []},
			{"name": "农业培养包装配", "grade": 3, "input": {"nitrogen_base": 1, "culture": 1, "water": 1}, "output": {"agri": 1}, "energy": 2, "alternatives": []},
		],
	},
	"energy": {
		"name": "能源工坊",
		"size": Vector2i(2, 2),
		"tag": "能源",
		"color": Color("#e3c76e"),
		"slots": 2,
		"desc": "制造电池材料和储能商品；储能商品不提供免费的牵引电力。",
		"recipes": [
			{"name": "电池活性材料合成", "grade": 2, "input": {"Li": 2, "C": 2, "O": 4}, "output": {"active": 1}, "energy": 2, "alternatives": []},
			{"name": "电池模块装配", "grade": 3, "input": {"active": 1, "carbon_base": 1, "conductor": 1, "polymer": 1}, "output": {"battery": 1}, "energy": 2, "alternatives": []},
			{"name": "氢燃料罐装配", "grade": 3, "input": {"hydrogen": 2, "steel": 1}, "output": {"fuel_can": 1}, "energy": 2, "alternatives": []},
		],
	},
	"recovery": {
		"name": "回收拆解机",
		"size": Vector2i(2, 2),
		"tag": "回收",
		"color": Color("#e07991"),
		"slots": 2,
		"desc": "按元素构成回收工业产品，向下取整返还一半；其余视为损耗。",
		"recipes": [
			{"name": "结构组件回收", "grade": 1, "input": {"structure": 1}, "output": {"Fe": 4, "C": 2, "H": 2}, "energy": 1, "alternatives": []},
			{"name": "维修组件回收", "grade": 1, "input": {"repair": 1}, "output": {"Fe": 2, "C": 1, "Cu": 2, "H": 2}, "energy": 1, "alternatives": []},
			{"name": "电子组件回收", "grade": 1, "input": {"electronic": 1}, "output": {"Si": 3, "Cu": 2, "O": 2}, "energy": 1, "alternatives": []},
			{"name": "电池模块回收", "grade": 1, "input": {"battery": 1}, "output": {"Li": 1, "C": 4, "O": 2, "Cu": 2, "H": 2}, "energy": 1, "alternatives": []},
			{"name": "氢燃料罐回收", "grade": 1, "input": {"fuel_can": 1}, "output": {"H": 2, "Fe": 2}, "energy": 1, "alternatives": []},
			{"name": "氧气补给罐回收", "grade": 1, "input": {"oxygen_can": 1}, "output": {"O": 2, "Fe": 2}, "energy": 1, "alternatives": []},
			{"name": "过滤芯回收", "grade": 1, "input": {"filter": 1}, "output": {"C": 3, "H": 2, "Si": 1, "O": 2}, "energy": 1, "alternatives": []},
			{"name": "压缩口粮回收", "grade": 1, "input": {"ration": 1}, "output": {"C": 4, "H": 9, "O": 4, "N": 2}, "energy": 1, "alternatives": []},
			{"name": "医疗包回收", "grade": 1, "input": {"medkit": 1}, "output": {"C": 3, "H": 7, "O": 2, "N": 1}, "energy": 1, "alternatives": []},
			{"name": "农业培养包回收", "grade": 1, "input": {"agri": 1}, "output": {"N": 2, "H": 7, "O": 3, "C": 2}, "energy": 1, "alternatives": []},
		],
	},
}
const MODULE_COSTS = {
	"recycler": {"credits": 12, "materials": {"steel": 2}},
	"chemical": {"credits": 14, "materials": {"steel": 2, "polymer": 1}},
	"material": {"credits": 14, "materials": {"steel": 2, "glass": 1}},
	"assembly": {"credits": 18, "materials": {"steel": 3, "polymer": 1}},
	"precision": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"bio": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"energy": {"credits": 16, "materials": {"steel": 2, "polymer": 1}},
	"recovery": {"credits": 14, "materials": {"steel": 2, "polymer": 1}},
}
const CARRIAGES = {
	"light": {"name": "轻型车厢", "size": Vector2i(6, 3), "color": Color("#9aaeb2"), "credits": 16, "materials": {"steel": 2}},
	"standard": {"name": "标准车厢", "size": Vector2i(8, 4), "color": Color("#75a7ad"), "credits": 22, "materials": {"steel": 3, "polymer": 1}},
	"heavy": {"name": "重型车厢", "size": Vector2i(10, 4), "color": Color("#c69a66"), "credits": 32, "materials": {"structure": 2, "steel": 2}},
}
const STATIONS = [
	{"name": "红锈矿站", "kind": "矿业站", "raw": ["iron_ore", "coal", "scrap"], "demand": ["repair", "structure", "oxygen_can"], "desc": "旧钢铁厂已停摆，矿石仍在轨旁堆积。"},
	{"name": "白盐冰原", "kind": "矿业站", "raw": ["ice", "quartz", "lithium_ore"], "demand": ["filter", "structure", "fuel_can"], "desc": "冻土下残留旧时代的矿脉。"},
	{"name": "菌光温室", "kind": "农业站", "raw": ["biomass", "ice", "gas_mix"], "demand": ["agri", "filter", "structure"], "desc": "幸存者用密封温室重新培植作物。"},
	{"name": "沉寂数据塔", "kind": "科研遗址", "raw": ["scrap", "cell", "quartz"], "demand": ["electronic", "battery", "repair"], "desc": "科研设施的废弃设备仍可回收。"},
	{"name": "余烬能源站", "kind": "能源站", "raw": ["cell", "lithium_ore", "gas_mix"], "demand": ["battery", "fuel_can", "structure"], "desc": "尚可运转的电网向列车出售能源。"},
	{"name": "铜岭采矿场", "kind": "矿业站", "raw": ["copper_ore", "iron_ore", "quartz"], "demand": ["repair", "oxygen_can", "structure"], "desc": "各类矿石储备分散在矿坑和转运场。"},
	{"name": "霓虹旧市", "kind": "贸易站", "raw": ["scrap", "biomass", "copper_ore"], "demand": ["electronic", "medkit", "filter"], "desc": "幸存的商人交换旧工业制品。"},
	{"name": "白噪回收港", "kind": "废墟站", "raw": ["scrap", "cell", "coal"], "demand": ["repair", "filter", "oxygen_can"], "desc": "旧货运仓库里堆满了失效机械。"},
	{"name": "远岸物流城", "kind": "工业城市", "raw": ["copper_ore", "gas_mix", "biomass"], "demand": ["ration", "medkit", "structure"], "desc": "新的聚落正在废弃物流中心成长。"},
]
const REBUILD_NEEDS = {"structure": 2, "oxygen_can": 2, "filter": 1}
const STARTERS = ["recycler", "chemical", "material", "assembly"]
const TECHS = {
	"tech_recycler": {"name": "低耗物质分解", "module": "recycler", "desc": "高耗分解配方能源 -1（最低1），不改变元素产量。"},
	"tech_assembly": {"name": "精益工业装配", "module": "assembly", "desc": "工业装配配方能源 -1（最低1），提高生产利润。"},
	"tech_bio": {"name": "生化节能工艺", "module": "bio", "desc": "生物反应器配方能源 -1（最低1）。"},
	"tech_energy": {"name": "储能节能工艺", "module": "energy", "desc": "能源工坊配方能源 -1（最低1），不直接产生能源。"}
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
