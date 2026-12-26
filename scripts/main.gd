extends Control
const Survival = preload("res://scripts/city_survival.gd")
const Infra = preload("res://scripts/infrastructure.gd")
const Regions = preload("res://scripts/regions.gd")
const EngineCore = preload("res://scripts/perpetual_engine.gd")
const Data = preload("res://scripts/game_data.gd")
const Guide = preload("res://scripts/onboarding.gd")
const RunState = preload("res://scripts/run_state.gd")
const TrainView = preload("res://scripts/train_view.gd")
const WorldMapView = preload("res://scripts/world_map_view.gd")
const Weather = preload("res://scripts/weather.gd")
const CarriageGrid = preload("res://scripts/carriage_grid.gd")
const Development = preload("res://scripts/city_development.gd")
var development_city = Development.CAPITAL
const CityEconomy = preload("res://scripts/city_economy.gd")
var plan_city = ""
var plan_id = -1
var plan_location = "train"
var economy_city = Development.CAPITAL
var order_filter = "all"
var rule_item = "steel"
var stock_item = "structure"
var stock_target = 5
var stock_location = "train"
var logistics_source = ""
var logistics_target = ""
var logistics_item = "steel"
var logistics_qty = 5
var logistics_source_kind = "market"
var logistics_target_kind = "market"
var logistics_max_buy = 12
var logistics_min_sell = 8
var network_item = "steel"
var infrastructure_city = Development.CAPITAL
var depot_item = "steel"
const INDUSTRY_NAMES = {"general": "通用工厂", "metal": "金属工业", "electronics": "电子工业", "energy": "能源工业", "chemical": "化学工业", "survival": "生存工业"}
const BG = Color("#101920")
const PANEL = Color("#1a252e")
const CARD = Color("#222f38")
const STROKE = Color("#35454e")
const TEXT = Color("#e1e8e9")
const MUTED = Color("#9eafb5")
const ACCENT = Color("#e7b86e")
const GOLD = Color("#e9b572")
const BAD = Color("#ec9491")

var game = RunState.new()
var selected_font: Font
var train
var center_content: VBoxContainer
var footer: Label
var scrolls: Array[ScrollContainer] = []
var selected_car_uid: int = -1
var selected_module_uid: int = -1
var center_mode = "map"
var selected_base_city = "start"
var selected_base_uid = -1
var selected_base_build = "material"
var base_group = 0
var map_preview = 0
var selected_station_id = "start"
var rail_goal = ""
var left_mode = "station"
var module_build_id = "material"
var carriage_build_id = "standard"
var inventory_kind = 1
var market_kind = 0
const RESOURCE_GROUPS = ["金属工业", "电子工业", "能源工业", "化学工业", "生存工业"]
const RESOURCE_IDS = [Data.INDUSTRIES["metal"], Data.INDUSTRIES["electronics"], Data.INDUSTRIES["energy"], Data.INDUSTRIES["chemical"], Data.INDUSTRIES["survival"]]

func _ready():
	build_theme()
	build_ui()
	game.start()
	selected_station_id = game.station.id
	refresh()

func box_style(color: Color, border: Color, radius: int = 7, margin: int = 9) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s

func build_theme():
	var t = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC", "Noto Sans", "Arial"])
	font.font_weight = 400
	selected_font = font
	t.default_font = font
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("#697984"))
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("panel", "PanelContainer", box_style(PANEL, STROKE, 9, 10))
	t.set_stylebox("normal", "Button", box_style(Color("#303438"), Color("#88724e"), 5, 6))
	t.set_stylebox("hover", "Button", box_style(Color("#493f33"), ACCENT, 5, 6))
	t.set_stylebox("pressed", "Button", box_style(Color("#4d3926"), ACCENT, 5, 6))
	t.set_stylebox("disabled", "Button", box_style(Color("#222d33"), Color("#34434b"), 5, 6))
	t.set_stylebox("focus", "Button", box_style(Color(0, 0, 0, 0), ACCENT, 5, 1))
	t.set_stylebox("normal", "OptionButton", box_style(Color("#293b44"), STROKE, 5, 6))
	t.set_stylebox("hover", "OptionButton", box_style(Color("#3a5058"), ACCENT, 5, 6))
	t.set_stylebox("pressed", "OptionButton", box_style(Color("#4d3926"), ACCENT, 5, 6))
	t.set_stylebox("disabled", "OptionButton", box_style(Color("#202d33"), STROKE, 5, 6))
	t.set_stylebox("focus", "OptionButton", box_style(Color(0, 0, 0, 0), ACCENT, 5, 1))
	t.set_stylebox("panel", "PopupMenu", box_style(PANEL, STROKE, 4, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("hover", "PopupMenu", box_style(Color("#35515b"), Color("#35515b"), 2, 2))
	t.set_constant("separation", "VBoxContainer", 7)
	t.set_constant("separation", "HBoxContainer", 7)
	t.set_color("font_color", "RichTextLabel", TEXT)
	theme = t

func label(parent: Node, value: String, font_size: int = 16, color: Color = TEXT, wrap: bool = true) -> Label:
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func hbox(parent: Node, gap: int = 7) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	parent.add_child(h)
	return h

func vbox(parent: Node, gap: int = 7) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v

func spacer(parent: Node):
	var empty = Control.new()
	empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(empty)

func button(parent: Node, value: String, method: String, args: Array = [], enabled: bool = true, strong: bool = false) -> Button:
	var b = Button.new()
	b.text = value
	b.disabled = not enabled
	b.custom_minimum_size.y = 35
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 15)
	if strong and enabled:
		b.add_theme_stylebox_override("normal", box_style(Color("#564127"), ACCENT, 5, 6))
		b.add_theme_color_override("font_color", Color("#fff0cd"))
	b.pressed.connect(Callable(self, "action").bind(method, args))
	parent.add_child(b)
	return b

func card(parent: Node, color: Color = STROKE) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box_style(CARD, color, 6, 8))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return vbox(panel, 5)

func section(parent: Node, title_text: String):
	label(parent, title_text, 18, ACCENT)

func separator(parent: Node):
	var line = HSeparator.new()
	parent.add_child(line)

const TRAIN_PAGES = ["train", "module", "car", "upgrade", "build", "energy", "dispatch", "stock"]
const PAGE_TITLES = {
	"train": "列车剖面", "module": "车厢管理", "car": "新增车厢", "upgrade": "车厢升级",
	"build": "制造模块", "energy": "引擎配电", "dispatch": "生产管理", "stock": "备货计划",
	"local": "站点与路线", "market": "城邦市场", "orders": "工业合同", "plan": "生产计划",
	"node": "站点详情", "city_orders": "本站合同", "city_market": "市场行情", "guide": "首次经营", "menu": "更多功能", "base": "地下据点",
	"logistics": "物流运输", "network": "区域贸易", "development": "城邦发展", "research": "科研",
	"economy": "产业需求", "infrastructure": "铁路建设", "survival": "民生", "log": "经营日志"
}
var drawer: PanelContainer
var drawer_title: Label
var map_view
var layers: OptionButton
var follow_control: CheckButton
var toolbar: HBoxContainer
var map_tools: HBoxContainer
var last_page = ""

func build_ui():
	var bg = ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var root = vbox(margin, 10)
	toolbar = hbox(root, 8)
	var body = hbox(root, 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var atlas = vbox(body, 6)
	atlas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_tools = hbox(atlas)
	map_view = WorldMapView.new()
	map_view.name = "RailMap"
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.node_selected.connect(Callable(self, "select_map_node"), CONNECT_DEFERRED)
	atlas.add_child(map_view)
	var legend = hbox(atlas, 8)
	layers = OptionButton.new()
	for title in WorldMapView.LAYERS:
		layers.add_item(title)
	layers.item_selected.connect(func(i): action("map_layer", [i]))
	legend.add_child(layers)
	button(legend, "全图", "reset_camera")
	button(legend, "定位列车", "locate_train")
	follow_control = CheckButton.new()
	follow_control.text = "跟随"
	follow_control.toggled.connect(map_view.set_follow)
	map_view.follow_changed.connect(follow_control.set_pressed_no_signal)
	legend.add_child(follow_control)
	spacer(legend)
	button(legend, "图例", "center_mode", ["legend"])
	drawer = PanelContainer.new()
	drawer.name = "SidePanel"
	body.add_child(drawer)
	var stack = vbox(drawer)
	var row = hbox(stack)
	drawer_title = label(row, "", 19, ACCENT)
	button(row, "关闭  ×", "center_mode", ["map"])
	train = TrainView.new()
	train.custom_minimum_size.y = 360
	train.picked.connect(func(uid):
		if uid == -1:
			action("center_mode", ["energy"])
		else:
			center_mode = "module"
			selected_module_uid = -1
			select_car(uid)
	, CONNECT_DEFERRED)
	train.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(train)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	scrolls.append(scroll)
	center_content = vbox(scroll, 8)
	center_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bottom = hbox(root, 10)
	footer = label(bottom, "", 14, MUTED, false)
	footer.clip_text = true
	footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button(bottom, "日志", "center_mode", ["log"])

func _unhandled_input(event: InputEvent):
	if event.is_action_pressed("ui_cancel") and drawer.visible:
		action("center_mode", ["map"])
		get_viewport().set_input_as_handled()

func render_shell():
	clear_content(toolbar)
	clear_content(map_tools)
	var home = button(toolbar, "列车工厂  /  地图", "center_mode", ["map"], true, center_mode == "map")
	home.add_theme_font_size_override("font_size", 19)
	for pair in [["列车", "train"], ["站点", "local"], ["市场", "market"], ["合同", "orders"], ["更多", "menu"]]:
		var active = center_mode in TRAIN_PAGES if pair[1] == "train" else center_mode == pair[1]
		button(toolbar, pair[0], "center_mode", ["map" if center_mode == pair[1] else pair[1]], true, active)
	spacer(toolbar)
	var weather = game.current_weather()
	var status = label(toolbar, "%d C    时钟 %d    %s %d°C" % [game.credits, game.clock, weather.name, weather.outside], 15, GOLD if weather.phase == Weather.WARNING else TEXT, false)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if game.phase != "ended":
		button(toolbar, "引导" if game.guide.get("hidden", false) else "首次经营", "center_mode", ["map" if center_mode == "guide" else "guide"], true, center_mode == "guide")
	button(toolbar, "保存", "save_campaign", [], game.phase == "station")

	var location = "停靠  " + game.station.name
	if game.phase == "travel":
		location = "驶向  %s  ·  剩 %d 回合" % [game.destination.name, game.remaining]
	elif game.phase == "ended":
		location = "经营结束"
	var place = label(map_tools, location, 16, GOLD, false)
	place.clip_text = true
	if game.phase == "travel":
		button(map_tools, "推进 1 回合", "step")
		button(map_tools, "到站", "run_to_station", [], true, true)
	elif game.phase == "station":
		button(map_tools, "路线", "left_mode", ["routes"])
	button(map_tools, "−", "map_preview", [-1], map_preview > 0)
	label(map_tools, "实时" if map_preview == 0 else "预报 +%d 回合" % map_preview, 14, ACCENT, false)
	button(map_tools, "+", "map_preview", [1], map_preview < 8)
	layers.select(map_view.layer)
	map_view.setup(game, map_preview, selected_station_id, selected_font)
	drawer.visible = center_mode != "map"
	drawer.custom_minimum_size.x = 440 if center_mode in ["node", "local", "guide", "menu", "legend", "log"] else 650
	drawer_title.text = "经营结算" if game.phase == "ended" and center_mode == "market" else PAGE_TITLES.get(center_mode, "地图图例")
	train.visible = center_mode == "train"
	map_view.get_parent().visible = not train.visible
	drawer.size_flags_horizontal = Control.SIZE_EXPAND_FILL if train.visible else Control.SIZE_FILL
	if train.visible:
		train.custom_minimum_size.y = clampf(size.y * 0.47, 240, 480)
		train.inspect_cars(game, selected_car_uid)
	if center_mode == "map":
		return
	if center_mode in TRAIN_PAGES:
		var tabs = hbox(center_content)
		for tab in [["剖面", "train"], ["车厢", "module"], ["生产", "dispatch"], ["备货", "stock"], ["配电", "energy"]]:
			button(tabs, tab[0], "center_mode", [tab[1]], true, tab[1] == center_mode)
	match center_mode:
		"train":
			var controls = hbox(center_content)
			for option in [["−", -1], ["适配全列", 0], ["+", 1]]:
				button(controls, option[0], "train_zoom", [option[1]])
			label(controls, "拖动平移 · 滚轮缩放 · 点击车厢管理设备或升级", 14, MUTED)
			label(center_content, "状态灯预报下一生产回合，停站时按首条安全路线估算。货箱反映全列共享库存。", 14, GOLD)
			label(center_content, "乘员健康 %d%%    蓄电 %d/%d    车厢 %d/%d" % [game.crew_health, game.stock("power"), game.power_capacity(), game.cars.size(), RunState.MAX_CARS], 16, GOLD)
			render_inventory()
			render_industry_summary(center_content)
			render_goal(center_content)
		"local": render_left()
		"market": render_right()
		"guide": render_guide()
		"node": render_station_details()
		"log":
			for entry in game.log:
				label(center_content, entry, 14, TEXT)
		"city_orders":
			var city = game.world_stations[selected_station_id]
			button(center_content, "返回 " + city.name, "center_mode", ["node"])
			for order in city.contracts:
				render_contract_card(center_content, city, order, false)
			if city.contracts.is_empty():
				label(center_content, "暂无采购合同。", 15, MUTED)
		"city_market":
			var city = game.world_stations[selected_station_id]
			button(center_content, "返回 " + city.name, "center_mode", ["node"])
			label(center_content, "远程行情 · 首件报价，交易需停靠。价差与上次离站时比较。", 14, GOLD)
			var old = city.get("departure_snapshot", {}).get("quotes", {})
			for item in Data.ITEMS:
				if item == "power":
					continue
				var qty = game.market_available(city.id, item)
				var price = game.market_quote(city.id, item, 1, true)
				var change = " (%+d)" % (price - old[item]) if old.has(item) and qty > 0 else ""
				var offer = "买入 %dC%s ×%d" % [price, change, qty] if qty > 0 else "暂无货源"
				label(center_content, "%s · %s · 卖出 %dC" % [Data.item_name(item), offer, game.market_quote(city.id, item, 1, false)], 14, ACCENT if item in city.demand else TEXT)
		"legend":
			label(center_content, "滚轮缩放，按住左键拖动，双击聚焦城邦。全图恢复视野，跟随开启后镜头随列车移动。", 15)
			label(center_content, "下方选择图层。天气图中琥珀色为预警、红色为禁区、蓝色为解冻。贸易图显示一项需求与本地货源首件报价，括号内为较上次离站的价差。", 14, GOLD)
			label(center_content, "点击站点查看详情和安全路线。橙色列车表示当前位置，金色站点表示自有据点，站点上方的金色短线表示已完成的援建阶段。", 15)
			label(center_content, "青色为规划路线，橙色为受损铁路，红色为危险或封锁路段。预警区应及时撤离，冰雨禁区不可进入，解冻区采集需破冰。", 15)
			label(center_content, "地图上方的加减号只改变天气预报。发车始终按当前时钟结算。", 14, GOLD)
		"menu":
			for tab in [["区域贸易", "network"], ["物流运输", "logistics"], ["民生总览", "survival"], ["首府科研", "research"]]:
				button(center_content, tab[0], "center_mode", [tab[1]])
			button(center_content, "城邦发展", "open_development", [selected_station_id])
			button(center_content, "铁路与车站建设", "open_infrastructure", [selected_station_id])
			button(center_content, "地下据点", "open_base", [game.station.id])
			separator(center_content)
			button(center_content, "读取存档", "load_campaign", [], FileAccess.file_exists(RunState.SAVE_PATH))
			button(center_content, "新经营", "start")
		_: render_center()

func clear_content(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func action(method: String, args: Array):
	var before = game.phase
	if method == "train_zoom":
		train.zoom_at(args[0], train.size.x / 2)
		return
	if method == "map_layer":
		map_view.layer = int(args[0])
		if map_view.layer != 1:
			map_preview = 0
		refresh()
		return
	if method == "reset_camera":
		map_view.reset_camera()
		return
	if method == "locate_train":
		map_view.set_follow(true)
		map_view.set_follow(false)
		return
	if method == "guide_toggle":
		game.guide["hidden"] = not game.guide.get("hidden", false)
		center_mode = "map" if game.guide.hidden else "guide"
		refresh(true)
		return
	if method == "guide_upgrade":
		selected_car_uid = game.cars[0].uid
		selected_module_uid = -1
		center_mode = "upgrade"
		refresh(true)
		return
	if method == "open_economy":
		economy_city = str(args[0])
		center_mode = "economy"
		refresh(true)
		return
	if method == "order_filter":
		order_filter = str(args[0])
		refresh(true)
		return
	if method == "rule_item":
		rule_item = args[0]
		refresh()
		return
	if method == "stock_select":
		match str(args[0]):
			"item": stock_item = str(args[1])
			"location": stock_location = str(args[1])
			"qty": stock_target = clampi(stock_target + int(args[1]), 1, 30)
		refresh()
		return
	if method == "open_development":
		development_city = str(args[0])
		center_mode = "development"
		refresh(true)
		return
	if method == "open_infrastructure":
		infrastructure_city = str(args[0])
		center_mode = "infrastructure"
		refresh(true)
		return
	if method == "depot_item":
		depot_item = str(args[0])
		refresh()
		return
	if method == "network_item":
		network_item = str(args[0])
		refresh()
		return
	if method == "market_route":
		logistics_source = str(args[0])
		logistics_target = str(args[1])
		logistics_item = str(args[2])
		logistics_qty = int(args[3])
		logistics_source_kind = "market"
		logistics_target_kind = "market"
		logistics_max_buy = int(args[4])
		logistics_min_sell = int(args[5])
		center_mode = "logistics"
		refresh(true)
		return
	if method == "logistics_select":
		match str(args[0]):
			"source": logistics_source = str(args[1])
			"target": logistics_target = str(args[1])
			"item": logistics_item = str(args[1])
			"qty": logistics_qty = int(args[1])
			"source_kind": logistics_source_kind = str(args[1])
			"target_kind": logistics_target_kind = str(args[1])
			"max_buy": logistics_max_buy = clampi(logistics_max_buy + int(args[1]), 1, 100)
			"min_sell": logistics_min_sell = clampi(logistics_min_sell + int(args[1]), 1, 100)
		refresh()
		return
	if method == "logistics_prefill":
		logistics_source_kind = "base"
		logistics_target_kind = "base"
		logistics_source = str(args[0])
		logistics_target = str(args[1])
		logistics_item = str(args[2])
		logistics_qty = clampi(int(args[3]), 1, 30)
		center_mode = "logistics"
		refresh(true)
		return
	if method == "open_plan":
		plan_city = str(args[0])
		plan_id = int(args[1])
		plan_location = "train"
		center_mode = "plan"
		refresh(true)
		return
	if method == "plan_location":
		plan_location = str(args[0])
		refresh()
		return
	if method == "select_car":
		select_car(int(args[0]))
		return
	if method == "select_module":
		select_module(int(args[0]))
		return
	if method == "left_mode":
		center_mode = "local"
		left_mode = str(args[0])
		refresh(true)
		return
	if method == "center_mode":
		center_mode = str(args[0])
		if center_mode == "guide":
			game.guide.hidden = false
		if center_mode == "local":
			left_mode = "station"
		if center_mode == "map" and game.phase == "station":
			selected_station_id = rail_goal if not rail_goal.is_empty() else game.station.id
		refresh(true)
		return
	if method == "show_icebreaker":
		module_build_id = "icebreaker"
		center_mode = "build"
		refresh()
		return
	if method == "open_base":
		selected_base_city = str(args[0])
		selected_base_uid = -1
		center_mode = "base"
		refresh(true)
		return
	if method == "focus_city":
		selected_station_id = str(args[0])
		center_mode = "node"
		refresh(true)
		return
	if method == "base_select":
		selected_base_uid = int(args[0])
		refresh()
		return
	if method == "base_group":
		base_group = int(args[0])
		refresh()
		return
	if method == "map_preview":
		map_view.layer = 1
		map_preview = clampi(map_preview + int(args[0]), 0, 8)
		refresh()
		return
	if method == "map_node":
		select_map_node(str(args[0]))
		return
	if method == "deselect_module":
		selected_module_uid = -1
		refresh()
		return
	var result = game.callv(method, args)
	if method == "start" or (method == "load_campaign" and result):
		map_view.reset_run()
		train.update_train(game, "", selected_font, true)
		selected_car_uid = -1
		selected_module_uid = -1
		center_mode = "map"
		map_preview = 0
		rail_goal = ""
		selected_station_id = game.station["id"]
		development_city = game.station["id"]
		economy_city = game.station["id"]
		infrastructure_city = game.station["id"]
		stock_location = "train"
		order_filter = "all"
		selected_base_city = game.station["id"]
		selected_base_uid = -1
		left_mode = "station"
		logistics_source = ""
		logistics_target = ""
		logistics_source_kind = "market"
		logistics_target_kind = "market"
		module_build_id = "material"
		carriage_build_id = "standard"
	elif method == "arrange_module" and result:
		selected_module_uid = args[0]
		selected_car_uid = args[1]
		center_mode = "module"
	elif method == "buy_outpost" and result:
		selected_base_city = game.station["id"]
		selected_base_uid = -1
		center_mode = "base"
	elif method == "build_outpost_module" and int(result) > 0:
		selected_base_uid = int(result)
		center_mode = "base"
	elif method == "build_module" and int(result) > 0:
		selected_module_uid = int(result)
		center_mode = "module"
	elif method == "build_car" and int(result) > 0:
		selected_car_uid = int(result)
		if game.modules.has(selected_module_uid) and game.modules[selected_module_uid]["car_uid"] != -1:
			selected_module_uid = -1
		center_mode = "module"
	if method == "follow_rail_plan" and result:
		rail_goal = str(args[0])
		selected_station_id = rail_goal
	if before != "travel" and game.phase == "travel":
		if method == "depart":
			rail_goal = ""
		selected_station_id = game.destination["id"]
		map_preview = 0
		if center_mode != "guide":
			center_mode = "map"
	if before == "travel" and game.phase == "station":
		if rail_goal == game.station["id"]:
			rail_goal = ""
		selected_station_id = rail_goal if not rail_goal.is_empty() else game.station["id"]
		left_mode = "station"
		if center_mode == "local":
			center_mode = "map"
	if game.phase == "ended":
		center_mode = "market"
	refresh(before != game.phase or method in ["start", "load_campaign", "fulfill", "buy_outpost", "build_module", "build_car", "uninstall_module"])

func select_car(uid: int):
	if game.car_index(uid) < 0:
		return
	selected_car_uid = uid
	if game.modules.has(selected_module_uid) and game.modules[selected_module_uid]["car_uid"] not in [-1, uid]:
		selected_module_uid = -1
	if selected_module_uid == -1:
		var installed = game.modules_in_car(uid)
		if not installed.is_empty():
			selected_module_uid = int(installed[0]["uid"])
	refresh()

func select_module(uid: int):
	if not game.modules.has(uid):
		return
	selected_module_uid = uid
	var car_uid = int(game.modules[uid]["car_uid"])
	if car_uid != -1:
		selected_car_uid = car_uid
	center_mode = "module"
	refresh()

func place_selected(uid: int, car_uid: int, pos: Vector2i):
	if game.place_module(uid, car_uid, pos):
		selected_module_uid = uid
		selected_car_uid = car_uid
		center_mode = "module"
	refresh()

func recipe_changed(recipe_index: int, uid: int):
	game.set_recipe(uid, recipe_index)
	refresh()

func material_mode_changed(selection: int, uid: int):
	game.set_material_mode(uid, selection - 1)
	refresh()

func car_changed(index: int):
	if index >= 0 and index < game.cars.size():
		select_car(game.cars[index]["uid"])

func build_choice_changed(index: int, ids: Array, kind: String):
	if index < 0 or index >= ids.size():
		return
	if kind == "module":
		module_build_id = str(ids[index])
	else:
		carriage_build_id = str(ids[index])
	refresh()

func stored_drag(_at_position: Vector2, uid: int, source: Control) -> Variant:
	if game.phase != "station" or not game.modules.has(uid) or game.modules[uid]["car_uid"] != -1:
		return null
	var preview = Label.new()
	preview.text = Data.MODULES[game.modules[uid]["id"]]["name"] + " #" + str(uid)
	preview.modulate = Color("#ffe1a3")
	source.set_drag_preview(preview)
	return {"module_uid": uid, "offset": Vector2i.ZERO}

func reject_storage_drop(_at_position: Vector2, _data: Variant) -> bool:
	return false

func ignore_storage_drop(_at_position: Vector2, _data: Variant):
	pass

func refresh(reset_scroll: bool = false):
	if game.car_index(selected_car_uid) < 0 and not game.cars.is_empty():
		selected_car_uid = game.cars[0]["uid"]
		var installed = game.modules_in_car(selected_car_uid)
		if not installed.is_empty():
			selected_module_uid = int(installed[0]["uid"])
	if not game.modules.has(selected_module_uid):
		selected_module_uid = -1
	reset_scroll = reset_scroll or last_page != center_mode
	last_page = center_mode
	var old_scroll: Array = []
	for s in scrolls:
		old_scroll.append(0 if reset_scroll else s.scroll_vertical)
	clear_content(center_content)
	var scene_title = "停靠：%s · %s" % [game.station.get("name", ""), game.station.get("kind", "")]
	if game.phase == "travel":
		scene_title = "驶向 %s  |  %d/%d 行驶回合" % [game.destination["name"], game.distance - game.remaining, game.distance]
	elif game.phase == "ended":
		scene_title = game.last_order + "  /  " + game.end_reason
	train.update_train(game, scene_title, selected_font)
	render_shell()
	footer.text = game.log[0] if not game.log.is_empty() else ""
	call_deferred("restore_scrolls", old_scroll)

func restore_scrolls(values: Array):
	for i in range(mini(values.size(), scrolls.size())):
		scrolls[i].scroll_vertical = int(values[i])

func group_picker(parent: Node, selected: int, market: bool):
	var picker = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for title in RESOURCE_GROUPS:
		picker.add_item(title)
	picker.select(selected)
	picker.item_selected.connect(Callable(self, "resource_group_changed").bind(market))
	parent.add_child(picker)

func resource_group_changed(index: int, market: bool):
	if index < 0 or index >= RESOURCE_GROUPS.size():
		return
	if market:
		market_kind = index
	else:
		inventory_kind = index
	refresh()

func render_goal(parent: Node):
	var goal = card(parent, GOLD)
	label(goal, "铁路工业集团 · " + game.stage_name(), 17, GOLD)
	label(goal, "已行驶 %d 航段 · 已完成 %d 单 · 声望 %d" % [game.legs, game.trade_delivered, game.rep], 13, MUTED)
	var developed = 0
	for city in game.world_stations.values():
		developed += int(city["development"]) - 1
	label(goal, "城邦发展里程碑 %d / %d" % [developed, game.world_stations.size() * 3], 14, GOLD)
	button(goal, "城邦发展网络", "open_development", [game.station["id"]])
	label(goal, "资产：%d 节车厢 / %d 个地下据点" % [game.cars.size(), game.outposts.size()], 16, ACCENT)
	for id in game.outposts:
		var base = game.outposts[id]
		var line = hbox(goal)
		label(line, "%s · 累计生产 %d 次" % [game.world_stations[id]["name"], base.total_jobs], 13, TEXT)
		button(line, "管理", "open_base", [id])
	label(goal, "开放经营：无固定终点或航段期限。冰雨覆灭仍会终止经营，可读取安全站点存档。", 13, MUTED)

func render_weather(parent: Node):
	var weather = game.current_weather()
	var next = game.next_weather()
	var box = card(parent, BAD if weather["fatal"] else (GOLD if weather["phase"] == Weather.WARNING else ACCENT))
	label(box, "冻雨气象 · 时钟 %d" % game.clock, 17, ACCENT)
	label(box, "%s  %d°C  →  %s %d°C" % [weather["name"], weather["outside"], next["name"], next["outside"]], 14, GOLD)
	label(box, "乘员 %d%% · 冰雨禁区不可穿越，供暖无法抵御冰雨" % game.crew_health, 13, MUTED)
	if weather["phase"] == Weather.WARNING:
		label(box, "冰雨预计 %d 回合后抵达当前位置！立即规划撤离。" % weather["eta"], 16, BAD)
	elif weather["thaw"]:
		label(box, "解冻中：可停靠交易，采集需安装破冰采掘机。", 14, ACCENT)
	if not game.last_tick.is_empty():
		label(box, "上回合：发电 +%d / 供暖 -%d / 工业 -%d" % [game.last_tick["generated"], game.last_tick["heated"], game.last_tick["industry"]], 12, MUTED)
	if game.phase == "station":
		var row = hbox(box, 4)
		var next_danger = bool(next["fatal"])
		button(row, "等待（致命）" if next_danger else "等待1回合", "wait_station")
		if next_danger:
			label(box, "下一回合冰雨将覆盖本站，若不撤离则经营结束！", 14, BAD)
		elif game.has_safe_route() and not game.has_safe_route(game.clock + 1):
			label(box, "当前仍有安全路线，但再停留一回合后将全部封死。", 14, BAD)
		if weather["phase"] == Weather.WARNING:
			button(box, "查看撤离线路", "left_mode", ["routes"], true, true)
	else:
		label(box, "剩余行程牵引耗能 %d · 引擎直接供给" % game.remaining_traction(), 12, GOLD)

func render_left():
	if game.phase == "station":
		var tabs = hbox(center_content, 4)
		for tab in [["station", "采集"], ["routes", "路线"], ["goal", "资产"], ["inventory", "库存"]]:
			var control = button(tabs, tab[1], "left_mode", [tab[0]], true, left_mode == tab[0])
			control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if game.phase != "ended":
		render_weather(center_content)
	if game.phase == "ended":
		var summary = card(center_content, GOLD)
		label(summary, game.last_order, 23, GOLD)
		label(summary, game.end_reason, 16)
		label(summary, "探索航段：%d  /  最终声望：%d" % [game.legs, game.rep], 15, MUTED)
		button(summary, "开始新经营", "start", [], true, true)
	elif game.phase == "travel":
		var travel = card(center_content, ACCENT)
		label(travel, game.destination["name"], 22)
		label(travel, "剩余 %d / %d 回合 · 沿安全铁路行驶" % [game.remaining, game.distance], 15, GOLD)
		var bar = ProgressBar.new()
		bar.max_value = game.distance
		bar.value = game.distance - game.remaining
		bar.show_percentage = false
		bar.custom_minimum_size.y = 13
		travel.add_child(bar)
		label(travel, "永动引擎优先供给牵引及供暖，余量用于工业或储电。低温降低产能。", 14, MUTED)
		button(travel, "引擎配电", "center_mode", ["energy"])
		button(travel, "推进 1 回合", "step", [], true, true)
		button(travel, "连续行驶至下一站", "run_to_station", [], true)
		var order = game.destination["order"]
		if not game.active_order(game.destination):
			label(travel, "目的地无待交付订单", 15, MUTED)
		else:
			label(travel, "目的地订单：%s ×%d" % [Data.item_name(order["item"]), CityEconomy.outstanding(order)], 16, ACCENT)
			label(travel, "持有 %d · 奖励 %dC · 剩余 %d 回合" % [game.stock(order["item"]), CityEconomy.unpaid(order), order["deadline"] - game.clock], 14, MUTED)
		render_goal(center_content)
		render_inventory()
	else:
		match left_mode:
			"routes":
				render_routes()
			"goal":
				render_goal(center_content)
				button(center_content, "查看全图订单", "center_mode", ["orders"])
			"inventory":
				render_inventory()
			_:
				render_station()

func render_station():
	var st = card(center_content)
	label(st, game.station["name"], 21)
	var skyline = preload("res://scripts/city_view.gd").new()
	skyline.setup(game.station)
	skyline.custom_minimum_size.y = 98
	st.add_child(skyline)
	label(st, game.station["kind"] + " · " + str(game.station.get("faction", "铁路联盟")) + "\n" + game.station["desc"], 14, MUTED)
	label(st, "%s · 人口%d · 发展等级%d" % [game.station["city_type"], game.station["population"], game.station["development"]], 14, ACCENT)
	if game.station.has("departure_snapshot"):
		label(st, game.city_changes(game.station), 13, GOLD)
	button(st, "查看城邦发展", "open_development", [game.station["id"]], true, true)
	label(st, "民生：%s · 健康%d · 稳定度%d · 居住%d/%d" % [Survival.status(game.station), game.station["survival"]["health"], game.station["survival"]["stability"], game.station["population"], Survival.housing(game.station)], 13, BAD if Survival.status(game.station) != "稳定" else ACCENT)
	button(st, "人口、民生与产业需求", "open_economy", [game.station["id"]])
	button(st, "铁路与车站建设", "open_infrastructure", [game.station["id"]])
	if game.station["id"] == Development.CAPITAL:
		button(st, "联邦首府科研中心", "center_mode", ["research"])
	button(st, "管理本城据点" if game.outposts.has(game.station["id"]) else "查看地下工业用地", "open_base", [game.station["id"]], true, true)
	label(st, "剩余采集 %d 次 · 当前作业最多 %d 件" % [game.gather_left, mini(game.gather_rate(), game.cargo_free())], 15, GOLD)
	var climate = game.current_weather()
	var will_die = game.next_weather()["fatal"]
	if climate["thaw"]:
		if not game.has_icebreaker():
			label(st, "资源冻结 · 需要建造并安装破冰采掘机（基础蓝图已解锁）。", 14, GOLD)
			button(st, "制造破冰采掘机", "show_icebreaker")
		elif game.stock("power") < 2:
			label(st, "破冰需要2电力，请先补给。", 14, GOLD)
		else:
			label(st, "破冰采集：每次2电力，最多2件物资，推进1回合。", 13, ACCENT)
	else:
		label(st, "采集推进1回合；务必预留撤离窗口。", 12, MUTED)
	if will_die:
		label(st, "当前不可继续安全采集：下一回合冰雨将覆盖本站！", 14, BAD)
	if game.phase == "station":
		button(st, "延长停靠 +1 次 · 6C (%d/2)" % game.extra_gather, "extend_stop", [], game.extra_gather < 2 and game.credits >= 6)
	for id in game.station["deposits"]:
		var row = hbox(st)
		var details = vbox(row, 0)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(details, "%s ×%d" % [Data.item_name(id), game.station["deposits"][id]], 15)
		button(row, "致命" if will_die else ("破冰" if climate["thaw"] else "采集"), "collect", [id], game.can_collect(id) and not will_die)

	button(center_content, "查看前方路线", "left_mode", ["routes"], true, true)

func render_routes():
	section(center_content, "前方路线 · " + EngineCore.MODES[game.engine_mode]["name"])
	button(center_content, "切换牵引模式", "center_mode", ["energy"])
	button(center_content, "铁路维修与升级", "open_infrastructure", [game.station["id"]])
	if game.visited.size() > 1:
		var previous = game.visited[game.visited.size() - 2]
		label(center_content, "%s → %s → ?" % [previous, game.station["name"]], 12, MUTED)
	for i in range(game.routes.size()):
		var route = game.routes[i]
		var target = route["station"]
		var route_card = card(center_content, STROKE)
		label(route_card, "%s · %s" % [route["label"], target["name"]], 16)
		var track = game.track_profile(game.station["id"], target["id"])
		label(route_card, "%s · 完好度%d%%" % [Infra.TIERS[track["tier"]]["name"], track["condition"]], 13, ACCENT if int(track["condition"]) > 70 else GOLD)
		var order = target["order"]
		label(route_card, "无待交付订单" if not game.active_order(target) else "需求：%s ×%d · %dC · 剩%d回合" % [Data.item_name(order["item"]), CityEconomy.outstanding(order), CityEconomy.unpaid(order), order["deadline"] - game.clock], 14, ACCENT)
		var deposits: Array[String] = []
		for id in target["deposits"]:
			deposits.append(Data.item_name(id))
		label(route_card, "资源：%s\n行驶 %d 回合 · 牵引耗能 %d" % ["、".join(deposits), game.route_duration(i), game.route_cost(i)], 13, MUTED)
		var forecast = game.forecast_route(i)
		label(route_card, "安全通行 · 到站 %s · 最低 %d°C" % [forecast["arrival"], forecast["low"]] if forecast["safe"] else ("线路中断 · 需要复修" if forecast["closed"] else "封锁 · 第 %d 回合触及致命冰雨" % forecast["first_fatal"]), 13, ACCENT if forecast["safe"] else BAD)
		label(route_card, " → ".join(forecast["phases"]), 11, MUTED)
		if int(route.get("overhead", 0)) > 0:
			label(route_card, "长途绕行：启程额外消耗2电力，拥有更长生产窗口。", 12, GOLD)
		var enabled = game.can_depart(i)
		button(route_card, "驶向此站" if forecast["safe"] else ("线路中断" if forecast["closed"] else "冰雨封锁"), "depart", [i], enabled, true)

func render_inventory():
	section(center_content, "库存")
	var inventory_card = card(center_content)
	label(inventory_card, "货舱 %d/%d · 物流在途 %d" % [game.cargo_used(), game.cargo_capacity(), game.freight_onboard()], 14, BAD if game.cargo_free() == 0 else ACCENT)
	var usage = ProgressBar.new()
	usage.max_value = maxi(1, game.cargo_capacity())
	usage.value = game.cargo_used()
	usage.show_percentage = false
	usage.custom_minimum_size.y = 10
	inventory_card.add_child(usage)
	group_picker(inventory_card, inventory_kind, false)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 5)
	inventory_card.add_child(grid)
	for id in RESOURCE_IDS[inventory_kind]:
		var amount = game.stock(id)
		var item_color = TEXT if amount > 0 else MUTED
		if amount > 0 and Data.ADVANCED_GOODS.has(id):
			item_color = GOLD
		label(grid, "%s  %d" % [Data.item_name(id), amount], 14, item_color)

func select_map_node(id: String):
	if game.world.nodes.has(id):
		selected_station_id = id
		center_mode = "node"
		refresh(true)

func render_station_details():
	var box = card(center_content, ACCENT)
	var target = game.world_stations[selected_station_id]
	var weather = Weather.at(target, game.clock + map_preview)
	var safe_direct = false
	label(box, target["name"] + "  ·  " + target["city_type"], 18, GOLD)
	var shortcuts = hbox(box, 5)
	button(shortcuts, "市场", "center_mode", ["market" if game.phase == "station" and target.id == game.station.id else "city_market"])
	button(shortcuts, "合同", "center_mode", ["city_orders"])
	button(shortcuts, "资源", "map_layer", [2])
	button(shortcuts, "发展", "open_development", [target.id])
	if game.phase == "station":
		if selected_station_id == game.station["id"]:
			label(box, "列车当前停靠站", 14, GOLD)
		else:
			var direct = false
			for i in range(game.routes.size()):
				if game.routes[i]["station"]["id"] == selected_station_id:
					direct = true
					safe_direct = game.can_depart(i)
					var forecast = game.forecast_route(i)
					label(box, "现在出发：%d 回合 · %d 电力 · %s" % [game.route_duration(i), forecast["traction"], "安全" if forecast["safe"] else ("线路中断" if forecast["closed"] else "第%d回合进入致命区" % forecast["first_fatal"])], 14, ACCENT if forecast["safe"] else BAD)
					label(box, " → ".join(forecast["phases"]), 12, MUTED)
					button(box, "驶向此站（按当前时钟）" if forecast["safe"] else ("线路中断" if forecast["closed"] else "冰雨封锁"), "depart", [i], game.can_depart(i), true)
			if not direct:
				label(box, "非直连站点，需经中途铁路。", 13, MUTED)
	if game.phase == "station" and selected_station_id != game.station["id"] and not safe_direct:
		render_rail_plan(box, selected_station_id, true)

	label(box, "%s · %s专长" % [target["region_name"], Regions.NAMES_BY_INDUSTRY[target["specialty"]]], 14, ACCENT)
	label(box, "人口 %d/%d · 发展等级 %d · 财政 %dC" % [target["population"], Survival.housing(target), target["development"], target["treasury"]], 13, MUTED)
	label(box, "民生：%s · 健康%d · 稳定度%d" % [Survival.status(target), target["survival"]["health"], target["survival"]["stability"]], 13, BAD if Survival.status(target) != "稳定" else ACCENT)
	var products: Array[String] = []
	for id in target["products"]:
		products.append(Data.item_name(id))
	label(box, "特色产业 · " + " / ".join(products), 13, ACCENT)
	label(box, "时钟 %d：%s  %d°C" % [game.clock + map_preview, weather["name"], weather["outside"]], 14, ACCENT)
	var deposits: Array[String] = []
	for id in target["deposits"]:
		deposits.append("%s ×%d" % [Data.item_name(id), target["deposits"][id]])
	label(box, "剩余资源：" + "、".join(deposits), 13, MUTED)
	if weather["fatal"]:
		label(box, "禁区 · 冰雨或冰潮尚未解冻，无法进入！", 14, BAD)
	elif weather["phase"] == Weather.WARNING:
		label(box, "%d 回合后冰雨抵达此地" % weather["eta"], 14, GOLD)
	elif weather["thaw"]:
		label(box, "可进入 · 矿藏仍冻结，需要破冰采掘机", 14, ACCENT)
	var order = target["order"]
	label(box, "无待交付订单" if not game.active_order(target) else "订单：%s ×%d · %dC · 剩%d回合" % [Data.item_name(order["item"]), CityEconomy.outstanding(order), CityEconomy.unpaid(order), order["deadline"] - game.clock], 14, TEXT)
	if game.phase == "station" and selected_station_id == game.station.id:
		button(box, "采集与站点操作", "left_mode", ["station"])
	button(box, "铁路与车站建设", "open_infrastructure", [selected_station_id])
	var milestone = game.city_development(selected_station_id)
	label(box, "下一里程碑：" + str(milestone.get("name", "全部完成")), 14, GOLD)
	button(box, "查看产业需求", "open_economy", [selected_station_id])
	button(box, "查看地下据点" if game.outposts.has(selected_station_id) else "查看地下用地", "open_base", [selected_station_id])

func render_center():
	if center_mode == "survival":
		render_survival_overview()
		return
	if center_mode == "infrastructure":
		render_infrastructure()
		return
	if center_mode == "economy":
		render_economy()
		return
	if center_mode == "dispatch":
		render_dispatch()
		return
	if center_mode == "stock":
		render_stock_plan()
		return
	if center_mode == "energy":
		render_energy()
		return
	if center_mode == "development":
		render_development()
		return
	if center_mode == "network":
		render_network()
		return
	if center_mode == "logistics":
		render_logistics()
		return
	if center_mode == "plan":
		render_plan()
		return
	if center_mode == "orders":
		render_orders()
		return
	if center_mode == "base":
		render_outpost()
		return
	if center_mode == "research":
		render_research()
		return
	var crew_card = card(center_content)
	var top = hbox(crew_card)
	label(top, "工人：%d / %d  ·  车厢 %d / %d" % [game.allocated(), game.crew, game.cars.size(), RunState.MAX_CARS], 16)
	button(top, "招募 +1 · 30C", "hire", [], game.phase == "station" and game.credits >= 30 and game.crew < RunState.MAX_CREW)
	if game.cars.is_empty():
		return
	var car = game.car_for(selected_car_uid)
	if car.is_empty():
		return
	var spec = Data.CARRIAGES[car["id"]]
	var box = card(center_content, spec["color"])
	var title_row = hbox(box, 5)
	var selector = OptionButton.new()
	selector.fit_to_longest_item = false
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(game.cars.size()):
		var vehicle = game.cars[i]
		selector.add_item("%02d %s Lv.%d · %.0f°C" % [i + 1, Data.car_name(vehicle), Data.car_level(vehicle), vehicle["temp"]])
	selector.select(game.car_index(selected_car_uid))
	selector.item_selected.connect(Callable(self, "car_changed"))
	title_row.add_child(selector)
	var index = game.car_index(selected_car_uid)
	button(title_row, "前移", "move_car", [index, -1], game.phase == "station" and index > 0)
	button(title_row, "后移", "move_car", [index, 1], game.phase == "station" and index < game.cars.size() - 1)
	var dim: Vector2i = game.car_size(selected_car_uid)
	var temp = float(car["temp"])
	label(box, "本车 %.1f°C · %s" % [temp, "冻结停产" if temp < -20 else ("低温降效" if temp < 0 else "正常运行")], 16, BAD if temp < 0 else ACCENT)
	label(box, "俯视布局 · %s 格 | 已占用 %d / %d" % [Data.size_text(dim), game.occupied_cells(selected_car_uid), dim.x * dim.y], 14, MUTED)
	button(box, "车厢升级 · Lv.%d/4 · 本车仓储 %d" % [Data.car_level(car), Data.car_cargo(car)], "center_mode", ["upgrade"], true, center_mode == "upgrade")
	render_specialty(box, car.id, Data.car_level(car))
	if center_mode == "upgrade":
		render_car_route(box, car)
	var grid = CarriageGrid.new()
	grid.setup(game, selected_car_uid, selected_module_uid, selected_font)
	grid.module_selected.connect(Callable(self, "select_module"), CONNECT_DEFERRED)
	grid.placement_requested.connect(Callable(self, "place_selected"), CONNECT_DEFERRED)
	box.add_child(grid)
	if not game.last_tick.get("flows", {}).is_empty():
		label(box, "上回合生产灯 · 绿 完工 / 黄 部分完工 / 红 停工 / 灰 待机", 13, MUTED)
	var help = "点击模块查看详情；拖动或点空格移动。模块库设备可拖入或选中后点空格。"
	if game.phase != "station":
		help = "行驶中仅可查看模块、调整配方与工人。停站后才可改装。"
	elif game.modules.has(selected_module_uid) and game.modules[selected_module_uid]["car_uid"] == -1:
		help = "待安装：绿色预览表示可放置，红色表示冲突或越界。点击空格安装。"
	label(box, help, 13, GOLD if game.modules.has(selected_module_uid) and game.modules[selected_module_uid]["car_uid"] == -1 else MUTED)
	var tabs = hbox(center_content, 5)
	for tab in [["module", "模块详情"], ["build", "制造模块"], ["car", "新增车厢"]]:
		var b = button(tabs, tab[1], "center_mode", [tab[0]], true, center_mode == tab[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if center_mode == "build":
		render_module_construction()
	elif center_mode == "car":
		render_car_construction()
	else:
		render_module_details()
	render_storage()
	# Compact production order across the whole train, including other carriages.
	var queue = card(center_content)
	render_industry_summary(queue)
	button(queue, "全列生产管理", "center_mode", ["dispatch"], true, true)
	label(queue, "生产执行顺序", 16, ACCENT)
	label(queue, "引擎供给牵引后按配额供暖和生产；合同优先，其次备货，同优先级按车厢与布局顺序结算。", 13, MUTED)
	var order: Array = []
	for role_name in ["generator", "heater", "production", "insulation", "storage", "icebreaker"]:
		for uid in game.production_order():
			if game.role(uid) == role_name:
				order.append(uid)
	if order.is_empty():
		label(queue, "尚无已安装模块。", 14, GOLD)
	for n in range(order.size()):
		var uid = order[n]
		var module = game.modules[uid]
		var module_spec = Data.MODULES[module["id"]]
		var line = hbox(queue, 4)
		label(line, "%d. %02d车 · %s #%d" % [n + 1, game.car_index(module["car_uid"]) + 1, module_spec["tag"], uid], 13, module_spec["color"])
		var recipe = game.recipe_for(uid)
		label(line, "%s · %d人" % [recipe["name"], module["workers"]] if not recipe.is_empty() else module["last"], 13, MUTED)
		button(line, "查看", "select_module", [uid], true, uid == selected_module_uid)
		var flow = game.last_tick.get("flows", {}).get(uid, {})
		if not flow.is_empty():
			var summary = flow.status
			if flow.count > 0:
				summary = Data.amount_text(flow.inputs) + " → " + Data.amount_text(flow.outputs)
				if not flow.blocked.is_empty():
					summary += " · " + flow.blocked
			label(queue, "上回合 · " + summary, 13, ACCENT if flow.count > 0 else GOLD)

func render_industry_summary(parent: Node):
	var totals = {"inputs": {}, "outputs": {}}
	var jobs = 0
	var capacity = 0
	for flow in game.last_tick.get("flows", {}).values():
		if not flow.has("capacity") or flow.status.begins_with("停靠"):
			continue
		jobs += flow.count
		capacity += flow.capacity
		for kind in totals:
			for item in flow.get(kind, {}):
				totals[kind][item] = totals[kind].get(item, 0) + flow[kind][item]
	if capacity > 0:
		label(parent, "上回合全列 · %d / %d 批 · 产能利用率 %.0f%%" % [jobs, capacity, 100.0 * jobs / capacity], 16, ACCENT)
		if jobs > 0:
			label(parent, "总消耗  " + Data.amount_text(totals.inputs), 13, GOLD)
			label(parent, "总产出  " + Data.amount_text(totals.outputs), 13, ACCENT)

func render_energy():
	var panel = card(center_content, ACCENT)
	label(panel, "零号永动引擎", 22, GOLD)
	label(panel, "冰雨摧毁了地表电网，零号是唯一能够无限运转的能源核心。它无法复制，也无法无限提高瞬时输出。", 14, MUTED)
	label(panel, "额定输出 %d / 回合   ·   蓄电 %d/%d" % [game.engine_output(), game.stock("power"), game.power_capacity()], 18, ACCENT)
	var bar = ProgressBar.new()
	bar.max_value = game.power_capacity()
	bar.value = game.stock("power")
	panel.add_child(bar)
	label(panel, "牵引模式（仅停车时可切换）", 16)
	for id in EngineCore.MODES:
		var mode = EngineCore.MODES[id]
		var row = hbox(panel)
		button(row, ("● " if game.engine_mode == id else "") + mode["name"], "set_engine_mode", [id], game.phase == "station", game.engine_mode == id)
		label(row, "%.2f×速度 · 牵引 %d/回合" % [mode["speed"], EngineCore.traction(id, game.unlocked_techs)], 13, MUTED)
	if game.phase == "station":
		for i in range(game.routes.size()):
			var forecast = game.forecast_route(i)
			label(panel, "%s · %d回合 · %s" % [game.routes[i]["station"]["name"], game.route_duration(i), "安全" if forecast["safe"] else ("线路中断" if forecast["closed"] else "第%d回合触及冰雨" % forecast["first_fatal"])], 13, ACCENT if forecast["safe"] else BAD)
	var budget = card(center_content)
	label(budget, "功率分配", 17, GOLD)
	for entry in [["供暖上限", game.heat_budget, "adjust_heat_budget"], ["工业上限", game.industry_limit, "adjust_industry_limit"]]:
		var row = hbox(budget)
		label(row, "%s：%d" % [entry[0], entry[1]], 15)
		spacer(row)
		button(row, "−", entry[2], [-1], game.phase != "ended" and entry[1] > 0)
		button(row, "+", entry[2], [1], game.phase != "ended" and entry[1] < game.engine_output())
	var draw = int(game.travel_schedule[game.distance - game.remaining]["cost"]) if game.phase == "travel" else game.traction_draw()
	label(budget, "行驶时牵引 %d · 若供暖用满，工业最多 %d/回合；停靠时工业暂停。" % [draw, maxi(0, mini(game.industry_limit, game.engine_output() - draw - game.heat_budget))], 14, ACCENT)
	label(budget, "实际顺序：牵引 → 供暖 → 工业 → 蓄电。未用完的供暖配额可转给工业；超出储电容量的输出弃用，蓄电不能突破引擎配电功率。", 13, MUTED)
	if not game.last_tick.is_empty():
		var last = game.last_tick
		label(budget, "上一回合：牵引%d / 供暖%d / 工业%d / 蓄电变化%+d / 弃用%d" % [last["traction"], last["heated"], last["industry"], last["buffer_delta"], last["wasted"]], 14, ACCENT)
	button(center_content, "首府引擎技术研发", "center_mode", ["research"])
	if game.phase == "station":
		button(center_content, "返回路线选择", "left_mode", ["routes"])

func render_layout_tools(box: Control, uid: int):
	var m = game.modules[uid]
	var source = m["car_uid"]
	if source != -1:
		var row = hbox(box, 4)
		label(row, "微调 (%d,%d)" % [m["pos"].x + 1, m["pos"].y + 1], 13, MUTED)
		for step in [["左", Vector2i.LEFT], ["右", Vector2i.RIGHT], ["上", Vector2i.UP], ["下", Vector2i.DOWN]]:
			var pos = m["pos"] + step[1]
			button(row, step[0], "place_module", [uid, source, pos], game.can_place(uid, source, pos, m["rotated"]))
		if not game.can_rotate(uid):
			var turn = game.layout_target(uid, source, true)
			if turn.is_empty():
				label(box, "本车没有能容纳旋转后设备的位置。", 13, GOLD)
			else:
				button(box, "旋转并移至 (%d,%d)" % [turn.pos.x + 1, turn.pos.y + 1], "arrange_module", [uid, source, true])
	if source != -1 and game.cars.size() == 1:
		return
	label(box, "自动安装到车厢" if source == -1 else "直接转移到其他车厢 · 保留工人和排产", 13, ACCENT)
	var choices = HFlowContainer.new()
	box.add_child(choices)
	for i in range(game.cars.size()):
		var dest = game.cars[i]["uid"]
		if dest == source:
			continue
		var target = game.layout_target(uid, dest)
		var caption = "%02d · 无空间" % (i + 1)
		if not target.is_empty():
			caption = "%02d · (%d,%d)" % [i + 1, target.pos.x + 1, target.pos.y + 1]
			if target.rotated != m["rotated"]:
				caption += " 旋转"
		button(choices, caption, "arrange_module", [uid, dest], not target.is_empty())

func render_flow(parent: Node, title: String, result: Dictionary):
	var running = result["count"] > 0
	var color = ACCENT if running else GOLD
	label(parent, title, 14, color)
	var belt = preload("res://scripts/production_flow.gd").new()
	belt.setup(running, color, game.modules[selected_module_uid].id)
	parent.add_child(belt)
	if not running:
		label(parent, result.get("status", "暂无安全行程可供预测"), 13, GOLD)
		return
	label(parent, "出库  " + Data.amount_text(result.inputs), 13, GOLD)
	label(parent, "加工 %d 批 · 耗电 %d  →  入库 %s" % [result.count, result.energy, Data.amount_text(result.outputs)], 13, ACCENT)
	if not result.blocked.is_empty():
		label(parent, "剩余批次：" + result.blocked, 13, GOLD)

func render_module_details():
	if not game.modules.has(selected_module_uid):
		var empty = card(center_content)
		label(empty, "选择车厢内的模块或从模块库安装设备。", 15, MUTED)
		return
	var uid = selected_module_uid
	var module = game.modules[uid]
	var spec = Data.MODULES[module["id"]]
	var box = card(center_content, spec["color"])
	label(box, "%s #%d  ·  %s 格" % [spec["name"], uid, Data.size_text(game.module_size(uid, module["rotated"]))], 18, spec["color"])
	label(box, spec["desc"], 14, MUTED)
	for tech_id in game.unlocked_techs:
		if Data.TECHS[tech_id]["module"] == module["id"]:
			label(box, "已应用 · " + Data.TECHS[tech_id]["name"], 13, ACCENT)
	var controls = hbox(box, 5)
	if game.phase == "station":
		render_layout_tools(box, uid)
	button(controls, "旋转 90°", "rotate_module", [uid], game.can_rotate(uid))
	if module["car_uid"] != -1:
		button(controls, "拆卸至模块库", "uninstall_module", [uid], game.phase == "station")
		button(controls, "取消选择", "deselect_module")
	else:
		button(controls, "取消选择", "deselect_module")
		label(box, "待安装 · 选择任意车厢后点击空格，或从模块库拖入。拆卸不会销毁设备。", 14, GOLD)
		return
	var role = game.role(uid)
	if role in ["heater", "generator"]:
		button(box, "关闭设备" if module["enabled"] else "启用设备", "set_enabled", [uid, not module["enabled"]], game.phase != "ended", module["enabled"])
	if role in ["heater", "insulation", "storage", "icebreaker"]:
		label(box, module["last"], 14, ACCENT)
		if role == "heater":
			label(box, "低于12°C时自动消耗1电力供暖；受供暖功率配额限制。", 13, MUTED)
		elif role == "insulation":
			label(box, "每台减少本车散热；不占用工人。", 13, MUTED)
		elif role == "icebreaker":
			label(box, "解冻期停靠时使用，每次2电力/最多2件。无法抵御致命冰雨。", 13, MUTED)
		else:
			label(box, "电力容量 +20，当前总容量 %d。" % game.power_capacity(), 13, MUTED)
		return
	if role == "production":
		var level = module.get("level", 1)
		var grouped = game.specialized(uid)
		if game.car_batch_bonus(uid) > 0:
			label(box, "车厢加成 · +%d 批/回合" % game.car_batch_bonus(uid), 13, GOLD)
		label(box, "Lv.%d · 产能 %d 批/回合 · %s" % [level, game.batch_capacity(uid), "专业化 +1 批" if grouped else "同车两台同型设备配员后各 +1 批"], 14, ACCENT if grouped else MUTED)
		if Data.UPGRADES.has(level):
			var gain = "产能 +1 批" if level == 1 or module.id == "recovery" else "每批产出 +1"
			button(box, "升级 · " + gain + " · " + Data.cost_text(Data.UPGRADES[level]), "upgrade_machine", [uid], game.can_upgrade_machine(uid))
	if module.get("auto_stock", false):
		label(box, "自动补产已开启 · 队列空闲时由库存规则选择配方和用料。", 13, GOLD)
		button(box, "管理自动补产", "center_mode", ["dispatch"])
	var workers = hbox(box)
	label(workers, "工人 %d / %d" % [module["workers"], spec["slots"]], 15)
	button(workers, "−", "adjust_worker", [uid, -1], game.phase != "ended" and int(module["workers"]) > 0)
	button(workers, "+", "adjust_worker", [uid, 1], game.phase != "ended" and int(module["workers"]) < int(spec["slots"]) and game.allocated() < game.crew)
	var options = OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.custom_minimum_size.y = 35
	for ri in range(spec["recipes"].size()):
		var recipe = game.industrial_recipe(uid, ri)
		options.add_item("%s  %s  →  %s" % [recipe["name"], "★".repeat(recipe["grade"]), Data.amount_text(recipe["output"])])
	options.select(int(module["recipe"]))
	options.disabled = game.phase == "ended"
	options.item_selected.connect(Callable(self, "recipe_changed").bind(uid))
	box.add_child(options)
	var history = game.last_tick.get("flows", {}).get(uid, {})
	if not history.is_empty():
		if history.get("capacity", 0) > 0 and not history.status.begins_with("停靠"):
			label(box, "上回合设备利用率 %.0f%%" % (100.0 * history.count / history.capacity), 13, ACCENT)
		render_flow(box, "第 %d 回合实绩 · %02d 车 · %s" % [game.last_tick.clock, history.car_number, history.recipe_name], history)
	render_material_plans(box, uid)
	if role == "production":
		render_queue(box, module, "train", game.phase != "ended")
	label(box, module["last"], 14, ACCENT if str(module["last"]).begins_with("执行") else MUTED)

func render_storage():
	var stored = game.stored_modules()
	if stored.is_empty():
		return
	var storage = card(center_content, GOLD)
	label(storage, "模块库 · %d 台未安装" % stored.size(), 16, GOLD)
	label(storage, "点击选择，或拖入上方车厢；未安装模块不参与生产、不占用工人。", 13, MUTED)
	for module in stored:
		var uid = int(module["uid"])
		var b = button(storage, "%s #%d  ·  %s 格" % [Data.MODULES[module["id"]]["name"], uid, Data.size_text(game.module_size(uid, module["rotated"]))], "select_module", [uid], true, selected_module_uid == uid)
		b.set_drag_forwarding(Callable(self, "stored_drag").bind(uid, b), Callable(self, "reject_storage_drop"), Callable(self, "ignore_storage_drop"))

func render_material_plans(parent: Node, uid: int):
	var recipe = game.recipe_for(uid)
	var plans = Data.material_plans(recipe)
	var module = game.modules[uid]
	var mode = int(module.get("material_mode", -1))
	label(parent, "每次产出：%s" % Data.amount_text(recipe["output"]), 15, ACCENT)
	label(parent, "发电消耗真实燃料；容量不足会待机。" if game.role(uid) == "generator" else "生产耗电：%d / 次" % int(recipe.get("energy", 1)), 14, GOLD)
	var selector = OptionButton.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.custom_minimum_size.y = 34
	selector.add_item("自动替代 · 标准优先")
	for material_plan in plans:
		selector.add_item("指定：" + str(material_plan["name"]))
	selector.select(clampi(mode + 1, 0, plans.size()))
	selector.disabled = game.phase == "ended"
	selector.item_selected.connect(Callable(self, "material_mode_changed").bind(uid))
	parent.add_child(selector)
	for plan_index in range(plans.size()):
		var material_plan = plans[plan_index]
		var missing = game.missing_materials(material_plan["input"])
		var prefix = "标准" if plan_index == 0 else "替代 " + str(plan_index)
		if mode == plan_index:
			prefix += " · 已指定"
		var detail = "%s · %s：%s" % [prefix, material_plan["name"], Data.amount_text(material_plan["input"])]
		if missing.is_empty():
			detail += "  [当前可用]"
		else:
			detail += "\n    当前缺少 " + Data.amount_text(missing)
		label(parent, detail, 13, ACCENT if missing.is_empty() else BAD)
	var preview = game.preview_production(uid)
	render_flow(parent, "下回合预测 · " + preview.get("recipe_name", "物流示意"), preview)
	var count = int(preview["count"])
	var workers = game.batch_capacity(uid)
	var forecast = "下回合预计执行 %d / %d 次" % [count, workers]
	if count > 0:
		forecast += " · " + game.material_usage_text(game.recipe_for(uid, preview.get("recipe_index", -1)), preview["uses"])
	label(parent, forecast + "\n（含天气、引擎、供暖、上游供耗及引擎功率配额；停靠时按首条安全线路预估）", 13, MUTED if count == workers or workers == 0 else GOLD)

func render_cost(parent: Node, cost: Dictionary):
	var funds_ok = game.credits >= int(cost["credits"])
	label(parent, "信用点 %d / %dC" % [game.credits, cost["credits"]], 14, ACCENT if funds_ok else BAD)
	for item_id in cost["materials"]:
		var wanted = int(cost["materials"][item_id])
		var owned = game.stock(item_id)
		var row = hbox(parent)
		label(row, "%s  %d / %d" % [Data.item_name(item_id), owned, wanted], 14, ACCENT if owned >= wanted else BAD)
		if owned < wanted and game.phase == "station":
			var price = game.buy_price(item_id)
			var qty = mini(wanted - owned, int(game.station["market"].get(item_id, 0)))
			var afford = mini(qty, int(game.credits / price))
			if afford > 0:
				button(row, "补购%d · %dC" % [afford, afford * price], "buy", [item_id, afford])

func render_module_construction():
	var panel = card(center_content, GOLD)
	label(panel, "已解锁模块 · 可重复制造", 17, GOLD)
	var ids = game.unlocked_blueprints.duplicate()
	ids.erase("generator")
	if ids.is_empty():
		label(panel, "打开「更多」中的首府科研以解锁设备。", 14, MUTED)
		return
	if not ids.has(module_build_id):
		module_build_id = str(ids[0])
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		picker.add_item("%s · %s 格" % [Data.MODULES[id]["name"], Data.size_text(Data.MODULES[id]["size"])])
	picker.select(ids.find(module_build_id))
	picker.item_selected.connect(Callable(self, "build_choice_changed").bind(ids, "module"))
	panel.add_child(picker)
	var spec = Data.MODULES[module_build_id]
	label(panel, spec["desc"] + "  工位 %d" % spec["slots"], 14, MUTED)
	render_cost(panel, Data.MODULE_COSTS[module_build_id])
	button(panel, "制造 → 模块库", "build_module", [module_build_id], game.can_build_module(module_build_id), true)
	label(panel, "建造后不会自动占用车厢格子；安装时不再支付材料。", 13, MUTED)

func render_specialty(parent: Node, kind: String, level: int):
	var path = Data.CAR_PATHS[kind]
	if not path.has("machines"):
		return
	var names: Array[String] = []
	for id in path.machines:
		var note = "" if id in game.unlocked_blueprints else "（需研发）"
		names.append(Data.MODULES[id].name + note)
	label(parent, "专属设备 · " + " / ".join(names), 14, ACCENT)
	label(parent, "已配员的匹配设备每台 +%d 批/回合 · 满级共 +2 批，其他设备可正常安装。" % (2 if level == 4 else 1), 13, GOLD)

func render_car_route(parent: Node, car: Dictionary, preview := false):
	var level = Data.car_level(car)
	var rows = Data.car_route(car)
	for index in range(rows.size()):
		var row = rows[index]
		var current = not preview and index + 1 == level
		var prefix = "当前 " if current else ""
		label(parent, "%sLv.%d  %s · %s 格 · 仓储 %d" % [prefix, index + 1, row.name, Data.size_text(row.size), row.cargo], 14, ACCENT if current else TEXT)
		if index > 0 and (preview or index >= level):
			label(parent, Data.cost_text(row.cost), 13, MUTED)
	if not Data.CAR_PATHS[car.id].has("machines"):
		label(parent, "满级效果 · " + Data.CAR_PATHS[car.id].effect, 14, GOLD)
	if preview or level == rows.size():
		return
	var next = rows[level]
	if game.phase != "station":
		label(parent, "停站后才可升级。", 13, GOLD)
	else:
		render_cost(parent, next.cost)
	button(parent, "升级至 Lv.%d · %s" % [level + 1, next.name], "extend_car", [car.uid, next.step], game.can_extend_car(car.uid, next.step), true)

func render_car_construction():
	var panel = card(center_content)
	label(panel, "建造空车厢", 17, ACCENT)
	var ids = Data.CARRIAGES.keys()
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		var spec = Data.CARRIAGES[id]
		picker.add_item("%s · %s 格 · 仓储 %d" % [spec["name"], Data.size_text(spec["size"]), spec["cargo"]])
	picker.select(ids.find(carriage_build_id))
	picker.item_selected.connect(Callable(self, "build_choice_changed").bind(ids, "car"))
	panel.add_child(picker)
	render_specialty(panel, carriage_build_id, 1)
	render_cost(panel, Data.CARRIAGES[carriage_build_id])
	label(panel, "增加 %d 格共享货舱容量（电力独立）。货运车厢以较小设备空间换取更大仓储。" % Data.CARRIAGES[carriage_build_id]["cargo"], 13, ACCENT)
	button(panel, "建造并加入编组", "build_car", [carriage_build_id], game.can_build_car(carriage_build_id), true)
	label(panel, "固定升级路线", 16, ACCENT)
	render_car_route(panel, {"id": carriage_build_id}, true)
	label(panel, "空车厢初温18°C；安装生产设备时也要考虑供暖与保温。", 13, MUTED)
	if game.cars.size() >= RunState.MAX_CARS:
		label(panel, "已达到编组上限。", 14, BAD)

func render_guide():
	if game.phase == "ended":
		return
	if game.guide.get("hidden", false):
		button(center_content, "展开新手引导", "guide_toggle")
		return
	var done = Guide.progress(game)
	var count = done.values().count(true)
	var panel = card(center_content, ACCENT)
	panel.name = "FirstJourney"
	var header = hbox(panel)
	label(header, "首次经营  %d/%d" % [count, done.size()], 16, ACCENT)
	spacer(header)
	button(header, "收起" if count == done.size() else "跳过", "guide_toggle")
	var bar = ProgressBar.new()
	bar.max_value = done.size()
	bar.value = count
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	panel.add_child(bar)
	if count == done.size():
		label(panel, "首次经营完成！接下来可以在全列生产管理中设置自动补产。", 14, GOLD)
		button(panel, "全列生产管理", "center_mode", ["dispatch"])
		return
	var goals: Array[String] = []
	for key in Guide.STEPS:
		if not done[key]:
			goals.append(Guide.STEPS[key])
	label(panel, "待完成 · " + " / ".join(goals), 13, MUTED)
	if game.phase == "travel":
		if not done.produced:
			label(panel, "推进一回合，已配员的设备会在途中加工。若没有产出，检查设备的用料和工人。", 14)
			button(panel, "推进 1 回合", "step", [], true, true)
			button(panel, "检查设备", "center_mode", ["module"])
		else:
			label(panel, "上回合完成 %d 批。到站后才能向当地城邦交货。" % game.last_tick.get("jobs", 0), 14)
			button(panel, "继续行驶至车站", "run_to_station", [], true, true)
		return
	if not done.delivered:
		var pick = Guide.suggestion(game)
		if not pick.is_empty():
			var city = game.world_stations[pick.city]
			var order = game.contract(pick.city, pick.id)
			label(panel, "%s · %s ×%d · 本期 %dC" % [city.name, Data.item_name(pick.item), pick.qty, CityEconomy.unpaid(order)], 15, GOLD)
			if pick.route >= 0:
				label(panel, "停站时不生产。按当前设置行驶 %d 回合，预计到站持有 %d 件。合同还剩 %d 回合。" % [pick.ticks, pick.held, order.deadline - game.clock], 13)
			else:
				label(panel, "货物已备齐，交货后可领取本期报酬。", 14)
			if not pick.accepted:
				button(panel, "接受这份合同", "accept_contract", [pick.city, pick.id], true, true)
			elif pick.route >= 0:
				button(panel, "发车前往 " + city.name, "depart", [pick.route], game.can_depart(pick.route), true)
			else:
				button(panel, "交付本期货物", "fulfill", [pick.id], game.can_fulfill(pick.id), true)
			button(panel, "查看生产计划", "open_plan", [pick.city, pick.id])
			return
		label(panel, "附近暂无预计能直接交齐的合同。打开工业合同，选择生产计划查看缺料和工序。", 14)
		if not done.produced:
			var practice = Guide.practice_route(game)
			if not practice.is_empty():
				label(panel, "也可以先跑一趟，预计加工 %d 批，到站再找合同。" % practice.jobs, 13, GOLD)
				button(panel, "发车前往 " + practice.name, "depart", [practice.route], true, true)
		button(panel, "查看工业合同", "center_mode", ["orders"], true, true)
		button(panel, "查看路线", "left_mode", ["routes"])
		return
	if not done.produced or not done.arrived:
		label(panel, "选择安全线路发车。停站时不生产，途中至少完成一批加工。", 14)
		button(panel, "选择线路", "left_mode", ["routes"])
		button(panel, "检查生产设备", "center_mode", ["module"])
		return
	if not done.expanded:
		var car = game.cars[0]
		var next = game.next_car_upgrade(car.uid)
		label(panel, "升级现有车厢或建造新车。第 1 节%s需要 %s。" % [next.name, Data.cost_text(next.cost)], 14)
		button(panel, "查看第 1 节升级路线", "guide_upgrade", [], true, true)
		button(panel, "新增车厢", "center_mode", ["car"])
		return
	var stage = Development.current(game.station)
	label(panel, "给「%s」投入一件物资。援建消耗库存，阶段完工后可获得声望。" % stage.name, 14)
	var ready = false
	for item in stage.needs:
		if game.can_contribute_development(game.station.id, item, 1):
			button(panel, "投入 1 件" + Data.item_name(item), "contribute_development", [game.station.id, item, 1], true, true)
			ready = true
			break
	if not ready:
		for item in stage.needs:
			if item in Data.GOODS or item in Data.MATERIALS:
				button(panel, "规划生产 · " + Data.item_name(item), "open_plan", [game.station.id, game.development_request_id(game.station.id, item)])
				break
	button(panel, "查看援建缺口与生产计划", "open_development", [game.station.id])

func render_right():
	if game.phase == "travel":
		var flight = card(center_content)
		label(flight, "无线电交易预报", 20, ACCENT)
		label(flight, "%s 的合同" % game.destination["name"], 17)
		for order in game.destination["contracts"]:
			render_contract_card(flight, game.destination, order, false)
		if game.destination["contracts"].is_empty():
			label(flight, "无待交付合同，可补给与交易。", 15, MUTED)
		label(flight, "可以途中接单与制定生产计划，须实际到站才能交货。", 14, MUTED)
		return
	if game.phase == "ended":
		var result = card(center_content, GOLD)
		label(result, "经营结算", 22, GOLD)
		label(result, game.end_reason, 16)
		label(result, "信用点：%dC\n已建车厢：%d\n订单声望：%d" % [game.credits, game.cars.size(), game.rep], 16)
		label(result, "历史结算次数 %d · 最佳声望 %d" % [game.archive["runs"], game.archive["best_rep"]], 14, ACCENT)
		button(result, "读取经营存档", "load_campaign", [], FileAccess.file_exists(RunState.SAVE_PATH), true)
		button(result, "开始新经营", "start", [])
		return
	section(center_content, "城市发展")
	var project = game.city_development(game.station["id"])
	var dev = card(center_content, GOLD)
	label(dev, "等级 %d/4 · %s" % [game.station["development"], project.get("name", "发展完成")], 15, GOLD)
	button(dev, "建设物资与发展路线", "open_development", [game.station["id"]], true, true)
	button(dev, "产业需求与库存", "open_economy", [game.station["id"]])
	section(center_content, "城邦采购合同")
	for order in game.station["contracts"]:
		render_contract_card(center_content, game.station, order, false)
	if game.station["contracts"].is_empty():
		label(center_content, "暂无采购合同。", 15, MUTED)
	button(center_content, "全城邦合同终端", "center_mode", ["orders"])
	section(center_content, "货物交易")
	var fuel_card = card(center_content, ACCENT)
	label(fuel_card, "本城地下电网 %d/100 · 已接收 %d" % [game.station["market"]["power"], game.station.get("power_received", 0)], 15, GOLD)
	label(fuel_card, "列车蓄电 %d/%d · 可无偿补充城邦电网，帮助当地作坊生产。" % [game.stock("power"), game.power_capacity()], 13, MUTED)
	var fuel_row = hbox(fuel_card)
	for qty in [5, 10, 20]:
		button(fuel_row, "供电 %d" % qty, "supply_city_power", [qty], game.can_supply_city_power(qty))
	button(fuel_card, "引擎配电", "center_mode", ["energy"])
	var market = card(center_content)
	label(market, "城邦资金 %dC · 库存与产业影响价格" % game.station["treasury"], 13, MUTED)
	group_picker(market, market_kind, true)
	for id in RESOURCE_IDS[market_kind]:
		var offer_stock = game.market_available(game.station["id"], id)
		var own = game.stock(id)
		var row = hbox(market, 4)
		var name_cell = vbox(row, 0)
		name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(name_cell, "%s" % Data.item_name(id), 14, GOLD if Data.ADVANCED_GOODS.has(id) else TEXT)
		label(name_cell, "持有 %d · 可购 %d" % [own, offer_stock] + (" · 本城征购" if offer_stock == 0 and int(game.station["market"].get(id, 0)) > 0 else ""), 12, MUTED)
		var buy_c = game.buy_price(id)
		var sale = game.sell_price(id)
		button(row, "购%d" % buy_c, "buy", [id, 1], game.can_buy(id, 1))
		button(row, "售%d" % sale, "sell", [id, 1], game.can_sell(id, 1))
		button(row, "×3", "sell", [id, 3], game.can_sell(id, 3))

func render_contract_card(parent: Node, city: Dictionary, order: Dictionary, show_city: bool):
	var panel = card(parent, ACCENT if order["state"] == "accepted" else (BAD if order.get("kind") == "survival" and order.get("priority", 0) == 2 else STROKE))
	if show_city:
		label(panel, city["name"] + " · " + city["city_type"], 15)
	if order.get("development_project", false):
		label(panel, ("公共工程 · " if order.get("infrastructure_project", false) else "发展项目 · ") + str(order["project"]), 14, ACCENT)
		label(panel, "%s ×%d · 建设缺口" % [Data.item_name(order["item"]), order["qty"]], 17, GOLD)
		label(panel, "无交付期限；资源投入基础设施，无贸易收入。", 13, MUTED)
		var development_row = hbox(panel, 4)
		if order.get("infrastructure_project", false):
			button(development_row, "公共工程", "open_infrastructure", [city["id"]])
		else:
			button(development_row, "发展路线", "open_development", [city["id"]])
		if city["id"] == game.station["id"]:
			button(development_row, "投入全部缺口", "fulfill", [order["id"]], game.can_fulfill(order["id"]), true)
		return
	var state = "已接单" if order["state"] == "accepted" else "待接单"
	label(panel, "%s · %s · 剩%d期" % [CityEconomy.KINDS[order["kind"]], state, order["remaining"]], 13, ACCENT)
	label(panel, "%s ×%d · 未付 %dC" % [Data.item_name(order["item"]), CityEconomy.outstanding(order), CityEconomy.unpaid(order)], 17, GOLD)
	label(panel, "本期交付 %d/%d · 车载 %d · 剩%d回合" % [order["delivered_qty"], order["qty"], game.stock(order["item"]), order["deadline"] - game.clock], 13, MUTED)
	label(panel, "%s · 本期交齐 +%d声望" % [order["reason"], order["rep"]], 12, MUTED)
	var row = hbox(panel, 4)
	if order["state"] == "open":
		button(row, "接单", "accept_contract", [city["id"], order["id"]], game.phase != "ended")
	button(row, "生产计划", "open_plan", [city["id"], order["id"]])
	if show_city:
		button(row, "需求", "open_economy", [city["id"]])
		button(row, "地图", "focus_city", [city["id"]])
	if city["id"] == game.station["id"] and order["state"] == "accepted":
		var qty = game.max_delivery(order["id"])
		var payment = CityEconomy.payment_for(order, qty)
		button(panel, "交付 %d · %dC" % [qty, payment] if qty > 0 else "暂无可交付货物", "fulfill", [order["id"], qty], game.can_fulfill(order["id"], qty), true)

func render_orders():
	section(center_content, "地下城邦 · 工业合同终端")
	label(center_content, "当前时钟 %d · 合同按真实库存需求报价；可分批交货，报酬按实际交付结算。" % game.clock, 13, MUTED)
	var summary = card(center_content, GOLD)
	var cash = game.business
	label(summary, "经营流水", 17, GOLD)
	label(summary, "合同收入 %dC · 市场销售 %dC · 采购支出 %dC" % [cash["contract_income"], cash["sales"], cash["purchases"]], 14)
	label(summary, "贸易净现金 %dC（不含建设科研等） · 完成合同 %d · 逾期 %d · 已交付 %d件" % [int(cash["contract_income"]) + int(cash["sales"]) - int(cash["purchases"]), cash["completed"], cash["expired"], cash["units"]], 13, ACCENT)
	var links = hbox(summary)
	button(links, "自主备货", "center_mode", ["stock"], true, true)
	button(links, "城邦产业需求", "open_economy", [game.station["id"]])
	button(links, "民生总览", "center_mode", ["survival"])
	var filters = hbox(center_content, 4)
	for entry in [["all", "全部"], ["accepted", "已接单"], ["input", "工坊缺料"], ["survival", "民生救援"], ["local", "本站"]]:
		button(filters, entry[1], "order_filter", [entry[0]], true, order_filter == entry[0])
	var active = []
	for city in game.world_stations.values():
		for order in city["contracts"]:
			if order_filter == "accepted" and order["state"] != "accepted":
				continue
			if order_filter == "input" and order["kind"] != "input":
				continue
			if order_filter == "survival" and order["kind"] != "survival":
				continue
			if order_filter == "local" and city["id"] != game.station["id"]:
				continue
			active.append({"city": city, "order": order})
	active.sort_custom(func(a,b):
		if a["order"]["state"] != b["order"]["state"]:
			return a["order"]["state"] == "accepted"
		if int(a["order"].get("priority", 0)) != int(b["order"].get("priority", 0)):
			return int(a["order"].get("priority", 0)) > int(b["order"].get("priority", 0))
		return int(a["order"]["deadline"]) < int(b["order"]["deadline"]))
	for entry in active:
		render_contract_card(center_content, entry["city"], entry["order"], true)
	if active.is_empty():
		label(center_content, "暂无合同。", 14, MUTED)
	var history = card(center_content)
	label(history, "近期合同记录", 16)
	for city in game.world_stations.values():
		for order in city["contract_history"]:
			if order["state"] == "completed" or order.get("was_accepted", false):
				label(history, "%s · %s 收货%d件 / 到账%dC · %s" % [city["name"], Data.item_name(order["item"]), order["delivered_total"], order["paid_total"], "已完成" if order["state"] == "completed" else "已逾期"], 13, MUTED)

func render_plan():
	var order = game.contract(plan_city, plan_id)
	if plan_id <= -10000:
		button(center_content, "返回公共工程", "open_infrastructure", [plan_city])
	elif plan_id <= -100:
		button(center_content, "返回城邦发展", "open_development", [plan_city])
	else:
		button(center_content, "返回合同终端", "center_mode", ["orders"])
	if order.is_empty():
		label(center_content, "该合同已完成或过期。", 16, GOLD)
		return
	var city = game.world_stations[plan_city]
	render_contract_card(center_content, city, order, true)
	var panel = card(center_content, GOLD)
	label(panel, "指定生产地点", 18, GOLD)
	var picker = OptionButton.new()
	var ids = ["train"]
	picker.add_item("列车工厂")
	for id in game.outposts:
		ids.append(id)
		picker.add_item(game.world_stations[id]["name"] + " · 地下工厂")
	if not ids.has(plan_location):
		plan_location = "train"
	picker.select(ids.find(plan_location))
	picker.item_selected.connect(func(i): action("plan_location", [ids[i]]), CONNECT_DEFERRED)
	panel.add_child(picker)
	var plan = game.plan_contract(plan_city, plan_id, plan_location)
	render_plan_detail(panel, plan, plan_location)
	if order.get("development_project", false):
		label(panel, "最短运输 %d 回合 · 预计交付 %d 回合（无期限）" % [plan["travel"], plan["eta"]], 14, ACCENT)
	else:
		label(panel, "运输：最短铁路 %d 回合 · 预计交付 %d 回合 · 截止余量 %d" % [plan["travel"], plan["eta"], plan["slack"]], 14, BAD if plan["slack"] < 0 else ACCENT)
	if game.phase == "station" and plan_location == "train":
		for i in range(game.routes.size()):
			if game.routes[i]["station"]["id"] == plan_city:
				var safe = game.forecast_route(i)["safe"]
				label(panel, "直达路线预报：%s" % ("安全" if safe else "冰雨风险，需绕行或等待"), 13, ACCENT if safe else BAD)
	if order.get("development_project", false):
		label(panel, "建设材料/电力估值 %dC + 运输估值 %dC；无现金收入。" % [plan["cost"], plan["transport"]], 15, GOLD)
	else:
		label(panel, "奖励 %dC − 材料/电力估值 %dC − 运输估值 %dC = 预计利润 %dC" % [plan["pay"], plan["cost"], plan["transport"], plan["profit"]], 15, GOLD)
	if plan.get("weather_eta", -2) >= 0:
		label(panel, "天气安全运输预报：%d回合（不含采购绕行）" % plan["weather_eta"], 14, ACCENT)
	elif plan.get("weather_eta", -2) == -1:
		label(panel, "28回合内暂无天气安全路径，最短路估算不可直接执行。", 13, BAD)
	label(panel, "估算使用当前市场报价、已有库存参考价和当前牵引模式。采购路线未排程，不计冰雨绕行、缺料停机与交易价格变动；运输为估值而非实际扣款。既有任务原料保守扣除，但不锁库存。", 13, MUTED)
	var editable = plan_location == "train" or game.can_edit_outpost(plan_location)
	if plan["queued"]:
		label(panel, "该期合同已有队列任务；上方为实时估算，而非已排定工序。", 14, ACCENT)
		button(panel, "取消本合同生产计划", "cancel_contract_plan", [plan_city, plan_id], game.phase != "ended")
	else:
		button(panel, "排入全部工序", "queue_contract", [plan_city, plan_id, plan_location], editable and order["state"] == "accepted" and plan["can_queue"], true)
	if not editable:
		label(panel, "远程据点仅可查看；需到站才能安排生产。", 13, GOLD)

func render_plan_detail(panel: Node, plan: Dictionary, location: String):
	label(panel, "目标 %d · 地点库存 %d · 需补足 %d" % [plan["target"], plan["held"], plan["needed"]], 16)
	label(panel, "多级产业链 · %d 道工序 / %d 批" % [plan["steps"].size(), plan["total_jobs"]], 17, ACCENT)
	label(panel, "现有物资投入：%s" % ("无" if plan["inputs"].is_empty() else Data.amount_text(plan["inputs"])), 14)
	label(panel, "待采购 / 调拨：%s" % ("无" if plan["missing"].is_empty() else Data.amount_text(plan["missing"])), 14, ACCENT if plan["missing"].is_empty() else BAD)
	for item in plan["missing"]:
		for id in game.outposts:
			if id == location or game.outposts[id].stock(item) <= 0:
				continue
			var available = game.outposts[id].stock(item)
			var row = hbox(panel, 4)
			label(row, "%s · 可供 %s ×%d" % [game.world_stations[id]["name"], Data.item_name(item), available], 13, MUTED)
			if location != "train":
				button(row, "建物流", "logistics_prefill", [id, location, item, mini(available, int(plan["missing"][item]))])
			else:
				button(row, "地图", "focus_city", [id])
	for step in plan["steps"]:
		var stage = card(panel, ACCENT)
		label(stage, "%d. %s · %s" % [int(step["stage"]) + 1, step["source"], step["recipe_name"]], 15, GOLD)
		label(stage, "%s ×%d 批 · %d工人 / 估计%d批每回合 / %d回合" % [step["material_name"], step["jobs"], step["workers"], step["jobs_per_tick"], step["ticks"]], 13)
		label(stage, "%s → %s" % [Data.amount_text(step["inputs"]), Data.amount_text(step["outputs"])], 14)
		label(stage, "工业电力 %d" % step["energy"], 12, MUTED)
	if plan["steps"].is_empty():
		label(panel, "地点库存已足，或缺少可运行的工坊；可先采购、转运或安装工坊。", 13, MUTED)
	else:
		label(panel, "瓶颈：%s · %d 工序回合；前序排队 %d 回合 · 串行计划 %d 回合" % [plan["bottleneck"], plan["bottleneck_ticks"], plan["waiting"], plan["ticks"]], 14, ACCENT)
	label(panel, "地点储电 %d · 工业总耗电 %d（不含牵引及供暖）" % [game.stock("power") if location == "train" else game.outposts[location].stock("power"), plan["energy"]], 13, MUTED)
	var owner = game if location == "train" else game.outposts[location]
	label(panel, "可用货舱 %d / %d · 满仓时净增物资工序停机" % [owner.cargo_free(), owner.cargo_capacity()], 13, BAD if owner.cargo_free() == 0 else MUTED)
	if location == "train":
		label(panel, "按当前模式与供暖上限：工业可用功率 %d/回合" % plan["grid_budget"], 13, ACCENT)
	if plan["power_blocked"]:
		label(panel, "当前保守配电预算不足以启动至少一道工序；请提高工业配额、减少牵引或供暖后重算。工期暂不可保证。", 14, BAD)
	var shopping = plan["procurement"]
	if not shopping["sources"].is_empty() or not shopping["unavailable"].is_empty():
		section(panel, "采购建议 · 当前市场快照")
		for source in shopping["sources"]:
			var row = hbox(panel, 4)
			label(row, "%s · %s ×%d · %dC" % [game.world_stations[source["city"]]["name"], Data.item_name(source["item"]), source["qty"], source["cost"]], 13)
			spacer(row)
			button(row, "地图", "focus_city", [source["city"]])
			if game.phase == "station" and source["city"] == game.station["id"] and location == "train":
				button(row, "采购", "buy", [source["item"], source["qty"]], game.can_buy(source["item"], source["qty"]))
		label(panel, "预计采购现金 %dC（持有 %dC）" % [shopping["cash"], game.credits], 14, BAD if int(shopping["cash"]) > game.credits else ACCENT)
		if not shopping["unavailable"].is_empty():
			label(panel, "市场仍缺：%s · 需采集、生产或调拨" % Data.amount_text(shopping["unavailable"]), 13, BAD)

func render_dispatch():
	section(center_content, "全列生产管理")
	button(center_content, "返回一次性备货", "center_mode", ["stock"])
	var panel = card(center_content, GOLD)
	label(panel, "① 设定库存规则", 16, GOLD)
	label(panel, "目标只对自动设备生效。保底限制全列生产用料，不限制交易、建造或基地。设为 0 删除规则。", 13, MUTED)
	var items = Data.MATERIALS + Data.GOODS + Data.RAW
	var picker = OptionButton.new()
	for id in items:
		picker.add_item("%s · 库存 %d" % [Data.item_name(id), game.stock(id)])
	picker.select(items.find(rule_item))
	picker.item_selected.connect(func(i): action("rule_item", [items[i]]), CONNECT_DEFERRED)
	panel.add_child(picker)
	var editable = game.phase != "ended"
	for floor_only in [false, true]:
		if not floor_only and rule_item in Data.RAW:
			continue
		var rules = game.stock_floors if floor_only else game.stock_targets
		var qty = int(rules.get(rule_item, 0))
		var row = hbox(panel, 4)
		label(row, ("保底 " if floor_only else "目标 ") + str(qty), 14, ACCENT)
		for change in [-5, -1, 1, 5]:
			button(row, "%+d" % change, "set_stock_rule", [rule_item, clampi(qty + change, 0, 999), floor_only], editable and (qty > 0 if change < 0 else qty < 999))
		button(row, "清零", "set_stock_rule", [rule_item, 0, floor_only], editable and qty > 0)
	for id in items:
		if game.stock_targets.has(id) or game.stock_floors.has(id):
			button(panel, "%s · 现有 %d / 目标 %d / 保底 %d" % [Data.item_name(id), game.stock(id), game.stock_targets.get(id, 0), game.stock_floors.get(id, 0)], "rule_item", [id])
	var machines = card(center_content, ACCENT)
	label(machines, "② 选择自动设备与优先级", 16, ACCENT)
	label(machines, "合同优先，其次为一次性备货，再按设备优先级和车厢顺序。自动设备每回合选择可生产且缺口最大的配方，整批补足后待机。", 13, MUTED)
	for uid in game.production_order():
		if game.role(uid) != "production":
			continue
		var m = game.modules[uid]
		var auto = m.get("auto_stock", false)
		var priority = int(m.get("priority", 1))
		var state = "自动补产" if auto else "手动"
		if not m.get("queue", []).is_empty():
			state = "备货排产" if m.queue[0].key.begins_with("stock:") else "合同排产"
		elif m.get("queue_mode", false) and not auto:
			state = "队列结束"
		label(machines, "%02d车 · %s #%d · %d人 · %s" % [game.car_index(m.car_uid) + 1, Data.MODULES[m.id].name, uid, m.workers, state], 14)
		var row = hbox(machines, 4)
		button(row, "关闭自动" if auto else "开启自动", "set_dispatch", [uid, not auto, priority], editable, auto)
		for level in range(3):
			button(row, ["低", "中", "高"][level], "set_dispatch", [uid, auto, level], editable, level == priority)
		button(row, "详情", "select_module", [uid])
		label(machines, m.last, 13, MUTED)

func render_stock_plan():
	section(center_content, "自主备货 · 按目标库存生产")
	button(center_content, "全列生产管理 · 自动补产与原料保底", "center_mode", ["dispatch"], true, true)
	button(center_content, "返回合同终端", "center_mode", ["orders"])
	var panel = card(center_content, GOLD)
	var choices = Data.MATERIALS + Data.GOODS
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	for item in choices:
		picker.add_item(Data.item_name(item))
	picker.select(choices.find(stock_item))
	picker.item_selected.connect(func(i): action("stock_select", ["item", choices[i]]), CONNECT_DEFERRED)
	panel.add_child(picker)
	var places = ["train"]
	var location_picker = OptionButton.new()
	location_picker.add_item("列车工厂")
	for id in game.outposts:
		places.append(id)
		location_picker.add_item(game.world_stations[id]["name"] + " · 地下工厂")
	if not stock_location in places:
		stock_location = "train"
	location_picker.select(places.find(stock_location))
	location_picker.item_selected.connect(func(i): action("stock_select", ["location", places[i]]), CONNECT_DEFERRED)
	panel.add_child(location_picker)
	var row = hbox(panel)
	label(row, "目标库存 %d" % stock_target, 16, GOLD)
	spacer(row)
	for delta in [-5, -1, 1, 5]:
		button(row, "%+d" % delta, "stock_select", ["qty", delta])
	var plan = game.plan_stock(stock_item, stock_target, stock_location)
	if plan.is_empty():
		return
	render_plan_detail(panel, plan, stock_location)
	label(panel, "计划估值 %dC · 仅补足目标库存，不重复制造已持有数量。" % plan["cost"], 14, ACCENT)
	var editable = game.phase != "ended" and (stock_location == "train" or game.can_edit_outpost(stock_location))
	if plan["queued"]:
		button(panel, "取消本商品备货队列", "cancel_stock_plan", [stock_item, stock_location], editable)
	else:
		button(panel, "排入备货工序", "queue_stock", [stock_item, stock_target, stock_location], editable and plan["can_queue"], true)
	label(panel, "按批次完成后待机；不自动购买材料或出售产品。", 13, MUTED)

func render_survival_details(parent: Node, city: Dictionary):
	section(parent, "城邦民生 · " + Survival.status(city))
	var state = city["survival"]
	label(parent, "人口 %d/%d · 上轮变化 %+d · 累计新增%d / 流失%d" % [city["population"], Survival.housing(city), state["last_change"], state["births"], state["losses"]], 15, ACCENT)
	for entry in [["health", "居民健康"], ["stability", "社会稳定"]]:
		var bar = ProgressBar.new()
		bar.max_value = 100
		bar.value = state[entry[0]]
		label(parent, "%s %d/100" % [entry[1], state[entry[0]]], 13, BAD if state[entry[0]] < 60 else ACCENT)
		parent.add_child(bar)
	label(parent, "连续全额供给 %d轮 · 严重短缺 %d轮 · 工业批次惩罚 %d" % [state["good_streak"], state["crisis_streak"], Survival.labor_penalty(city)], 13, MUTED)
	var demand = Survival.needs(city)
	label(parent, "下一轮结算：第%d回合 · 医疗每9回合结算一次 · 先供居民" % state["next_tick"], 13, GOLD)
	for item in Survival.ITEMS:
		var row = card(parent, BAD if int(city["market"][item]) < int(demand[item]) else STROKE)
		label(row, "%s · 现存%d · 下一轮需%d" % [Survival.LABELS[item], city["market"][item], demand[item]], 14, ACCENT)
		var last = state["last"].get(item, {})
		if not last.is_empty():
			label(row, "上轮实际使用%d/%d · 缺口%d" % [last["used"], last["need"], last["short"]], 13, BAD if last["short"] > 0 else MUTED)
		if item == "medkit":
			label(row, "每次医疗需%d件；非医疗轮不消耗，保留至少一次用量。" % Survival.medical_dose(city), 12, MUTED)
		if item == "power":
			label(row, "常规燃料预计可供电%d · 每次冰雨额外供暖需求" % Survival.potential_grid(city), 12, MUTED)
	if not state["community"].is_empty():
		label(parent, "上轮公用净水/温室补给：净水%d · 食品%d · 耗电%d" % [state["community"]["water"], state["community"]["ration"], state["community"]["power"]], 13, MUTED)
	var requests = Survival.shortages(city)
	for need in requests:
		label(parent, "救援需求：%s ×%d · %s" % [Data.item_name(need["item"]), need["qty"], need["reason"]], 13, BAD if need["priority"] == 2 else GOLD)
	if city["id"] == game.station["id"]:
		var row = hbox(parent)
		for qty in [5, 10, 20]:
			button(row, "无偿供电%d" % qty, "supply_city_power", [qty], game.can_supply_city_power(qty))

func render_survival_overview():
	section(center_content, "联邦民生总览")
	var cities = game.world_stations.values()
	var total = 0
	var capacity = 0
	var crisis = 0
	var strained = 0
	for city in cities:
		total += int(city["population"])
		capacity += Survival.housing(city)
		var status = Survival.status(city)
		crisis += 1 if status == "危机" else 0
		strained += 1 if status == "紧缺" else 0
	var overview = card(center_content, GOLD)
	label(overview, "人口 %d/%d · 危机 %d城 · 紧缺 %d城" % [total, capacity, crisis, strained], 17, GOLD)
	label(overview, "城邦每3回合结算食品、净水、医疗和供暖。冰雨提升供暖负担；储备告急会发布有资金预留的救援订单。", 13, MUTED)
	var row = hbox(overview)
	button(row, "合同终端", "center_mode", ["orders"])
	button(row, "铁路地图", "center_mode", ["map"])
	cities.sort_custom(func(a,b):
		var rank = {"危机": 0, "紧缺": 1, "稳定": 2}
		var left = int(rank[Survival.status(a)])
		var right = int(rank[Survival.status(b)])
		return left < right if left != right else int(a["survival"]["health"]) < int(b["survival"]["health"]))
	for city in cities:
		var status = Survival.status(city)
		var panel = card(center_content, BAD if status == "危机" else (GOLD if status == "紧缺" else STROKE))
		label(panel, "%s · %s" % [city["name"], status], 16, BAD if status == "危机" else ACCENT)
		label(panel, "人口%d/%d (%+d) · 健康%d · 稳定%d" % [city["population"], Survival.housing(city), city["survival"]["last_change"], city["survival"]["health"], city["survival"]["stability"]], 13)
		var demand = Survival.needs(city)
		label(panel, "食品%d/%d · 净水%d/%d · 医疗%d/%d · 电网%d/%d（库存/下轮需求）" % [city["market"]["ration"], demand["ration"], city["market"]["water"], demand["water"], city["market"]["medkit"], demand["medkit"], city["market"]["power"], demand["power"]], 13, MUTED)
		var actions = hbox(panel)
		button(actions, "民生详情", "open_economy", [city["id"]])
		button(actions, "地图", "focus_city", [city["id"]])
		for order in city["contracts"]:
			if order["kind"] == "survival":
				render_contract_card(panel, city, order, false)

func render_economy():
	section(center_content, "城邦生存与产业需求")
	button(center_content, "返回合同终端", "center_mode", ["orders"])
	if not game.world_stations.has(economy_city):
		economy_city = game.station["id"]
	var ids = game.world_stations.keys()
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	for id in ids:
		picker.add_item(game.world_stations[id]["name"])
	picker.select(ids.find(economy_city))
	picker.item_selected.connect(func(i): action("open_economy", [ids[i]]), CONNECT_DEFERRED)
	center_content.add_child(picker)
	var city = game.world_stations[economy_city]
	var top = card(center_content, GOLD)
	label(top, "%s · Lv.%d · 人口%d" % [city["name"], city["development"], city["population"]], 18, GOLD)
	label(top, "资金%dC · 合同预留%dC · 电网%d/100" % [city["treasury"], CityEconomy.reserved(city), city["market"]["power"]], 14, ACCENT)
	var nav = hbox(top)
	button(nav, "发展路线", "open_development", [economy_city])
	button(nav, "铁路地图", "focus_city", [economy_city])
	button(nav, "民生总览", "center_mode", ["survival"])
	render_survival_details(top, city)
	section(top, "工业与民生需求 · 每3回合")
	var needs = CityEconomy.requirements(city)
	var items = needs.keys()
	items.sort_custom(func(a,b): return int(needs[a]["deficit"]) > int(needs[b]["deficit"]))
	for item in items:
		var info = needs[item]
		var row = card(top, BAD if info["deficit"] > 0 else STROKE)
		label(row, "%s · 库存%d / 目标%d · 缺口%d" % [Data.item_name(item), info["stock"], info["target"], info["deficit"]], 14)
		var uses = []
		for product in info["uses"]:
			uses.append(Data.item_name(product))
		label(row, "工坊需求%d · 民生消耗%d%s" % [info["industrial"], info["civil"], " · 用于" + "、".join(uses) if not uses.is_empty() else ""], 12, MUTED)
		if info.has("heating_target"):
			label(row, "供暖燃料储备目标%d" % info["heating_target"], 12, GOLD)
	section(center_content, "地下工坊 · 上轮生产")
	for product in city["products"]:
		var spec = CityEconomy.WORKSHOPS[product]
		var row = card(center_content)
		label(row, "%s · %s → %d件" % [Data.item_name(product), Data.amount_text(spec["input"]), spec["qty"]], 14, ACCENT)
		var report = city["last_industry"].get(product, {})
		if report.is_empty():
			label(row, "尚未运行首轮经济结算", 12, MUTED)
		else:
			var status = "产出%d件" % report["output"]
			if not report["missing"].is_empty():
				status += " · 缺料 " + Data.amount_text(report["missing"])
			if report["power_short"]:
				status += " · 电力不足"
			if CityEconomy.batch_capacity(city, product) == 0:
				status += " · 劳动力不足"
			if report["full"]:
				status += " · 库存已满"
			label(row, status, 13, BAD if report["power_short"] or not report["missing"].is_empty() else MUTED)
	section(center_content, "当前采购合同")
	for order in city["contracts"]:
		render_contract_card(center_content, city, order, false)

func render_queue(parent: Node, module: Dictionary, location: String, editable: bool):
	if not module.get("queue_mode", false):
		return
	label(parent, "限量生产队列", 16, GOLD)
	for task in module.get("queue", []):
		var recipe = Data.MODULES[module["id"]]["recipes"][task["recipe"]]
		label(parent, "工序 %d · %s · 剩 %d 批 · %s" % [int(task.get("stage", 0)) + 1, recipe["name"], task["remaining"], task["key"]], 13, ACCENT)
	if module.get("queue", []).is_empty():
		label(parent, "计划完成，设备待机。", 13, MUTED)
	button(parent, "清空队列 / 恢复连续生产", "clear_production_queue", [location, module["uid"]], editable)
	label(parent, "清空或修改配方/用料会取消该设备关联的整条计划，其它设备保留无关任务。合同到期自动清理。", 12, MUTED)

func logistics_picker(parent: Node, title_text: String, key: String, ids: Array, names: Array, selected):
	label(parent, title_text, 13, MUTED)
	var picker = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.fit_to_longest_item = false
	for name in names:
		picker.add_item(str(name))
	picker.select(ids.find(selected))
	picker.item_selected.connect(func(i): action("logistics_select", [key, ids[i]]), CONNECT_DEFERRED)
	parent.add_child(picker)

func render_infrastructure():
	section(center_content, "铁路基础设施 · 灾后重建")
	var links = hbox(center_content, 4)
	button(links, "铁路地图", "center_mode", ["map"])
	button(links, "物流", "center_mode", ["logistics"])
	var summary = card(center_content, GOLD)
	var closed = 0
	var damaged = 0
	var upgraded = 0
	for track in game.tracks.values():
		closed += 1 if int(track["condition"]) == 0 else 0
		damaged += 1 if int(track["condition"]) < 100 else 0
		upgraded += 1 if int(track["tier"]) > 1 else 0
	label(summary, "全网 %d段 · 受损%d · 中断%d · 已加固%d" % [game.tracks.size(), damaged, closed, upgraded], 16, GOLD)
	label(summary, "冰雨每轮首次覆盖线路时损伤一次；完好度≤70降速、≤30进一步降速、0中断。关键骨干至少保持15%，但冰雨仍然致命。", 13, MUTED)
	var ids = game.world_stations.keys()
	if not infrastructure_city in ids:
		infrastructure_city = game.station["id"]
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		picker.add_item(game.world_stations[id]["name"])
	picker.select(ids.find(infrastructure_city))
	picker.item_selected.connect(func(i): action("open_infrastructure", [ids[i]]), CONNECT_DEFERRED)
	center_content.add_child(picker)
	section(center_content, "相邻铁路 · 交货站：" + game.world_stations[infrastructure_city]["name"])
	for edge in game.world.adjacent(infrastructure_city):
		var key = Infra.key(infrastructure_city, edge["id"])
		var track = game.rail_status(key)
		var panel = card(center_content, BAD if int(track["condition"]) <= 30 else STROKE)
		label(panel, game.world_stations[edge["id"]]["name"] + (" · 保护骨干" if track["protected"] else ""), 16, GOLD)
		label(panel, "%s · 完好度%d%% · 冰雨受损事件%d次" % [Infra.TIERS[track["tier"]]["name"], track["condition"], track["events"]], 14, ACCENT if int(track["condition"]) > 70 else BAD)
		var bar = ProgressBar.new()
		bar.max_value = 100
		bar.value = track["condition"]
		panel.add_child(bar)
		var duration = Infra.ticks(track)
		label(panel, "基础巡航 %d回合 · 当前有效巡航 %s" % [track["ticks"], "%d回合" % duration if duration > 0 else "中断"], 13, MUTED)
		var project = game.active_infrastructure(key)
		if not project.is_empty():
			render_infra_project(panel, project)
		else:
			for kind in Infra.options(track):
				var spec = Infra.WORKS[kind]
				label(panel, "%s · %s · %d施工回合" % [spec["name"], Data.amount_text(spec["needs"]), maxi(1, int(spec["turns"]) - (1 if game.has_facility(infrastructure_city, "maintenance") else 0))], 13)
				button(panel, "登记" + spec["name"], "start_infrastructure", [key, kind, infrastructure_city], game.can_start_infrastructure(key, kind, infrastructure_city))
	section(center_content, "车站公共设施")
	for kind in ["maintenance", "depot"]:
		var panel = card(center_content, ACCENT if game.has_facility(infrastructure_city, kind) else STROKE)
		var spec = Infra.WORKS[kind]
		label(panel, spec["name"], 17, GOLD)
		label(panel, "从该站登记的铁路工程施工时间-1回合（最低1）" if kind == "maintenance" else "独立60件物资仓储，可作为循环物流端点；不含电力，不提供列车冰雨避难。", 13, MUTED)
		var key = infrastructure_city + ":" + kind
		var project = game.active_infrastructure(key)
		if game.has_facility(infrastructure_city, kind):
			label(panel, "已建成 · 可使用", 14, ACCENT)
			if kind == "depot":
				render_public_depot(panel, infrastructure_city)
		elif not project.is_empty():
			render_infra_project(panel, project)
		else:
			label(panel, Data.amount_text(spec["needs"]) + " · %d回合" % spec["turns"], 13)
			button(panel, "登记建设", "start_infrastructure", [key, kind, infrastructure_city], game.can_start_infrastructure(key, kind, infrastructure_city))
	section(center_content, "全网工程")
	for project in game.infrastructure_projects:
		var row = card(center_content)
		label(row, "#%d · %s · %s" % [project["id"], Infra.WORKS[project["kind"]]["name"], game.world_stations[project["site"]]["name"]], 14)
		label(row, "已完成" if project["state"] == "completed" else ("等待材料" if project["state"] == "materials" else ("冰雨停工" if project["paused"] else "施工中") + " · 剩%d回合" % project["work_left"]), 13, ACCENT)
		if project["state"] != "completed":
			button(row, "查看工程", "open_infrastructure", [project["site"]])

func render_infra_project(panel: Node, project: Dictionary):
	label(panel, "#%d · %s · 交货站 %s" % [project["id"], Infra.WORKS[project["kind"]]["name"], game.world_stations[project["site"]]["name"]], 14, GOLD)
	if project["state"] == "materials":
		for item in project["needs"]:
			var need = Infra.remaining(project, item)
			var row = hbox(panel)
			label(row, "%s %d/%d · 车载%d" % [Data.item_name(item), int(project["needs"][item]) - need, project["needs"][item], game.stock(item)], 13)
			spacer(row)
			if need > 0:
				var qty = mini(need, game.stock(item))
				button(row, "投入%d" % maxi(1, qty), "contribute_infrastructure", [project["id"], item, qty], game.can_contribute_infrastructure(project["id"], item, qty))
				button(panel, "计划生产：" + Data.item_name(item), "open_plan", [project["site"], Infra.request_id(project, item)])
		if project["delivered"].is_empty():
			button(panel, "取消未投入工程", "cancel_infrastructure", [project["id"]], game.phase != "ended")
	else:
		label(panel, "%s · 剩余%d/%d安全施工回合" % ["冰雨停工" if project["paused"] else "自治施工", project["work_left"], project["work_total"]], 14, BAD if project["paused"] else ACCENT)
		var bar = ProgressBar.new()
		bar.max_value = project["work_total"]
		bar.value = int(project["work_total"]) - int(project["work_left"])
		panel.add_child(bar)
	label(panel, "只能在登记的交货站投入材料；资金不结算，施工随世界时钟推进。", 12, MUTED)

func render_public_depot(panel: Node, city: String):
	label(panel, "中转库存 %d/%d" % [Infra.CAPACITY - game.depot_free(city), Infra.CAPACITY], 14, ACCENT)
	var ids = Data.RAW + Data.MATERIALS + Data.GOODS
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	for item in ids:
		picker.add_item("%s · 仓%d · 车%d" % [Data.item_name(item), game.depot_stock(city, item), game.stock(item)])
	picker.select(ids.find(depot_item))
	picker.item_selected.connect(func(i): action("depot_item", [ids[i]]), CONNECT_DEFERRED)
	panel.add_child(picker)
	for direction in [true, false]:
		var row = hbox(panel, 4)
		label(row, "列车→仓库" if direction else "仓库→列车", 13)
		for qty in [1, 5, 10]:
			button(row, str(qty), "depot_transfer", [city, depot_item, qty, direction], game.can_depot_transfer(city, depot_item, qty, direction))
	button(panel, "配置循环物流", "center_mode", ["logistics"])

func render_rail_plan(parent: Node, target: String, details: bool = false):
	var plan = game.rail_plan(target)
	if not plan["found"]:
		label(parent, "未来28回合未找到可通行的安全路径；重新选择目标、速度或等待安全窗口。", 13, BAD)
		return
	label(parent, "预计 %d回合抵达 · 安全等待%d回合" % [plan["eta"], plan["waits"]], 15, ACCENT)
	if details:
		for step in plan["actions"]:
			var name = game.world_stations[step["to"]]["name"]
			label(parent, "%d→%d · %s %s" % [step["departure"], step["arrival"], "等待于" if step["kind"] == "wait" else "驶往", name], 12, MUTED)
	if game.phase == "station" and not plan["actions"].is_empty():
		var first = plan["actions"][0]
		var title = "安全等待1回合" if first["kind"] == "wait" else "执行下一段：" + game.world_stations[first["to"]]["name"]
		button(parent, title, "follow_rail_plan", [target], true, true)
	if details:
		label(parent, "按当前牵引模式和时钟搜寻；只保证天气采样安全，不保证乘员温度、订单期限或市场库存。每次仅执行一个动作。", 12, MUTED)

func render_network():
	section(center_content, "区域产业分工 · 铁路供应链")
	var nav = hbox(center_content)
	button(nav, "铁路地图", "center_mode", ["map"])
	button(nav, "循环物流", "center_mode", ["logistics"])
	label(center_content, "各城邦保持自治；专业地区的同类原料采掘+1，相关库存上限+4，Lv.2起同类工坊每轮+1批。", 13, MUTED)
	for zone in range(Regions.NAMES.size()):
		var region = card(center_content)
		label(region, Regions.NAMES[zone], 16, GOLD)
		for id in game.world_stations:
			var city = game.world_stations[id]
			if int(city["region"]) != zone:
				continue
			var row = hbox(region, 4)
			label(row, "%s · %s · Lv.%d" % [city["name"], Regions.NAMES_BY_INDUSTRY[city["specialty"]], city["development"]], 13)
			spacer(row)
			button(row, "需求", "open_economy", [id])
			button(row, "地图", "focus_city", [id])
	var panel = card(center_content, ACCENT)
	label(panel, "物资跨区流向", 17, GOLD)
	var ids = Data.RAW + Data.MATERIALS + Data.GOODS
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	for item in ids:
		picker.add_item(Data.item_name(item))
	picker.select(ids.find(network_item))
	picker.item_selected.connect(func(i): action("network_item", [ids[i]]), CONNECT_DEFERRED)
	panel.add_child(picker)
	var supplies = []
	var deficits = []
	for id in game.world_stations:
		var city = game.world_stations[id]
		var qty = game.market_available(id, network_item)
		var need = int(CityEconomy.requirements(city).get(network_item, {}).get("deficit", 0))
		if qty > 0:
			supplies.append({"city": id, "qty": qty, "price": game.market_quote(id, network_item, 1, true)})
		if need > 0:
			deficits.append({"city": id, "qty": need, "price": game.market_quote(id, network_item, 1, false)})
	supplies.sort_custom(func(a,b): return a["price"] < b["price"] if a["price"] != b["price"] else a["qty"] > b["qty"])
	deficits.sort_custom(func(a,b): return a["qty"] > b["qty"])
	section(panel, "可采购市场")
	for entry in supplies.slice(0, 5):
		label(panel, "%s · %d件 · 首件购%dC" % [game.world_stations[entry["city"]]["name"], entry["qty"], entry["price"]], 13)
	if supplies.is_empty():
		label(panel, "暂无可采购库存；可从据点生产或地表采集。", 13, BAD)
	section(panel, "工业与民生缺口")
	for entry in deficits.slice(0, 5):
		label(panel, "%s · 缺%d件 · 首件售%dC" % [game.world_stations[entry["city"]]["name"], entry["qty"], entry["price"]], 13)
	if deficits.is_empty():
		label(panel, "当前暂无明确需求缺口。", 13, MUTED)
	section(panel, "当前价差机会（最多5件/趟）")
	var offers = game.trade_opportunities(network_item)
	for offer in offers:
		var line = card(panel)
		label(line, "%s → %s" % [game.world_stations[offer["source"]]["name"], game.world_stations[offer["target"]]["name"]], 14, ACCENT)
		label(line, "%d件 · 采购%dC / 售%dC · 毛价差%dC · 理论运输%d回合" % [offer["qty"], offer["buy"], offer["sell"], offer["margin"], offer["ticks"]], 13)
		button(line, "配置市场运输", "market_route", [offer["source"], offer["target"], network_item, offer["qty"], offer["max_buy"], offer["min_sell"]], game.phase != "ended")
	if offers.is_empty():
		label(panel, "此刻无正价差路线；可改用其他物资或接工业合同。", 13, MUTED)
	label(panel, "价格仅为当前市场快照，不锁定库存与交易报价；需要实际驾车抵达后按价格条件装卸。", 12, MUTED)

func render_logistics():
	section(center_content, "铁路物流 · 循环转运")
	label(center_content, "列车货舱 %d/%d · 独立在途货物 %d" % [game.cargo_used(), game.cargo_capacity(), game.freight_onboard()], 17, ACCENT)
	label(center_content, "可连接城邦市场、自有地下据点和公共中转仓库。安全到站按价格限额自动装卸，消耗真实资金和货物；仍由你驾驶，不会跳过冰雨。", 13, MUTED)
	var nav = hbox(center_content)
	button(nav, "执行本站装卸", "service_logistics", [], game.phase == "station", true)
	button(nav, "区域供需", "center_mode", ["network"])
	var form = card(center_content, GOLD)
	label(form, "新建循环运输", 18, GOLD)
	logistics_picker(form, "始发类型", "source_kind", ["market", "base", "depot"], ["城邦市场采购", "自有据点提货", "中转仓库提货"], logistics_source_kind)
	logistics_picker(form, "目的类型", "target_kind", ["market", "base", "depot"], ["城邦市场出售", "自有据点入库", "中转仓库入库"], logistics_target_kind)
	var source_ids = game.world_stations.keys() if logistics_source_kind == "market" else (game.outposts.keys() if logistics_source_kind == "base" else game.depots.keys())
	var target_ids = game.world_stations.keys() if logistics_target_kind == "market" else (game.outposts.keys() if logistics_target_kind == "base" else game.depots.keys())
	if source_ids.is_empty() or target_ids.is_empty():
		label(form, "选定的据点或公共仓库类型尚无可用设施。", 14, BAD)
	else:
		if not logistics_source in source_ids:
			logistics_source = game.station["id"] if game.station["id"] in source_ids else source_ids[0]
		if not logistics_target in target_ids or logistics_target == logistics_source:
			logistics_target = target_ids[0]
			for id in target_ids:
				if id != logistics_source:
					logistics_target = id
					break
		var names = []
		for id in source_ids:
			names.append(game.world_stations[id]["name"])
		logistics_picker(form, "始发城邦", "source", source_ids, names, logistics_source)
		names = []
		for id in target_ids:
			names.append(game.world_stations[id]["name"])
		logistics_picker(form, "目的城邦", "target", target_ids, names, logistics_target)
		var items = Data.RAW + Data.MATERIALS + Data.GOODS
		var item_names = []
		for id in items:
			item_names.append(Data.item_name(id))
		logistics_picker(form, "货物", "item", items, item_names, logistics_item)
		var quantities = []
		for n in range(1, 31):
			quantities.append(n)
		logistics_picker(form, "每趟目标件数", "qty", quantities, quantities, logistics_qty)
		for entry in [["market", logistics_source_kind, "最高单件买价", "max_buy", logistics_max_buy], ["market", logistics_target_kind, "最低单件卖价", "min_sell", logistics_min_sell]]:
			if entry[0] == entry[1]:
				var row = hbox(form)
				label(row, "%s %dC" % [entry[2], entry[4]], 14)
				spacer(row)
				for delta in [-5, -1, 1, 5]:
					button(row, "%+d" % delta, "logistics_select", [entry[3], delta])
		label(form, "源可供 %d · 目的剩余容量 %d" % [game.shipment_source_available(logistics_source, logistics_source_kind, logistics_item), game.shipment_target_space(logistics_target, logistics_target_kind, logistics_item)], 13, MUTED)
		var args = [logistics_source, logistics_target, logistics_item, logistics_qty, logistics_source_kind, logistics_target_kind, logistics_max_buy, logistics_min_sell]
		button(form, "建立运输计划（授权到站自动装卸）", "create_shipment", args, game.callv("can_create_shipment", args), true)
	section(center_content, "运输清单")
	for plan in game.shipments:
		var panel = card(center_content, ACCENT if plan["enabled"] else STROKE)
		label(panel, "#%d · %s ×%d / 趟 · %s" % [plan["id"], Data.item_name(plan["item"]), plan["qty"], "运行中" if plan["enabled"] else "暂停"], 16, GOLD)
		label(panel, "%s[%s] → %s[%s]" % [game.world_stations[plan["source"]]["name"], "市场" if plan["source_kind"] == "market" else ("据点" if plan["source_kind"] == "base" else "仓库"), game.world_stations[plan["target"]]["name"], "市场" if plan["target_kind"] == "market" else ("据点" if plan["target_kind"] == "base" else "仓库")], 14)
		label(panel, "在途 %d/%d · 累计交付 %d · 完成装运%d次 · %s" % [plan["onboard"], plan["qty"], plan["delivered"], plan["trips"], plan["status"]], 13, MUTED)
		if plan["source_kind"] == "market" or plan["target_kind"] == "market":
			label(panel, "累计采购%dC · 销售%dC · 净贸易现金%dC（含未售货物）" % [plan["spent"], plan["earned"], int(plan["earned"]) - int(plan["spent"])], 13, ACCENT)
		if plan["source_kind"] == "market":
			var row = hbox(panel)
			label(row, "最高买价 %dC" % plan["max_buy"], 13)
			button(row, "−", "set_shipment_prices", [plan["id"], int(plan["max_buy"]) - 1, plan["min_sell"]], int(plan["max_buy"]) > 1)
			button(row, "+", "set_shipment_prices", [plan["id"], int(plan["max_buy"]) + 1, plan["min_sell"]], int(plan["max_buy"]) < 100)
		if plan["target_kind"] == "market":
			var row = hbox(panel)
			label(row, "最低卖价 %dC" % plan["min_sell"], 13)
			button(row, "−", "set_shipment_prices", [plan["id"], plan["max_buy"], int(plan["min_sell"]) - 1], int(plan["min_sell"]) > 1)
			button(row, "+", "set_shipment_prices", [plan["id"], plan["max_buy"], int(plan["min_sell"]) + 1], int(plan["min_sell"]) < 100)
		var target = plan["target"] if int(plan["onboard"]) > 0 else plan["source"]
		label(panel, "下一目标：" + game.world_stations[target]["name"], 14, ACCENT)
		var row = hbox(panel, 4)
		button(row, "地图", "focus_city", [target])
		button(row, "暂停" if plan["enabled"] else "启用", "toggle_shipment", [plan["id"]], game.phase != "ended")
		button(row, "取消并释放货物", "cancel_shipment", [plan["id"]], game.phase == "station")
		if plan["enabled"]:
			render_rail_plan(panel, target)
	if game.shipments.is_empty():
		label(center_content, "暂无运输计划。", 14, MUTED)

func render_city_scene(parent: Node, city: Dictionary):
	var scene = preload("res://scripts/city_view.gd").new()
	scene.name = "CityPanorama"
	scene.setup(city)
	parent.add_child(scene)
	var d = scene.district
	label(parent, "%s · %s · 开工 %d/%d · 当前合同 %d" % [city.region_name, d.recovery, d.active, city.products.size(), d.orders], 14, ACCENT)
	label(parent, "左起为地标、住宅、工坊和市场。亮窗表示入住比例，摊位与货车表示合同需求。", 12, MUTED)
	if d.required > 0:
		label(parent, "在建 · %s  %d/%d" % [Development.current(city).name, d.delivered, d.required], 14, GOLD)
	if not city.development_completed.is_empty():
		label(parent, "已建成 · " + " / ".join(city.development_completed), 14, ACCENT)
	if city.survival.last_tick >= 0:
		label(parent, "第 %d 回合 · 采集 %d 件 · 工坊产出 %s" % [city.survival.last_tick, d.extracted, Data.amount_text(d.output) if not d.output.is_empty() else "暂无"], 13, MUTED)
	if city.has("departure_snapshot"):
		label(parent, game.city_changes(city), 14, GOLD)
	var quotes = game.city_snapshot(city).quotes
	var prior = city.get("departure_snapshot", {}).get("quotes", {})
	var offers: Array[String] = []
	for item in quotes:
		var delta = " (%+d)" % (quotes[item] - prior[item]) if prior.has(item) else ""
		offers.append("%s %dC%s ×%d" % [Data.item_name(item), quotes[item], delta, game.market_available(city.id, item)])
	label(parent, "本地货源 · 首件买价（较上次离站）× 可购数量", 13, GOLD)
	label(parent, " / ".join(offers) if not offers.is_empty() else "暂无可购本地产品", 13, MUTED)

func render_development():
	section(center_content, "区域发展 · 独立城邦")
	label(center_content, "各城邦自主经营；玩家在实际停靠时投入建设物资，逐级解锁产业和提高产能。建设物资无贸易收入，完成里程碑获得2声望。", 13, MUTED)
	if not game.world_stations.has(development_city):
		development_city = game.station["id"]
	var ids = game.world_stations.keys()
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		var city = game.world_stations[id]
		picker.add_item("%s · 等级%d/4" % [city["name"], city["development"]])
	picker.select(ids.find(development_city))
	picker.item_selected.connect(func(i): action("open_development", [ids[i]]), CONNECT_DEFERRED)
	center_content.add_child(picker)
	var city = game.world_stations[development_city]
	var top = card(center_content, GOLD)
	label(top, city["name"], 22, GOLD)
	label(top, "%s · 发展等级 %d/4 · 人口 %d/%d" % [city["city_type"], city["development"], city["population"], Survival.housing(city)], 15, ACCENT)
	render_city_scene(top, city)
	label(top, "每完成阶段增加50居住容量；人口随实际民生供给增长，不再自动增加。", 13, MUTED)
	var products = []
	for item in city["products"]:
		products.append(Data.item_name(item))
	label(top, "当前产业：" + " / ".join(products), 13, MUTED)
	var links = hbox(top)
	button(links, "铁路地图", "focus_city", [development_city])
	button(links, "产业需求", "open_economy", [development_city])
	if development_city == Development.CAPITAL:
		button(links, "科研中心", "center_mode", ["research"])
	var stages = Development.route(city)
	for index in range(stages.size()):
		var stage = stages[index]
		var completed = int(city["development"]) > index + 1
		var current = int(city["development"]) == index + 1
		var panel = card(center_content, ACCENT if current else STROKE)
		label(panel, "等级 %d · %s · %s" % [index + 2, stage["name"], "已完成" if completed else ("建设中" if current else "待解锁")], 17, GOLD if current else MUTED)
		label(panel, stage["desc"], 13)
		var unlock = []
		for item in stage["unlock"]:
			unlock.append(Data.item_name(item))
		label(panel, "收益：人口增长、采掘/电力/市场吞吐提升" + (" · 新产业：" + " / ".join(unlock) if not unlock.is_empty() else ""), 13, ACCENT)
		if current:
			for item in stage["needs"]:
				var qty = int(stage["needs"][item])
				var need = game.development_remaining(development_city, item)
				var row = hbox(panel)
				label(row, "%s %d/%d · 车载 %d" % [Data.item_name(item), qty - need, qty, game.stock(item)], 14)
				spacer(row)
				if need > 0:
					var partial = mini(need, game.stock(item))
					button(row, "投入1", "contribute_development", [development_city, item, 1], game.can_contribute_development(development_city, item, 1))
					if partial > 1:
						button(row, "投入%d" % partial, "contribute_development", [development_city, item, partial], game.can_contribute_development(development_city, item, partial))
					button(panel, "规划生产：" + Data.item_name(item), "open_plan", [development_city, game.development_request_id(development_city, item)])
			if development_city != game.station["id"] or game.phase != "station":
				label(panel, "远程可制定生产计划，建设货物必须由列车实际运抵。", 13, MUTED)
		elif not completed:
			label(panel, "建设需求：" + Data.amount_text(stage["needs"]), 13, MUTED)
	section(center_content, "区域进度")
	label(center_content, "繁荣需要等级 3 以上、健康与稳定度均达 85，且最近有工坊产出。健康或稳定度低于 40 标为危机。", 13, MUTED)
	for region in range(Regions.NAMES.size()):
		var population = 0
		var active = 0
		var orders = 0
		for node in game.world_stations.values():
			if node.region == region:
				var district = Development.district(node)
				population += district.population
				active += district.active
				orders += district.orders
		label(center_content, "%s · %d 人 · %d 间开工 · %d 份合同" % [Regions.NAMES[region], population, active, orders], 13, ACCENT)
	for id in ids:
		var other = game.world_stations[id]
		var row = hbox(center_content)
		label(row, "%s · Lv.%d · %s · %s" % [other["name"], other["development"], Development.district(other).recovery, game.city_development(id).get("name", "发展完成")], 13)
		spacer(row)
		button(row, "查看", "open_development", [id])

func research_requirements(panel: Node, id: String):
	label(panel, "首府 Lv.%d · %dC · %d回合" % [game.research_required_level(id), game.research_price(id), game.research_duration(id)], 13, MUTED)
	label(panel, "投入：" + Data.amount_text(game.research_materials(id)), 13, MUTED)

func render_research():
	section(center_content, "曙光联邦首府 · 科研中心")
	var capital = game.world_stations[Development.CAPITAL]
	label(center_content, "首府等级 %d/4 · 科研由首府自主完成；须实际到站提交物资与资金，项目随后随世界时间推进。提升首府可开放节能工艺并缩短研发。", 14, MUTED)
	button(center_content, "首府发展路线", "open_development", [Development.CAPITAL], true, true)
	if not game.research_project.is_empty():
		var panel = card(center_content, ACCENT)
		var id = game.research_project["id"]
		var name = Data.TECHS[id]["name"] if Data.TECHS.has(id) else Data.MODULES[id]["name"] + " 制造许可"
		label(panel, "正在研发：" + name, 17, GOLD)
		var bar = ProgressBar.new()
		bar.max_value = game.research_project["total"]
		bar.value = int(game.research_project["total"]) - int(game.research_project["remaining"])
		panel.add_child(bar)
		label(panel, "剩余 %d 回合 · 完成后全局解锁" % game.research_project["remaining"], 14, ACCENT)
	elif game.phase != "station" or game.station["id"] != Development.CAPITAL:
		label(center_content, "当前不在首府，科研可继续计时；新项目需抵达首府才可启动。", 13, GOLD)
	for id in Data.MODULES:
		var spec = Data.MODULES[id]
		var panel = card(center_content, spec["color"])
		label(panel, spec["name"] + " · " + spec["tag"], 16, spec["color"])
		label(panel, spec["desc"], 13, MUTED)
		if game.unlocked_blueprints.has(id):
			label(panel, "制造许可已获得", 13, ACCENT)
		else:
			research_requirements(panel, id)
			button(panel, "启动制造许可科研", "research_blueprint", [id], game.can_research(id))
	for id in Data.TECHS:
		var spec = Data.TECHS[id]
		var panel = card(center_content, GOLD)
		label(panel, spec["name"], 16, GOLD)
		label(panel, spec["desc"], 13, MUTED)
		research_requirements(panel, id)
		label(panel, "需2点声望" if spec["module"] == "locomotive" else "需对应制造许可及2点声望", 12, MUTED)
		button(panel, "已研究" if game.unlocked_techs.has(id) else "启动科研", "research_blueprint", [id], game.can_research(id))

func base_city_changed(index: int, ids: Array):
	selected_base_city = str(ids[index])
	selected_base_uid = -1
	refresh(true)

func base_build_changed(index: int, ids: Array):
	selected_base_build = str(ids[index])
	refresh()

func base_module_selected(uid: int):
	selected_base_uid = uid
	refresh()

func base_module_placed(uid: int, room: int, pos: Vector2i):
	game.outpost_place(selected_base_city, uid, room, pos)
	refresh()

func base_recipe_changed(index: int, uid: int):
	game.outpost_recipe(selected_base_city, uid, index)
	refresh()

func base_material_changed(index: int, uid: int):
	game.outpost_material(selected_base_city, uid, index - 1)
	refresh()

func render_outpost():
	if not game.world_stations.has(selected_base_city):
		selected_base_city = game.station["id"]
	var city = game.world_stations[selected_base_city]
	var box = card(center_content, ACCENT)
	var ids = game.outposts.keys()
	if not ids.has(selected_base_city):
		ids.append(selected_base_city)
	var picker = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		picker.add_item(game.world_stations[id]["name"] + (" · 已购" if game.outposts.has(id) else " · 待购"))
	picker.select(ids.find(selected_base_city))
	picker.item_selected.connect(Callable(self, "base_city_changed").bind(ids))
	box.add_child(picker)
	var base = game.get_outpost(selected_base_city)
	var local = game.can_edit_outpost(selected_base_city)
	if base == null:
		label(box, "地下工业地块 · 8×4 格", 21, GOLD)
		label(box, "地价 %dC · 含3名当地工人和独立40电力容量；需要自行采购物料、设备和电力。" % city["land_price"], 14, MUTED)
		label(box, "地下工厂不受地表冰雨影响，但地面列车仍须撤离；购买不提供列车避难权限。", 14, MUTED)
		button(box, "购买地下空间 · %dC" % city["land_price"], "buy_outpost", [], selected_base_city == game.station["id"] and game.can_buy_outpost(), true)
		if selected_base_city != game.station["id"] or game.phase != "station":
			label(box, "必须实际停靠该城邦才能购买。", 13, GOLD)
		return
	base.editable = local
	label(box, "地下工厂 · %s" % city["name"], 20, GOLD)
	label(box, "仓储 %d/%d · 专业化：%s" % [base.cargo_used(), base.cargo_capacity(), INDUSTRY_NAMES[base.specialization]], 15, ACCENT)
	label(box, "指定产业的工业配方每批省1电力（最低1）；现场改造20C。", 13, MUTED)
	var specialty = OptionButton.new()
	var industries = INDUSTRY_NAMES.keys()
	for industry in industries:
		specialty.add_item(INDUSTRY_NAMES[industry])
	specialty.select(industries.find(base.specialization))
	specialty.disabled = not local or game.credits < 20
	specialty.item_selected.connect(func(i): action("specialize_outpost", [selected_base_city, industries[i]]), CONNECT_DEFERRED)
	box.add_child(specialty)
	button(box, "建立据点物流", "center_mode", ["logistics"])
	label(box, "工人 %d/3 · 电力 %d/%d · 上回合 %d 工业作业 · 累计 %d" % [base.allocated(), base.stock("power"), base.power_capacity(), base.last_jobs, base.total_jobs], 14, ACCENT)
	label(box, "现场管理：可制造、安装、调节配方、装卸货。" if local else "远程查看：工厂仍自动生产；需返回本站才能改装或调拨物资。", 13, MUTED)
	if not base.modules.has(selected_base_uid):
		selected_base_uid = -1
	var grid = CarriageGrid.new()
	grid.setup(base, 1, selected_base_uid, selected_font, true)
	grid.module_selected.connect(Callable(self, "base_module_selected"), CONNECT_DEFERRED)
	grid.placement_requested.connect(Callable(self, "base_module_placed"), CONNECT_DEFERRED)
	box.add_child(grid)
	label(box, "选中库存模块后点空格安装；已安装模块支持拖动与旋转。", 13, MUTED)
	for module in base.stored_modules():
		button(box, "%s #%d · 待安装" % [Data.MODULES[module["id"]]["name"], module["uid"]], "base_select", [module["uid"]], true, module["uid"] == selected_base_uid)
	if selected_base_uid > 0:
		var module = base.modules[selected_base_uid]
		var spec = Data.MODULES[module["id"]]
		var details = card(center_content, spec["color"])
		label(details, "%s #%d · %s" % [spec["name"], selected_base_uid, module["last"]], 16, spec["color"])
		var row = hbox(details)
		button(row, "旋转", "outpost_rotate", [selected_base_city, selected_base_uid], local and base.can_rotate(selected_base_uid))
		button(row, "拆卸", "outpost_uninstall", [selected_base_city, selected_base_uid], local and module["car_uid"] != -1)
		button(row, "取消选择", "base_select", [-1])
		if not spec["recipes"].is_empty():
			var workers = hbox(details)
			label(workers, "工人 %d/%d" % [module["workers"], spec["slots"]], 14)
			button(workers, "−", "outpost_workers", [selected_base_city, selected_base_uid, -1], local and module["workers"] > 0)
			button(workers, "+", "outpost_workers", [selected_base_city, selected_base_uid, 1], local and module["workers"] < spec["slots"] and base.allocated() < 3 and module["car_uid"] != -1)
			button(workers, "停用" if module["enabled"] else "启用", "outpost_enable", [selected_base_city, selected_base_uid], local)
			var recipes = OptionButton.new()
			recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for recipe in spec["recipes"]:
				recipes.add_item(recipe["name"] + " → " + Data.amount_text(recipe["output"]))
			recipes.select(module["recipe"])
			recipes.disabled = not local
			recipes.item_selected.connect(Callable(self, "base_recipe_changed").bind(selected_base_uid))
			details.add_child(recipes)
			var recipe = spec["recipes"][module["recipe"]]
			label(details, "耗电%d · 标准输入 %s" % [base.recipe_energy(recipe, module["id"], game.unlocked_techs), Data.amount_text(recipe["input"])], 13, MUTED)
			var plans = OptionButton.new()
			plans.add_item("自动用料")
			for plan in Data.material_plans(recipe):
				plans.add_item(plan["name"] + " · " + Data.amount_text(plan["input"]))
			plans.select(int(module["material_mode"]) + 1)
			plans.disabled = not local
			plans.item_selected.connect(Callable(self, "base_material_changed").bind(selected_base_uid))
			details.add_child(plans)
			if spec["role"] == "production":
				render_queue(details, module, selected_base_city, local)
	var workshop = card(center_content)
	label(workshop, "制造地下设备 · 使用据点库存", 16, GOLD)
	var build_ids = []
	for id in game.unlocked_blueprints:
		if Data.MODULES[id]["role"] in ["generator", "production", "storage"]:
			build_ids.append(id)
	if not build_ids.has(selected_base_build):
		selected_base_build = build_ids[0]
	var build_picker = OptionButton.new()
	for id in build_ids:
		build_picker.add_item(Data.MODULES[id]["name"] + " · " + Data.size_text(Data.MODULES[id]["size"]))
	build_picker.select(build_ids.find(selected_base_build))
	build_picker.item_selected.connect(Callable(self, "base_build_changed").bind(build_ids))
	workshop.add_child(build_picker)
	label(workshop, Data.module_cost_text(selected_base_build), 13, MUTED)
	button(workshop, "制造至模块库", "build_outpost_module", [selected_base_city, selected_base_build], game.can_build_outpost_module(selected_base_city, selected_base_build), true)
	var inventory_panel = card(center_content)
	label(inventory_panel, "独立仓储 · 列车 ↔ 据点", 16, ACCENT)
	var group = hbox(inventory_panel, 3)
	for i in range(RESOURCE_GROUPS.size()):
		button(group, RESOURCE_GROUPS[i].substr(0, 2), "base_group", [i], true, base_group == i)
	var items = RESOURCE_IDS[base_group].duplicate()
	if base_group == 2:
		items.append("power")
	for id in items:
		var row = hbox(inventory_panel, 3)
		var name_col = vbox(row, 0)
		name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(name_col, Data.item_name(id), 14)
		label(name_col, "车 %d | 地 %d" % [game.stock(id), base.stock(id)], 12, MUTED)
		for qty in [1, 5]:
			button(row, "入%d" % qty, "transfer", [selected_base_city, id, qty, true], game.can_transfer(selected_base_city, id, qty, true))
			button(row, "出%d" % qty, "transfer", [selected_base_city, id, qty, false], game.can_transfer(selected_base_city, id, qty, false))
