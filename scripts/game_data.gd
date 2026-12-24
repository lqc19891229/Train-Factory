extends RefCounted
## All catalog entries are original data for this prototype.
const ITEMS = {
	"scrap": {"name": "废弃机械", "price": 2, "kind": "raw"},
	"ewaste": {"name": "电子废品", "price": 3, "kind": "raw"},
	"cell": {"name": "废旧电池", "price": 4, "kind": "raw"},
	"fungus": {"name": "变异菌丝", "price": 2, "kind": "raw"},
	"metal": {"name": "金属", "price": 4, "kind": "material"},
	"electro": {"name": "电子元件", "price": 5, "kind": "material"},
	"chem": {"name": "化学材料", "price": 4, "kind": "material"},
	"alloy": {"name": "复合合金", "price": 10, "kind": "material"},
	"sensor": {"name": "微型传感器", "price": 11, "kind": "material"},
	"parts": {"name": "机械零件", "price": 9, "kind": "goods"},
	"board": {"name": "电路板", "price": 12, "kind": "goods"},
	"food": {"name": "合成食品", "price": 7, "kind": "goods"},
	"med": {"name": "药品", "price": 13, "kind": "goods"},
	"drive": {"name": "动力模块", "price": 36, "kind": "advanced"},
	"neural": {"name": "神经接口", "price": 40, "kind": "advanced"},
	"fuel": {"name": "燃料", "price": 5, "kind": "fuel"},
}
const RAW = ["scrap", "ewaste", "cell", "fungus"]
const BASIC_GOODS = ["parts", "board", "food", "med"]
const ADVANCED_GOODS = ["drive", "neural"]
const GOODS = ["parts", "board", "food", "med", "drive", "neural"]
const MODULES = {
	"recycler": {
		"name": "拆解模块", "size": Vector2i(2, 2), "tag": "回收", "color": Color("#b88a4c"), "slots": 2,
		"desc": "从沿途废品中提取基础工业材料。",
		"recipes": [
			{"name": "机械拆解", "grade": 3, "input": {"scrap": 2}, "output": {"metal": 2}, "alternatives": [
				{"name": "混合废料", "input": {"scrap": 1, "ewaste": 2}},
				{"name": "电子壳体", "input": {"ewaste": 3}},
			]},
			{"name": "电子拆解", "grade": 2, "input": {"ewaste": 2}, "output": {"electro": 2}, "alternatives": [
				{"name": "电池控制板", "input": {"cell": 3}},
				{"name": "混合电子废料", "input": {"ewaste": 1, "scrap": 2}},
			]},
			{"name": "电池提取", "grade": 1, "input": {"cell": 2}, "output": {"chem": 2}, "alternatives": [
				{"name": "菌丝萃取", "input": {"fungus": 4}},
			]},
			{"name": "整机分拣", "grade": 2, "input": {"scrap": 2, "ewaste": 1}, "output": {"metal": 2, "electro": 1}, "alternatives": [
				{"name": "混合残骸", "input": {"scrap": 2, "cell": 2}},
			]},
		],
	},
	"mechanic": {
		"name": "机械加工模块", "size": Vector2i(2, 1), "tag": "制造", "color": Color("#df9858"), "slots": 2,
		"desc": "加工机械零件、合金与动力模块。",
		"recipes": [
			{"name": "精密加工", "grade": 3, "input": {"metal": 1}, "output": {"parts": 1}, "alternatives": [
				{"name": "废件翻修", "input": {"scrap": 2}},
			]},
			{"name": "批量机加工", "grade": 2, "input": {"alloy": 1, "metal": 1}, "output": {"parts": 3}, "alternatives": [
				{"name": "粗料批制", "input": {"scrap": 5, "metal": 1}},
			]},
			{"name": "控制板装配", "grade": 1, "input": {"electro": 2, "metal": 1}, "output": {"board": 1}, "alternatives": [
				{"name": "旧板再造", "input": {"ewaste": 3, "metal": 1}},
			]},
			{"name": "合金压铸", "grade": 2, "input": {"metal": 2, "chem": 1}, "output": {"alloy": 1}, "alternatives": [
				{"name": "废钢复合", "input": {"scrap": 4, "chem": 1}},
			]},
			{"name": "动力模块组装", "grade": 2, "input": {"parts": 2, "board": 1}, "output": {"drive": 1}, "alternatives": [
				{"name": "合金机组", "input": {"parts": 1, "alloy": 1, "board": 1}},
			]},
		],
	},
	"electronics": {
		"name": "电子加工模块", "size": Vector2i(2, 1), "tag": "微电子", "color": Color("#58bdb9"), "slots": 2,
		"desc": "制造电路板、传感器与神经接口。",
		"recipes": [
			{"name": "电路板制造", "grade": 3, "input": {"electro": 1}, "output": {"board": 1}, "alternatives": [
				{"name": "废板修复", "input": {"ewaste": 2}},
			]},
			{"name": "批量封装", "grade": 2, "input": {"electro": 2, "chem": 1}, "output": {"board": 3}, "alternatives": [
				{"name": "回收板封装", "input": {"ewaste": 5}},
			]},
			{"name": "微型组件", "grade": 1, "input": {"metal": 2}, "output": {"parts": 1}, "alternatives": [
				{"name": "废件精整", "input": {"scrap": 3}},
			]},
			{"name": "传感器组装", "grade": 3, "input": {"electro": 2}, "output": {"sensor": 1}, "alternatives": [
				{"name": "拆机校准", "input": {"ewaste": 3, "metal": 1}},
			]},
			{"name": "神经接口组装", "grade": 2, "input": {"board": 1, "sensor": 1, "chem": 1}, "output": {"neural": 1}, "alternatives": [
				{"name": "双板接口", "input": {"board": 2, "chem": 2}},
			]},
		],
	},
	"chemical": {
		"name": "化工模块", "size": Vector2i(2, 2), "tag": "化学", "color": Color("#a68be4"), "slots": 2,
		"desc": "提取化学材料、制药、合成燃料及复合材料。",
		"recipes": [
			{"name": "电解提取", "grade": 3, "input": {"cell": 1}, "output": {"chem": 2}, "alternatives": [
				{"name": "生化分解", "input": {"fungus": 3}},
			]},
			{"name": "合成燃料", "grade": 2, "input": {"chem": 1}, "output": {"fuel": 2}, "alternatives": [
				{"name": "旧电芯转化", "input": {"cell": 2}},
				{"name": "生物燃料", "input": {"fungus": 2, "cell": 1}},
			]},
			{"name": "药剂合成", "grade": 1, "input": {"chem": 1, "fungus": 1}, "output": {"med": 1}, "alternatives": [
				{"name": "纯生化制药", "input": {"fungus": 3}},
			]},
			{"name": "化学复合", "grade": 2, "input": {"metal": 1, "chem": 2}, "output": {"alloy": 1}, "alternatives": [
				{"name": "废料复合", "input": {"scrap": 3, "cell": 2}},
			]},
		],
	},
	"bio": {
		"name": "生物培育模块", "size": Vector2i(2, 2), "tag": "生物", "color": Color("#83bc7e"), "slots": 2,
		"desc": "培育菌丝、合成食品、制药和生物传感器。",
		"recipes": [
			{"name": "蛋白培育", "grade": 3, "input": {"fungus": 1}, "output": {"food": 2}, "alternatives": [
				{"name": "合成营养液", "input": {"chem": 2}},
			]},
			{"name": "生物制药", "grade": 2, "input": {"fungus": 2}, "output": {"med": 1}, "alternatives": [
				{"name": "化学培养", "input": {"chem": 1, "fungus": 1}},
			]},
			{"name": "发酵提取", "grade": 1, "input": {"fungus": 2}, "output": {"chem": 1}, "alternatives": [
				{"name": "营养液回收", "input": {"food": 2}},
			]},
			{"name": "生物传感器", "grade": 2, "input": {"fungus": 2, "electro": 1}, "output": {"sensor": 1}, "alternatives": [
				{"name": "培养基标定", "input": {"food": 2, "electro": 1}},
			]},
		],
	},
	"refinery": {
		"name": "能源精炼模块", "size": Vector2i(2, 3), "tag": "能源", "color": Color("#e3c76e"), "slots": 2,
		"desc": "再生能源、冶炼合金和装配动力模块。",
		"recipes": [
			{"name": "电池再生", "grade": 3, "input": {"cell": 1}, "output": {"fuel": 2}, "alternatives": [
				{"name": "化学储能", "input": {"chem": 2}},
			]},
			{"name": "热解冶炼", "grade": 2, "input": {"scrap": 2}, "output": {"metal": 2}, "alternatives": [
				{"name": "混合冶炼", "input": {"scrap": 1, "ewaste": 2}},
			]},
			{"name": "工业提炼", "grade": 1, "input": {"cell": 2}, "output": {"chem": 1}, "alternatives": [
				{"name": "生物提炼", "input": {"fungus": 3}},
			]},
			{"name": "高温熔炼", "grade": 3, "input": {"metal": 2}, "output": {"alloy": 1}, "alternatives": [
				{"name": "废钢熔炼", "input": {"scrap": 4, "chem": 1}},
			]},
			{"name": "储能机组", "grade": 2, "input": {"alloy": 1, "parts": 1, "cell": 2}, "output": {"drive": 1}, "alternatives": [
				{"name": "再生机组", "input": {"parts": 2, "board": 1, "cell": 1}},
			]},
		],
	},
	"medical": {
		"name": "医疗模块", "size": Vector2i(1, 2), "tag": "医疗", "color": Color("#e07991"), "slots": 2,
		"desc": "生产药品、营养剂并校准神经接口。",
		"recipes": [
			{"name": "精制药品", "grade": 3, "input": {"chem": 1}, "output": {"med": 1}, "alternatives": [
				{"name": "急救药剂", "input": {"fungus": 2}},
			]},
			{"name": "复合急救药剂", "grade": 2, "input": {"food": 1, "chem": 1}, "output": {"med": 2}, "alternatives": [
				{"name": "菌丝急救剂", "input": {"fungus": 3, "chem": 1}},
			]},
			{"name": "营养合剂", "grade": 1, "input": {"fungus": 2}, "output": {"food": 1}, "alternatives": [
				{"name": "人工营养剂", "input": {"chem": 2}},
			]},
			{"name": "神经接口校准", "grade": 3, "input": {"board": 1, "sensor": 1, "med": 1}, "output": {"neural": 1}, "alternatives": [
				{"name": "替代神经电路", "input": {"board": 2, "sensor": 1, "fungus": 1}},
			]},
		],
	},
}
# Blueprint ownership and construction are separate. Costs are per module.
const MODULE_COSTS = {
	"recycler": {"credits": 8, "materials": {"metal": 2}},
	"mechanic": {"credits": 12, "materials": {"metal": 3, "electro": 1}},
	"electronics": {"credits": 14, "materials": {"metal": 2, "electro": 2}},
	"chemical": {"credits": 18, "materials": {"metal": 3, "chem": 2, "parts": 1}},
	"bio": {"credits": 10, "materials": {"metal": 2, "chem": 1}},
	"refinery": {"credits": 20, "materials": {"metal": 3, "electro": 1, "board": 1}},
	"medical": {"credits": 15, "materials": {"metal": 2, "chem": 2}},
}
# Hulls provide space only; they never have recipes or workers.
const CARRIAGES = {
	"light": {"name": "轻型车厢", "size": Vector2i(6, 3), "color": Color("#9aaeb2"), "credits": 10, "materials": {"metal": 2}},
	"standard": {"name": "标准车厢", "size": Vector2i(8, 4), "color": Color("#75a7ad"), "credits": 16, "materials": {"metal": 3, "electro": 1}},
	"heavy": {"name": "重型车厢", "size": Vector2i(10, 4), "color": Color("#c69a66"), "credits": 24, "materials": {"metal": 5, "electro": 1, "parts": 1}},
}
const STATIONS = [
	{"name": "红锈拆车场", "kind": "拆解聚落", "raw": ["scrap", "ewaste", "cell"], "desc": "露天堆放着报废的运输机械。"},
	{"name": "霓虹旧市", "kind": "黑市", "raw": ["ewaste", "cell", "scrap"], "desc": "废旧终端与改造零件流入这里。"},
	{"name": "深井矿站", "kind": "工业站", "raw": ["scrap", "cell", "ewaste"], "desc": "幸存的重型设备尚未完全拆除。"},
	{"name": "菌光温室", "kind": "生物聚落", "raw": ["fungus", "cell", "ewaste"], "desc": "地下培养舱储存着活性菌种。"},
	{"name": "沉寂数据塔", "kind": "企业遗址", "raw": ["ewaste", "scrap", "cell"], "desc": "服务器与供电电池散落在站台。"},
	{"name": "余烬医疗站", "kind": "医疗聚落", "raw": ["fungus", "ewaste", "scrap"], "desc": "临时诊所仍在向幸存者开放。"},
	{"name": "白噪回收港", "kind": "贸易港", "raw": ["cell", "scrap", "fungus"], "desc": "轨旁市场收集来自各区的货物。"},
	{"name": "黑雨物流城", "kind": "物流枢纽", "raw": ["scrap", "fungus", "ewaste"], "desc": "封闭仓库内还有旧时代的设施。"},
]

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
