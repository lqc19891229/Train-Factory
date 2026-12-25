extends Control
const Data = preload("res://scripts/game_data.gd")
const RunState = preload("res://scripts/run_state.gd")
const TrainView = preload("res://scripts/train_view.gd")
const WorldMapView = preload("res://scripts/world_map_view.gd")
const Weather = preload("res://scripts/weather.gd")
const CarriageGrid = preload("res://scripts/carriage_grid.gd")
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
var selected_car_uid: int = -1
var selected_module_uid: int = -1
var center_mode = "map"
var map_preview = 0
var selected_station_id = "start"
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
	header_sub = label(logo, "TRAIN FACTORY V0.8  /  冰雨逃亡", 13, GOLD, false)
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
	left_content = create_column(body, "01  站点 / 路线", 290.0, 1.0)
	center_content = create_column(body, "02  铁路地图 / 车厢", 510.0, 1.75)
	right_content = create_column(body, "03  市场 / 蓝图", 315.0, 1.12)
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
	var was_initial_draft = game.initial_draft
	if method == "select_car":
		select_car(int(args[0]))
		return
	if method == "select_module":
		select_module(int(args[0]))
		return
	if method == "left_mode":
		left_mode = str(args[0])
		refresh(true)
		return
	if method == "center_mode":
		center_mode = str(args[0])
		refresh()
		return
	if method == "show_icebreaker":
		module_build_id = "icebreaker"
		center_mode = "build"
		refresh()
		return
	if method == "map_preview":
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
	if method == "start":
		selected_car_uid = -1
		selected_module_uid = -1
		center_mode = "map"
		map_preview = 0
		selected_station_id = "start"
		left_mode = "station"
		module_build_id = "material"
		carriage_build_id = "standard"
	elif method == "choose_blueprint" and Data.MODULES.has(args[0]):
		module_build_id = str(args[0])
		center_mode = "map" if was_initial_draft else "build"
	elif method == "build_module" and int(result) > 0:
		selected_module_uid = int(result)
		center_mode = "module"
	elif method == "build_car" and int(result) > 0:
		selected_car_uid = int(result)
		if game.modules.has(selected_module_uid) and game.modules[selected_module_uid]["car_uid"] != -1:
			selected_module_uid = -1
		center_mode = "module"
	if method == "depart" and game.phase == "travel":
		selected_station_id = game.destination["id"]
		map_preview = 0
		center_mode = "map"
	if before == "travel" and game.phase == "station":
		selected_station_id = game.station["id"]
		left_mode = "goal" if game.final_station() else "station"
	refresh(before != game.phase or method in ["start", "fulfill", "choose_blueprint", "build_module", "build_car", "uninstall_module"])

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
	header_sub.text = "V0.8  ·  冻雨纪元 / %s" % phase_text
	header_stats.text = "%dC  ·  电力 %d/%d  ·  健康 %d%%  ·  %s %d/%d" % [
		game.credits, game.stock("power"), game.power_capacity(), game.crew_health, game.stage_name(), game.legs, RunState.MAX_LEGS]
	var scene_title = "停靠：%s · %s" % [game.station.get("name", ""), game.station.get("kind", "")]
	if game.phase == "travel":
		scene_title = "驶向 %s  |  %d/%d 行驶回合" % [game.destination["name"], game.distance - game.remaining, game.distance]
	elif game.phase == "ended":
		scene_title = game.last_order + "  /  " + game.end_reason
	train.update_train(game.cars, game.phase == "travel", scene_title, selected_font, game.current_weather(), game.icing)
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
	label(goal, "区域重建 · " + game.stage_name(), 17, GOLD)
	label(goal, "第 %d 航段 / %d · 新生铁路枢纽" % [game.legs, RunState.MAX_LEGS], 13, MUTED)
	var progress = ProgressBar.new()
	progress.max_value = RunState.MAX_LEGS
	progress.value = game.legs
	progress.show_percentage = false
	progress.custom_minimum_size.y = 8
	goal.add_child(progress)
	label(goal, "距目标至少 %d 段铁路 · 可绕行和返回，航段预算有限" % game.world.hops_to_goal(game.station["id"]), 12, MUTED)
	for id in Data.REBUILD_NEEDS:
		var needed = int(Data.REBUILD_NEEDS[id])
		var held = game.stock(id)
		label(goal, "%s  %d/%d" % [Data.item_name(id), held, needed], 14, ACCENT if held >= needed else GOLD)
	if game.final_station():
		button(goal, "交付重建清单 · 完成远征", "finish_rebuild", [], game.can_rebuild(), true)
	else:
		label(goal, "保留物资，到达终点后一次交付。普通订单提供信用点与蓝图。", 13, MUTED)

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
			label(box, "下一回合冰雨将覆盖本站，若不撤离则远征结束！", 14, BAD)
		elif game.has_safe_route() and not game.has_safe_route(game.clock + 1):
			label(box, "当前仍有安全路线，但再停留一回合后将全部封死。", 14, BAD)
		if weather["phase"] == Weather.WARNING:
			button(box, "查看撤离线路", "left_mode", ["routes"], true, true)
	else:
		label(box, "剩余牵引保留 %d 电力 · 供暖优先于工业" % game.remaining_traction(), 12, GOLD)

func render_left():
	if game.phase == "station":
		var tabs = hbox(left_content, 4)
		for tab in [["station", "采集"], ["routes", "路线"], ["goal", "重建"], ["inventory", "库存"]]:
			var control = button(tabs, tab[1], "left_mode", [tab[0]], true, left_mode == tab[0])
			control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if game.phase != "ended":
		render_weather(left_content)
	if game.phase == "ended":
		var summary = card(left_content, GOLD)
		label(summary, game.last_order, 23, GOLD)
		label(summary, game.end_reason, 16)
		label(summary, "探索航段：%d  /  最终声望：%d" % [game.legs, game.rep], 15, MUTED)
		button(summary, "开始新远征", "start", [], true, true)
	elif game.phase == "travel":
		var travel = card(left_content, ACCENT)
		label(travel, game.destination["name"], 22)
		label(travel, "剩余 %d / %d 回合 · 沿安全铁路行驶" % [game.remaining, game.distance], 15, GOLD)
		var bar = ProgressBar.new()
		bar.max_value = game.distance
		bar.value = game.distance - game.remaining
		bar.show_percentage = false
		bar.custom_minimum_size.y = 13
		travel.add_child(bar)
		label(travel, "每回合先发电、供暖，再工业生产。低温降低工人产能；牵引电力始终保留。", 14, MUTED)
		button(travel, "推进 1 回合", "step", [], true, true)
		button(travel, "连续行驶至下一站", "run_to_station", [], true)
		var order = game.destination["order"]
		if order.is_empty() or game.destination["order_done"]:
			label(travel, "目的地无待交付订单", 15, MUTED)
		else:
			label(travel, "目的地订单：%s ×%d" % [Data.item_name(order["item"]), order["qty"]], 16, ACCENT)
			label(travel, "当前持有 %d  /  交付奖励 %dC +%d 声望" % [game.stock(order["item"]), order["pay"], order["rep"]], 14, MUTED)
		render_goal(left_content)
		render_inventory()
	else:
		match left_mode:
			"routes":
				render_routes()
			"goal":
				render_goal(left_content)
				button(left_content, "撤离并结算", "end", [false, "列车长选择撤离，本次远征结束。"])
			"inventory":
				render_inventory()
			_:
				render_station()

func render_station():
	var st = card(left_content)
	label(st, game.station["name"], 21)
	label(st, game.station["kind"] + " · " + str(game.station.get("faction", "铁路联盟")) + "\n" + game.station["desc"], 14, MUTED)
	if game.initial_draft and game.archive["wins"] > 0:
		label(st, "档案已解锁新开局方案（重置当前开局）", 13, ACCENT)
		button(st, "回收先遣", "start", [-1, "salvage"], game.origin_unlocked("salvage") and game.origin_id != "salvage")
		if game.origin_unlocked("research"):
			button(st, "科研先遣", "start", [-1, "research"], game.origin_id != "research")
	label(st, "剩余采集 %d 次 · 当前作业最多 %d 件" % [game.gather_left, game.gather_rate()], 15, GOLD)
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
	if not game.final_station():
		button(st, "延长停靠 +1 次 · 6C (%d/2)" % game.extra_gather, "extend_stop", [], game.extra_gather < 2 and game.credits >= 6)
	for id in game.station["deposits"]:
		var row = hbox(st)
		var details = vbox(row, 0)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(details, "%s ×%d" % [Data.item_name(id), game.station["deposits"][id]], 15)
		button(row, "致命" if will_die else ("破冰" if climate["thaw"] else "采集"), "collect", [id], game.can_collect(id) and not will_die)

	button(left_content, "查看前方路线", "left_mode", ["routes"], true, true)

func render_routes():
	section(left_content, "前方路线")
	if game.visited.size() > 1:
		var previous = game.visited[game.visited.size() - 2]
		label(left_content, "%s → %s → ?" % [previous, game.station["name"]], 12, MUTED)
	if game.initial_draft:
		label(left_content, "先在右侧选择初始模块蓝图。", 14, GOLD)
	elif not game.draft.is_empty():
		label(left_content, "订单奖励已获得，请先选择新蓝图再出发。", 14, GOLD)
	elif game.routes.is_empty():
		label(left_content, "已到最终枢纽，切换「重建」交付清单。", 14, GOLD)
	for i in range(game.routes.size()):
		var route = game.routes[i]
		var target = route["station"]
		var route_card = card(left_content, STROKE)
		label(route_card, "%s · %s" % [route["label"], target["name"]], 16)
		var order = target["order"]
		label(route_card, "无待交付订单" if target["order_done"] else "需求：%s ×%d  /  奖励 %dC" % [Data.item_name(order["item"]), order["qty"], order["pay"]], 14, ACCENT)
		var deposits: Array[String] = []
		for id in target["deposits"]:
			deposits.append(Data.item_name(id))
		label(route_card, "资源：%s\n行驶 %d 回合 · 牵引电力 %d" % ["、".join(deposits), route["ticks"], game.route_cost(i)], 13, MUTED)
		var forecast = game.forecast_route(i)
		label(route_card, "安全通行 · 到站 %s · 最低 %d°C" % [forecast["arrival"], forecast["low"]] if forecast["safe"] else "封锁 · 第 %d 回合触及致命冰雨" % forecast["first_fatal"], 13, ACCENT if forecast["safe"] else BAD)
		label(route_card, " → ".join(forecast["phases"]), 11, MUTED)
		if int(route.get("overhead", 0)) > 0:
			label(route_card, "长途绕行：启程额外消耗2电力，拥有更长生产窗口。", 12, GOLD)
		var enabled = game.can_depart(i)
		button(route_card, "驶向此站" if forecast["safe"] else "冰雨封锁", "depart", [i], enabled, true)
		if game.stock("power") < game.route_cost(i):
			label(route_card, "牵引电力不足，请在右侧市场补给。", 13, BAD)

func render_inventory():
	section(left_content, "库存")
	var inventory_card = card(left_content)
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
		refresh()

func render_world_map():
	var box = card(center_content, ACCENT)
	var row = hbox(box)
	label(row, "区域铁路网 · %d 个聚落" % game.world.nodes.size(), 17, ACCENT)
	spacer(row)
	button(row, "−", "map_preview", [-1], map_preview > 0)
	label(row, "现在" if map_preview == 0 else "+%d 回合" % map_preview, 15, GOLD)
	button(row, "+", "map_preview", [1], map_preview < 8)
	label(box, "冰雨沿局部走廊移动。琥珀色预警区须撤离；红色禁区进入即失败；蓝色解冻区需破冰。", 13, MUTED)
	var map_view = WorldMapView.new()
	map_view.setup(game, map_preview, selected_station_id, selected_font)
	map_view.node_selected.connect(Callable(self, "select_map_node"), CONNECT_DEFERRED)
	box.add_child(map_view)
	var legend = hbox(box, 8)
	for entry in [["平静", "#253730"], ["骤冷预警", "#a47630"], ["致命冰雨", "#a13746"], ["解冻", "#346e94"]]:
		var key = hbox(legend, 3)
		var swatch = ColorRect.new()
		swatch.color = Color(entry[1])
		swatch.custom_minimum_size = Vector2(13, 13)
		key.add_child(swatch)
		label(key, entry[0], 12, TEXT)
	var target = game.world_stations[selected_station_id]
	var weather = Weather.at(target, game.clock + map_preview)
	label(box, target["name"] + "  ·  " + target["kind"], 18, GOLD)
	label(box, "时钟 %d：%s  %d°C · 至终点至少 %d 段" % [game.clock + map_preview, weather["name"], weather["outside"], game.world.hops_to_goal(selected_station_id)], 14, ACCENT)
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
	label(box, "无待交付订单" if target["order_done"] else "订单：%s ×%d · %dC" % [Data.item_name(order["item"]), order["qty"], order["pay"]], 14, TEXT)
	if game.phase == "station":
		if selected_station_id == game.station["id"]:
			label(box, "列车当前停靠站", 14, GOLD)
		else:
			var direct = false
			for i in range(game.routes.size()):
				if game.routes[i]["station"]["id"] == selected_station_id:
					direct = true
					var forecast = game.forecast_route(i)
					label(box, "现在出发：%d 回合 · %d 电力 · %s" % [game.routes[i]["ticks"], forecast["traction"], "安全" if forecast["safe"] else "第%d回合进入致命区" % forecast["first_fatal"]], 14, ACCENT if forecast["safe"] else BAD)
					label(box, " → ".join(forecast["phases"]), 12, MUTED)
					button(box, "驶向此站（按当前时钟）" if forecast["safe"] else "冰雨封锁", "depart", [i], game.can_depart(i), true)
			if not direct:
				label(box, "非直连站点，需经中途铁路或先选择初始蓝图。", 13, MUTED)

func render_center():
	var navigation = hbox(center_content)
	button(navigation, "铁路地图", "center_mode", ["map"], true, center_mode == "map")
	button(navigation, "车厢管理", "center_mode", ["module"], true, center_mode != "map")
	if center_mode == "map":
		render_world_map()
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
		selector.add_item("%02d %s · %.0f°C" % [i + 1, Data.CARRIAGES[vehicle["id"]]["name"], vehicle["temp"]])
	selector.select(game.car_index(selected_car_uid))
	selector.item_selected.connect(Callable(self, "car_changed"))
	title_row.add_child(selector)
	var index = game.car_index(selected_car_uid)
	button(title_row, "前移", "move_car", [index, -1], game.phase == "station" and index > 0)
	button(title_row, "后移", "move_car", [index, 1], game.phase == "station" and index < game.cars.size() - 1)
	var dim: Vector2i = spec["size"]
	var temp = float(car["temp"])
	label(box, "本车 %.1f°C · %s" % [temp, "冻结停产" if temp < -20 else ("低温降效" if temp < 0 else "正常运行")], 16, BAD if temp < 0 else ACCENT)
	label(box, "俯视布局 · %s 格 | 已占用 %d / %d" % [Data.size_text(dim), game.occupied_cells(selected_car_uid), dim.x * dim.y], 14, MUTED)
	var grid = CarriageGrid.new()
	grid.setup(game, selected_car_uid, selected_module_uid, selected_font)
	grid.module_selected.connect(Callable(self, "select_module"), CONNECT_DEFERRED)
	grid.placement_requested.connect(Callable(self, "place_selected"), CONNECT_DEFERRED)
	box.add_child(grid)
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
	label(queue, "生产执行顺序", 16, ACCENT)
	label(queue, "先发电，再供暖，最后工业生产；各类设备按车头到车尾、车厢内从左到右结算。", 13, MUTED)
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
	button(controls, "旋转 90°", "rotate_module", [uid], game.can_rotate(uid))
	if module["car_uid"] != -1:
		button(controls, "拆卸至模块库", "uninstall_module", [uid], game.phase == "station")
		button(controls, "取消选择", "deselect_module")
	else:
		button(controls, "取消选择", "deselect_module")
		label(box, "待安装 · 选择任意车厢后点击空格，或从模块库拖入。拆卸不会销毁设备。", 14, GOLD)
		return
	if game.phase == "station" and not game.can_rotate(uid):
		label(box, "当前位置空间不足，先移动模块再旋转。", 13, GOLD)
	var role = game.role(uid)
	if role in ["heater", "generator"]:
		button(box, "关闭设备" if module["enabled"] else "启用设备", "set_enabled", [uid, not module["enabled"]], game.phase != "ended", module["enabled"])
	if role in ["heater", "insulation", "storage", "icebreaker"]:
		label(box, module["last"], 14, ACCENT)
		if role == "heater":
			label(box, "低于12°C时自动消耗1电力供暖；优先保留牵引。", 13, MUTED)
		elif role == "insulation":
			label(box, "每台减少本车散热；不占用工人。", 13, MUTED)
		elif role == "icebreaker":
			label(box, "解冻期停靠时使用，每次2电力/最多2件。无法抵御致命冰雨。", 13, MUTED)
		else:
			label(box, "电力容量 +20，当前总容量 %d。" % game.power_capacity(), 13, MUTED)
		return
	var workers = hbox(box)
	label(workers, "工人 %d / %d" % [module["workers"], spec["slots"]], 15)
	button(workers, "−", "adjust_worker", [uid, -1], game.phase != "ended" and int(module["workers"]) > 0)
	button(workers, "+", "adjust_worker", [uid, 1], game.phase != "ended" and int(module["workers"]) < int(spec["slots"]) and game.allocated() < game.crew)
	var options = OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.custom_minimum_size.y = 35
	for recipe in spec["recipes"]:
		options.add_item("%s  %s  →  %s" % [recipe["name"], "★".repeat(recipe["grade"]), Data.amount_text(recipe["output"])])
	options.select(int(module["recipe"]))
	options.disabled = game.phase == "ended"
	options.item_selected.connect(Callable(self, "recipe_changed").bind(uid))
	box.add_child(options)
	render_material_plans(box, uid)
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
	var count = int(preview["count"])
	var workers = int(module["workers"])
	var forecast = "下回合预计执行 %d / %d 次" % [count, workers]
	if count > 0:
		forecast += " · " + game.material_usage_text(recipe, preview["uses"])
	label(parent, forecast + "\n（含天气、发电、供暖、上游供耗及牵引保留；停靠时按首条线路预估）", 13, MUTED if count == workers or workers == 0 else GOLD)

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
	var ids = game.unlocked_blueprints
	if ids.is_empty():
		label(panel, "在右栏解锁新的模块蓝图。", 14, MUTED)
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

func render_car_construction():
	var panel = card(center_content)
	label(panel, "建造空车厢", 17, ACCENT)
	var ids = Data.CARRIAGES.keys()
	var picker = OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		var spec = Data.CARRIAGES[id]
		picker.add_item("%s · %s 格" % [spec["name"], Data.size_text(spec["size"])])
	picker.select(ids.find(carriage_build_id))
	picker.item_selected.connect(Callable(self, "build_choice_changed").bind(ids, "car"))
	panel.add_child(picker)
	render_cost(panel, Data.CARRIAGES[carriage_build_id])
	button(panel, "建造并加入编组", "build_car", [carriage_build_id], game.can_build_car(carriage_build_id), true)
	label(panel, "空车厢初温18°C；安装生产设备时也要考虑供暖与保温。", 13, MUTED)
	if game.cars.size() >= RunState.MAX_CARS:
		label(panel, "已达到编组上限。", 14, BAD)

func render_right():
	if game.phase == "travel":
		var flight = card(right_content)
		label(flight, "无线电交易预报", 20, ACCENT)
		var order = game.destination["order"]
		label(flight, "%s 的订单" % game.destination["name"], 17)
		if order.is_empty() or game.destination["order_done"]:
			label(flight, "无待交付订单，可补给与交易。", 15, MUTED)
			return
		label(flight, "%s ×%d" % [Data.item_name(order["item"]), order["qty"]], 21, GOLD)
		label(flight, "交付奖励 %dC / %d 声望" % [order["pay"], order["rep"]], 15)
		var held = game.stock(order["item"])
		label(flight, "已有 %d 件，%s" % [held, "可以交付" if held >= int(order["qty"]) else "尚缺 %d 件" % (int(order["qty"]) - held)], 15, ACCENT if held >= int(order["qty"]) else BAD)
		label(flight, "抵达站点后可完成交货、补给燃料和电力与选择新蓝图。", 14, MUTED)
		return
	if game.phase == "ended":
		var result = card(right_content, GOLD)
		label(result, "远征结算", 22, GOLD)
		label(result, game.end_reason, 16)
		label(result, "信用点：%dC\n已建车厢：%d\n订单声望：%d" % [game.credits, game.cars.size(), game.rep], 16)
		label(result, "工业档案 · 远征 %d 次 / 重建 %d 次 / 最佳声望 %d" % [game.archive["runs"], game.archive["wins"], game.archive["best_rep"]], 14, ACCENT)
		button(result, "标准远征", "start", [], true, true)
		button(result, "回收先遣 · 重建 1 次解锁", "start", [-1, "salvage"], game.origin_unlocked("salvage"))
		button(result, "科研先遣 · 重建 2 次解锁", "start", [-1, "research"], game.origin_unlocked("research"))
		return
	if not game.draft.is_empty():
		section(right_content, "蓝图三选一")
		label(right_content, "选择模块制造权限或节能工艺；蓝图在本局持续生效。", 14, MUTED)
		for id in game.draft:
			if Data.TECHS.has(id):
				var tech = Data.TECHS[id]
				var tech_card = card(right_content, ACCENT)
				label(tech_card, tech["name"] + " · 工艺", 17, ACCENT)
				label(tech_card, tech["desc"], 14, MUTED)
				button(tech_card, "解锁工艺", "choose_blueprint", [id], true, true)
				continue
			var spec = Data.MODULES[id]
			var draft_card = card(right_content, spec["color"])
			label(draft_card, spec["name"] + " · " + spec["tag"], 17, spec["color"])
			label(draft_card, "%s 格 · 建造费用：%s" % [Data.size_text(spec["size"]), Data.module_cost_text(id)], 14, GOLD)
			label(draft_card, spec["desc"], 13, MUTED)
			var recipes: Array = spec["recipes"]
			for i in range(mini(3, recipes.size())):
				var recipe = recipes[i]
				label(draft_card, "%s → %s" % [recipe["name"], Data.amount_text(recipe["output"])], 13)
			if recipes.size() > 3:
				label(draft_card, "共 %d 条配方，安装后查看详细用料。" % recipes.size(), 12, MUTED)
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
	label(fuel_row, "电力 %d/%d" % [game.stock("power"), game.power_capacity()], 15, GOLD)
	for qty in [1, 10]:
		var price = game.buy_price("power") * qty
		button(fuel_row, "+%d · %dC" % [qty, price], "buy", ["power", qty], game.credits >= price and int(game.station["market"].get("power", 0)) >= qty and game.stock("power") + qty <= game.power_capacity())
	label(fuel_card, "本站电力库存 %d · 燃料用于车载发电" % int(game.station["market"].get("power", 0)), 13, MUTED)
	var market = card(right_content)
	label(market, "购入 / 出售价格 · 预警/解冻改变生存与燃料价格", 13, MUTED)
	group_picker(market, market_kind, true)
	for id in RESOURCE_IDS[market_kind]:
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
