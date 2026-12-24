extends Control
const Data = preload("res://scripts/game_data.gd")
const RunState = preload("res://scripts/run_state.gd")
const TrainView = preload("res://scripts/train_view.gd")
const BG = Color("#101920")
const PANEL = Color("#1a252e")
const CARD = Color("#222f38")
const STROKE = Color("#35454e")
const TEXT = Color("#e1e8e9")
const MUTED = Color("#9eafb5")
const ACCENT = Color("#65d3c6")
const GOLD = Color("#e9b572")
const BAD = Color("#ec9491")

var game = RunState.new()
var selected_font: Font
var header_stats: Label
var header_sub: Label
var train
var left_content: VBoxContainer
var center_content: VBoxContainer
var right_content: VBoxContainer
var footer: Label
var scrolls: Array[ScrollContainer] = []

func _ready():
	build_theme()
	build_ui()
	game.start()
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
	t.set_stylebox("normal", "Button", box_style(Color("#2d414b"), Color("#4f6870"), 5, 6))
	t.set_stylebox("hover", "Button", box_style(Color("#3b5960"), ACCENT, 5, 6))
	t.set_stylebox("pressed", "Button", box_style(Color("#28484a"), ACCENT, 5, 6))
	t.set_stylebox("disabled", "Button", box_style(Color("#222d33"), Color("#34434b"), 5, 6))
	t.set_stylebox("focus", "Button", box_style(Color(0, 0, 0, 0), ACCENT, 5, 1))
	t.set_stylebox("normal", "OptionButton", box_style(Color("#293b44"), STROKE, 5, 6))
	t.set_stylebox("hover", "OptionButton", box_style(Color("#3a5058"), ACCENT, 5, 6))
	t.set_stylebox("pressed", "OptionButton", box_style(Color("#28484a"), ACCENT, 5, 6))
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
		b.add_theme_stylebox_override("normal", box_style(Color("#26574f"), ACCENT, 5, 6))
		b.add_theme_color_override("font_color", Color("#e2fff9"))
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

func create_column(parent: Node, title_text: String, minimum: float, ratio: float) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = minimum
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	parent.add_child(panel)
	var wrap = vbox(panel)
	label(wrap, title_text, 19, ACCENT)
	separator(wrap)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(scroll)
	scrolls.append(scroll)
	var content = vbox(scroll, 8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return content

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
	var header = hbox(root, 16)
	var logo = vbox(header, 1)
	label(logo, "列车工厂", 28, Color("#e5eadf"), false)
	header_sub = label(logo, "TRAIN FACTORY V0.3  /  工业贸易远征", 13, GOLD, false)
	spacer(header)
	header_stats = label(header, "", 17, TEXT, false)
	header_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button(header, "重新开局", "start", [], true)
	train = TrainView.new()
	train.custom_minimum_size.y = 147
	train.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(train)
	var body = hbox(root, 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_content = create_column(body, "01  站点 / 路线", 310.0, 1.0)
	center_content = create_column(body, "02  列车 / 生产", 460.0, 1.55)
	right_content = create_column(body, "03  市场 / 蓝图", 335.0, 1.12)
	var log_panel = PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", box_style(Color("#151e25"), STROKE, 6, 7))
	log_panel.custom_minimum_size.y = 72
	root.add_child(log_panel)
	var log_box = vbox(log_panel, 2)
	label(log_box, "列车日志", 13, GOLD)
	footer = label(log_box, "", 13, MUTED)
	footer.custom_minimum_size.y = 38

func clear_content(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func action(method: String, args: Array):
	var before = game.phase
	game.callv(method, args)
	refresh(before != game.phase or method in ["start", "fulfill", "choose_blueprint", "build_car"])

func recipe_changed(recipe_index: int, car_index: int):
	game.set_recipe(car_index, recipe_index)
	refresh()

func material_mode_changed(selection: int, car_index: int):
	# Dropdown index 0 is automatic; all following entries select an exact plan.
	game.set_material_mode(car_index, selection - 1)
	refresh()

func refresh(reset_scroll: bool = false):
	var old_scroll: Array = []
	for s in scrolls:
		old_scroll.append(0 if reset_scroll else s.scroll_vertical)
	clear_content(left_content)
	clear_content(center_content)
	clear_content(right_content)
	var phase_text = "停靠 / 采集"
	if game.phase == "travel":
		phase_text = "行驶 / 生产"
	elif game.phase == "ended":
		phase_text = "远征结算"
	header_sub.text = "TRAIN FACTORY V0.3  /  %s" % phase_text
	header_stats.text = "信用点 %dC      燃料 %d      工人 %d/%d      声望 %d/%d      航段 %d/%d" % [
		game.credits, game.stock("fuel"), game.allocated(), game.crew, game.rep, RunState.GOAL_REP, game.legs, RunState.MAX_LEGS]
	var scene_title = "停靠：%s · %s" % [game.station.get("name", ""), game.station.get("kind", "")]
	if game.phase == "travel":
		scene_title = "驶向 %s  |  %d/%d 行驶回合" % [game.destination["name"], game.distance - game.remaining, game.distance]
	elif game.phase == "ended":
		scene_title = game.last_order + "  /  " + game.end_reason
	train.update_train(game.cars, game.phase == "travel", scene_title, selected_font)
	render_left()
	render_center()
	render_right()
	var recent: Array[String] = []
	for i in range(mini(3, game.log.size())):
		recent.append("› " + game.log[i])
	footer.text = "\n".join(recent)
	call_deferred("restore_scrolls", old_scroll)

func restore_scrolls(values: Array):
	for i in range(mini(values.size(), scrolls.size())):
		scrolls[i].scroll_vertical = int(values[i])

func render_left():
	if game.phase == "ended":
		var summary = card(left_content, GOLD)
		label(summary, game.last_order, 23, GOLD)
		label(summary, game.end_reason, 16)
		label(summary, "探索航段：%d  /  最终声望：%d" % [game.legs, game.rep], 15, MUTED)
		button(summary, "开始新远征", "start", [], true, true)
	elif game.phase == "travel":
		var travel = card(left_content, ACCENT)
		label(travel, game.destination["name"], 22)
		label(travel, "剩余 %d / %d 回合 · 每回合消耗 1 燃料" % [game.remaining, game.distance], 15, GOLD)
		var bar = ProgressBar.new()
		bar.max_value = game.distance
		bar.value = game.distance - game.remaining
		bar.show_percentage = false
		bar.custom_minimum_size.y = 13
		travel.add_child(bar)
		label(travel, "每名已分配工人尝试执行一次所选配方；自动替代会优先用标准材料，再尝试备选方案。可在回合间调整。", 14, MUTED)
		button(travel, "推进 1 回合", "step", [], true, true)
		button(travel, "连续行驶至下一站", "run_to_station", [], true)
		var order = game.destination["order"]
		label(travel, "目的地订单：%s ×%d" % [Data.item_name(order["item"]), order["qty"]], 16, ACCENT)
		label(travel, "当前持有 %d  /  交付奖励 %dC +%d 声望" % [game.stock(order["item"]), order["pay"], order["rep"]], 14, MUTED)
	else:
		var st = card(left_content)
		label(st, game.station["name"], 21)
		label(st, game.station["kind"] + "  ·  " + game.station["desc"], 14, MUTED)
		label(st, "可采集行动  %d 次（每次最多 3 件）" % game.gather_left, 15, GOLD)
		for id in game.station["deposits"]:
			var row = hbox(st)
			label(row, "%s  ×%d" % [Data.item_name(id), game.station["deposits"][id]], 15)
			button(row, "采集", "collect", [id], game.gather_left > 0 and int(game.station["deposits"][id]) > 0)
		section(left_content, "前方路线")
		if game.initial_draft:
			label(left_content, "先在右侧选择初始车厢蓝图。", 14, GOLD)
		elif not game.draft.is_empty():
			label(left_content, "订单奖励已获得，请先选择新蓝图再出发。", 14, GOLD)
		elif game.routes.is_empty():
			label(left_content, "旅程已到最后一站。请完成订单或结束远征。", 14, GOLD)
		if game.cars.size() == 1 and not game.pending_blueprints().is_empty():
			label(left_content, "建议先在中栏建造首节生产车厢。起始建材已补给。", 14, GOLD)
		for i in range(game.routes.size()):
			var route = game.routes[i]
			var target = route["station"]
			var route_card = card(left_content, STROKE)
			label(route_card, "%s · %s" % [route["label"], target["name"]], 16)
			var order = target["order"]
			label(route_card, "需求：%s ×%d  /  奖励 %dC" % [Data.item_name(order["item"]), order["qty"], order["pay"]], 14, ACCENT)
			var deposits: Array[String] = []
			for id in target["deposits"]:
				deposits.append(Data.item_name(id))
			label(route_card, "资源：%s\n行驶 %d 回合 · 预计燃料 %d" % ["、".join(deposits), route["ticks"], route["ticks"]], 13, MUTED)
			var enabled = game.can_depart(i)
			button(route_card, "驶向此站", "depart", [i], enabled, true)
			if game.stock("fuel") < int(route["ticks"]):
				label(route_card, "燃料不足，请在右侧市场购买。", 13, BAD)
	if game.phase != "ended":
		section(left_content, "库存")
		var inventory_card = card(left_content)
		var grid = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 9)
		grid.add_theme_constant_override("v_separation", 5)
		inventory_card.add_child(grid)
		for id in Data.ITEMS:
			var amount = game.stock(id)
			var item_color = TEXT if amount > 0 else MUTED
			if amount > 0 and Data.ADVANCED_GOODS.has(id):
				item_color = GOLD
			label(grid, "%s  %d" % [Data.item_name(id), amount], 14, item_color)
		if game.phase == "station":
			button(left_content, "结束本次远征", "end", [false, "列车长选择撤离，本次远征结束。"], true)

func render_center():
	var crew_card = card(center_content)
	var topline = hbox(crew_card)
	label(topline, "工人：%d 已分配 / %d" % [game.allocated(), game.crew], 18)
	button(topline, "招募 +1 · 30C", "hire", [], game.phase == "station" and game.credits >= 30 and game.crew < RunState.MAX_CREW)
	label(crew_card, "车厢从前向后生产；上一节当回合产出的材料可以被下一节使用。", 14, MUTED)
	render_construction()
	for i in range(game.cars.size()):
		var car_value = game.cars[i]
		var spec = Data.CARS[car_value["id"]]
		var box = card(center_content, spec["color"])
		var title_row = hbox(box, 6)
		label(title_row, "%02d  %s" % [i + 1, spec["name"]], 19, spec["color"])
		button(title_row, "↑", "move_car", [i, -1], game.phase == "station" and i > 0)
		button(title_row, "↓", "move_car", [i, 1], game.phase == "station" and i < game.cars.size() - 1)
		label(box, spec["desc"], 14, MUTED)
		var workers = hbox(box)
		label(workers, "工人 %d / %d" % [car_value["workers"], spec["slots"]], 15)
		button(workers, "−", "adjust_worker", [i, -1], game.phase != "ended" and int(car_value["workers"]) > 0)
		button(workers, "+", "adjust_worker", [i, 1], game.phase != "ended" and int(car_value["workers"]) < int(spec["slots"]) and game.allocated() < game.crew)
		var options = OptionButton.new()
		options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.custom_minimum_size.y = 35
		for recipe in spec["recipes"]:
			options.add_item("%s  %s  →  %s" % [recipe["name"], "★".repeat(recipe["grade"]), Data.amount_text(recipe["output"])])
		options.select(int(car_value["recipe"]))
		options.disabled = game.phase == "ended"
		options.item_selected.connect(Callable(self, "recipe_changed").bind(i))
		box.add_child(options)
		render_material_plans(box, i)
		label(box, car_value["last"], 14, ACCENT if str(car_value["last"]).begins_with("执行") else MUTED)
	var capacity = card(center_content)
	label(capacity, "车厢编组 %d / %d" % [game.cars.size(), RunState.MAX_CARS], 16, GOLD)
	label(capacity, "蓝图可保留，建造受材料、信用点、可用工人及车厢上限约束。", 14, MUTED)

func render_material_plans(parent: Node, car_index: int):
	var recipe = game.recipe_for(car_index)
	var plans = Data.material_plans(recipe)
	var car = game.cars[car_index]
	var mode = int(car.get("material_mode", -1))
	label(parent, "每次产出：%s" % Data.amount_text(recipe["output"]), 15, ACCENT)
	var selector = OptionButton.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.custom_minimum_size.y = 34
	selector.add_item("自动替代 · 标准优先")
	for material_plan in plans:
		selector.add_item("指定：" + str(material_plan["name"]))
	selector.select(clampi(mode + 1, 0, plans.size()))
	selector.disabled = game.phase == "ended"
	selector.item_selected.connect(Callable(self, "material_mode_changed").bind(car_index))
	parent.add_child(selector)
	for plan_index in range(plans.size()):
		var material_plan = plans[plan_index]
		var missing = game.missing_materials(material_plan["input"])
		var prefix = "标准" if plan_index == 0 else "替代 " + str(plan_index)
		if mode == plan_index:
			prefix += " · 已指定"
		var detail = "%s · %s：%s" % [prefix, material_plan["name"], Data.amount_text(material_plan["input"])]
		if missing.is_empty():
			detail += "  [可用]"
		else:
			detail += "\n    缺少 " + Data.amount_text(missing)
		label(parent, detail, 13, ACCENT if missing.is_empty() else BAD)
	var preview = game.preview_production(car_index)
	var count = int(preview["count"])
	var workers = int(car["workers"])
	var forecast = "当前库存预计 %d / %d 次" % [count, workers]
	if count > 0:
		forecast += " · " + game.material_usage_text(recipe, preview["uses"])
	label(parent, forecast + "\n（独立估算，未计前车的消耗和产出）", 13, MUTED if count == workers or workers == 0 else GOLD)

func render_construction():
	var pending = game.pending_blueprints()
	if pending.is_empty():
		return
	section(center_content, "已解锁 · 待建造")
	for id in pending:
		var spec = Data.CARS[id]
		var cost = Data.BUILD_COSTS[id]
		var project_card = card(center_content, spec["color"])
		label(project_card, spec["name"] + " · 建造方案", 18, spec["color"])
		label(project_card, "岗位 %d  |  %s" % [spec["slots"], spec["desc"]], 14, MUTED)
		var funds_ok = game.credits >= int(cost["credits"])
		label(project_card, "信用点 %d / %dC" % [game.credits, cost["credits"]], 14, ACCENT if funds_ok else BAD)
		for item_id in cost["materials"]:
			var wanted = int(cost["materials"][item_id])
			var owned = game.stock(item_id)
			var material_row = hbox(project_card)
			label(material_row, "%s  %d / %d" % [Data.item_name(item_id), owned, wanted], 14, ACCENT if owned >= wanted else BAD)
			if owned < wanted and game.phase == "station":
				var missing = wanted - owned
				var price = game.buy_price(item_id)
				var available = int(game.station["market"].get(item_id, 0))
				var qty = mini(missing, available)
				var afford = mini(qty, int(game.credits / price))
				if afford > 0:
					button(material_row, "补购%d · %dC" % [afford, afford * price], "buy", [item_id, afford])
		if game.phase == "travel":
			label(project_card, "蓝图已保留。抵达下一站后可施工。", 14, GOLD)
		elif game.phase == "station" and not game.build_shortfall(id).is_empty():
			label(project_card, "红色项目为缺少的建造物资。可以购买或在旅途中生产后再建。", 13, MUTED)
		button(project_card, "建造并加入列车", "build_car", [id], game.can_build(id), true)

func render_right():
	if game.phase == "travel":
		var flight = card(right_content)
		label(flight, "无线电交易预报", 20, ACCENT)
		var order = game.destination["order"]
		label(flight, "%s 的订单" % game.destination["name"], 17)
		label(flight, "%s ×%d" % [Data.item_name(order["item"]), order["qty"]], 21, GOLD)
		label(flight, "交付奖励 %dC / %d 声望" % [order["pay"], order["rep"]], 15)
		var held = game.stock(order["item"])
		label(flight, "已有 %d 件，%s" % [held, "可以交付" if held >= int(order["qty"]) else "尚缺 %d 件" % (int(order["qty"]) - held)], 15, ACCENT if held >= int(order["qty"]) else BAD)
		label(flight, "抵达站点后可完成交货、购买燃料与选择新蓝图。", 14, MUTED)
		return
	if game.phase == "ended":
		var result = card(right_content, GOLD)
		label(result, "远征结算", 22, GOLD)
		label(result, game.end_reason, 16)
		label(result, "信用点：%dC\n已建车厢：%d\n订单声望：%d / %d" % [game.credits, game.cars.size(), game.rep, RunState.GOAL_REP], 16)
		button(result, "重新开局", "start", [], true, true)
		return
	if not game.draft.is_empty():
		section(right_content, "蓝图三选一")
		label(right_content, "选择后解锁建造权限；可在中栏查看材料、补购并施工，也可以保留到以后。", 14, MUTED)
		for id in game.draft:
			var spec = Data.CARS[id]
			var draft_card = card(right_content, spec["color"])
			label(draft_card, spec["name"] + " · " + spec["tag"], 17, spec["color"])
			label(draft_card, "建造费用：" + Data.build_cost_text(id), 14, GOLD)
			for recipe in spec["recipes"]:
				var plans = Data.material_plans(recipe)
				label(draft_card, "%s  %s → %s" % ["★".repeat(recipe["grade"]), recipe["name"], Data.amount_text(recipe["output"])], 14)
				var plan_summaries: Array[String] = []
				for plan_index in range(plans.size()):
					var material_plan = plans[plan_index]
					plan_summaries.append("%s：%s" % ["标准" if plan_index == 0 else "替代", Data.amount_text(material_plan["input"])])
				label(draft_card, " / ".join(plan_summaries), 12, MUTED)
			button(draft_card, "解锁蓝图", "choose_blueprint", [id], true, true)
	else:
		var order = game.station["order"]
		section(right_content, "聚落订单")
		var order_card = card(right_content, GOLD)
		if order.is_empty():
			label(order_card, "起始站没有订单，选择下一站开始远征。", 15, MUTED)
		elif game.station["order_done"]:
			label(order_card, "订单已完成 · +2 声望", 16, ACCENT)
		else:
			var count = game.stock(order["item"])
			label(order_card, "%s ×%d" % [Data.item_name(order["item"]), order["qty"]], 20, GOLD)
			label(order_card, "现有 %d / %d · 奖励 %dC +%d 声望" % [count, order["qty"], order["pay"], order["rep"]], 14)
			button(order_card, "交付订单", "fulfill", [], count >= int(order["qty"]), true)
	section(right_content, "货物交易")
	var fuel_card = card(right_content, ACCENT)
	var fuel_row = hbox(fuel_card)
	label(fuel_row, "燃料  %d" % game.stock("fuel"), 16, GOLD)
	button(fuel_row, "买 1 · 5C", "buy", ["fuel", 1], game.credits >= game.buy_price("fuel") and int(game.station["market"].get("fuel", 0)) >= 1)
	button(fuel_row, "买 3 · 15C", "buy", ["fuel", 3], game.credits >= game.buy_price("fuel") * 3 and int(game.station["market"].get("fuel", 0)) >= 3)
	label(fuel_card, "本站燃料库存 %d" % int(game.station["market"].get("fuel", 0)), 13, MUTED)
	var market = card(right_content)
	label(market, "本站出售价格 / 库存与收购价格", 13, MUTED)
	for id in Data.ITEMS:
		if id == "fuel":
			continue
		var offer_stock = int(game.station["market"].get(id, 0))
		var own = game.stock(id)
		var row = hbox(market, 4)
		var name_cell = vbox(row, 0)
		name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(name_cell, "%s" % Data.item_name(id), 14, GOLD if Data.ADVANCED_GOODS.has(id) else TEXT)
		label(name_cell, "持有 %d · 可购 %d" % [own, offer_stock], 12, MUTED)
		var buy_c = game.buy_price(id)
		var sale = game.sell_price(id)
		button(row, "购%d" % buy_c, "buy", [id, 1], offer_stock > 0 and game.credits >= buy_c)
		button(row, "售%d" % sale, "sell", [id, 1], own > 0)
		button(row, "×3", "sell", [id, 3], own >= 3)
