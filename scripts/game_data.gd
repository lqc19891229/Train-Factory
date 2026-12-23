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
	"parts": {"name": "机械零件", "price": 9, "kind": "goods"},
	"board": {"name": "电路板", "price": 12, "kind": "goods"},
	"food": {"name": "合成食品", "price": 7, "kind": "goods"},
	"med": {"name": "药品", "price": 13, "kind": "goods"},
	"fuel": {"name": "燃料", "price": 5, "kind": "fuel"},
}
const RAW = ["scrap", "ewaste", "cell", "fungus"]
const GOODS = ["parts", "board", "food", "med"]
const CARS = {
	"recycler": {
		"name": "拆解车", "tag": "回收", "color": Color("#b88a4c"), "slots": 2,
		"desc": "从沿途废品中提取基础工业材料。",
		"recipes": [
			{"name": "机械拆解", "grade": 3, "input": {"scrap": 2}, "output": {"metal": 2}},
			{"name": "电子拆解", "grade": 2, "input": {"ewaste": 2}, "output": {"electro": 2}},
			{"name": "电池提取", "grade": 1, "input": {"cell": 2}, "output": {"chem": 2}},
		],
	},
	"mechanic": {
		"name": "机械工坊", "tag": "制造", "color": Color("#df9858"), "slots": 2,
		"desc": "高效制造机械零件，也能处理未经加工的废品。",
		"recipes": [
			{"name": "精密加工", "grade": 3, "input": {"metal": 1}, "output": {"parts": 1}},
			{"name": "废件翻修", "grade": 2, "input": {"scrap": 2}, "output": {"parts": 1}},
			{"name": "控制板装配", "grade": 1, "input": {"electro": 2, "metal": 1}, "output": {"board": 1}},
		],
	},
	"electronics": {
		"name": "电子工坊", "tag": "微电子", "color": Color("#58bdb9"), "slots": 2,
		"desc": "将电子元件组装为高价值的电路板。",
		"recipes": [
			{"name": "电路板制造", "grade": 3, "input": {"electro": 1}, "output": {"board": 1}},
			{"name": "废板修复", "grade": 2, "input": {"ewaste": 2}, "output": {"board": 1}},
			{"name": "微型组件", "grade": 1, "input": {"metal": 2}, "output": {"parts": 1}},
		],
	},
	"chemical": {
		"name": "化工车", "tag": "化学", "color": Color("#a68be4"), "slots": 2,
		"desc": "提取化学材料并在能源危机时补充燃料。",
		"recipes": [
			{"name": "电解提取", "grade": 3, "input": {"cell": 1}, "output": {"chem": 2}},
			{"name": "合成燃料", "grade": 2, "input": {"chem": 1}, "output": {"fuel": 2}},
			{"name": "药剂合成", "grade": 1, "input": {"chem": 1, "fungus": 1}, "output": {"med": 1}},
		],
	},
	"bio": {
		"name": "生物培育车", "tag": "生物", "color": Color("#83bc7e"), "slots": 2,
		"desc": "培育菌丝、合成食品和医用材料。",
		"recipes": [
			{"name": "蛋白培育", "grade": 3, "input": {"fungus": 1}, "output": {"food": 2}},
			{"name": "生物制药", "grade": 2, "input": {"fungus": 2}, "output": {"med": 1}},
			{"name": "发酵提取", "grade": 1, "input": {"fungus": 2}, "output": {"chem": 1}},
		],
	},
	"refinery": {
		"name": "能源精炼车", "tag": "能源", "color": Color("#e3c76e"), "slots": 2,
		"desc": "高效回收能源，延长列车续航。",
		"recipes": [
			{"name": "电池再生", "grade": 3, "input": {"cell": 1}, "output": {"fuel": 2}},
			{"name": "热解冶炼", "grade": 2, "input": {"scrap": 2}, "output": {"metal": 2}},
			{"name": "工业提炼", "grade": 1, "input": {"cell": 2}, "output": {"chem": 1}},
		],
	},
	"medical": {
		"name": "医疗工坊", "tag": "医疗", "color": Color("#e07991"), "slots": 2,
		"desc": "生产高价值药品，也可回收处理生物废料。",
		"recipes": [
			{"name": "精制药品", "grade": 3, "input": {"chem": 1}, "output": {"med": 1}},
			{"name": "急救药剂", "grade": 2, "input": {"fungus": 2}, "output": {"med": 1}},
			{"name": "营养合剂", "grade": 1, "input": {"fungus": 2}, "output": {"food": 1}},
		],
	},
}
# Blueprint ownership and construction are separate. Costs are per carriage.
const BUILD_COSTS = {
	"mechanic": {"credits": 12, "materials": {"metal": 3, "electro": 1}},
	"electronics": {"credits": 14, "materials": {"metal": 2, "electro": 2}},
	"chemical": {"credits": 18, "materials": {"metal": 3, "chem": 2, "parts": 1}},
	"bio": {"credits": 10, "materials": {"metal": 2, "chem": 1}},
	"refinery": {"credits": 20, "materials": {"metal": 3, "electro": 1, "board": 1}},
	"medical": {"credits": 15, "materials": {"metal": 2, "chem": 2}},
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

static func build_cost_text(id: String) -> String:
	if not BUILD_COSTS.has(id):
		return "初始编组"
	var cost = BUILD_COSTS[id]
	return "%dC + %s" % [cost["credits"], amount_text(cost["materials"])]
