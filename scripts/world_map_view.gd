extends Control
const Weather = preload("res://scripts/weather.gd")
const Data = preload("res://scripts/game_data.gd")
const Development = preload("res://scripts/city_development.gd")
const LAYERS = ["基础地图", "天气", "资源", "贸易", "合同", "铁路", "发展"]
const INK = Color("#10212b")
const FROST = Color("#b8d6dd")
const AMBER = Color("#ffca77")
const MINT = Color("#78ebd5")
signal node_selected(id: String)
signal follow_changed(enabled: bool)
var game
var forecast_offset = 0
var selected = ""
var map_font: Font
var planned = {}
var badges = {}
var layer = 0
var zoom = 1.0
var center = Vector2(3, 1)
var following = false
var anchor = Vector2.ZERO
var press_at = Vector2.ZERO
var held = false
var dragged = false
var clicked_id = ""
var pending = Timer.new()
var head = Vector2.ZERO
var path: Array[Vector2] = []
var start = Vector2.ZERO
var goal = Vector2.ZERO
var duration = 0.0
var elapsed = 0.0
var tracks = []
var captions = {}
var weather_cells = []
var weather_key = ""

func _ready():
	pending.one_shot = true
	pending.wait_time = 0.28
	pending.timeout.connect(func(): node_selected.emit(clicked_id))
	add_child(pending)

func reset_camera():
	pending.stop()
	zoom = 1.0
	center = Vector2(3, 1)
	set_follow(false)
	queue_redraw()

func reset_run():
	reset_camera()
	path.clear()
	duration = 0
	weather_key = ""
	clicked_id = ""
	held = false
	layer = 0

func setup(state, future: int, selected_id: String, font: Font):
	pending.stop()
	game = state
	forecast_offset = future
	selected = selected_id
	map_font = font
	clip_contents = true
	custom_minimum_size = Vector2(0, 290)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	planned = game.rail_plan(selected_id) if game.phase != "ended" and game.world.nodes.has(selected_id) and selected_id != game.station.id else {}
	var tick = game.clock + future
	tracks.clear()
	for edge in game.world.edges:
		var track = game.track_profile(edge.a, edge.b, tick)
		var color = Color("#94a9ad") if track.tier == 1 else MINT
		if track.condition <= 70:
			color = Color("#e59851")
		if track.condition == 0:
			color = Color("#ff6668")
		elif game.phase == "station" and game.station.id in [edge.a, edge.b]:
			for i in range(game.routes.size()):
				if game.routes[i].station.id in [edge.a, edge.b]:
					if not game.forecast_route(i, tick).safe:
						color = Color("#ed7176")
					elif track.condition > 70:
						color = Color("#eac68a")
					break
		tracks.append([game.world.nodes[edge.a].pos, game.world.nodes[edge.b].pos, color, track.tier, track.condition])
	captions.clear()
	for id in game.world.nodes:
		captions[id] = layer_info(game.world_stations[id])
	var target = game.train_position()
	if path.is_empty():
		head = target
		goal = target
		path.append(target)
	elif not target.is_equal_approx(goal):
		if not path.back().is_equal_approx(goal):
			path.append(goal)
		if path.size() > 10:
			path.pop_front()
		start = goal
		head = goal
		goal = target
		duration = clampf(start.distance_to(goal) * 1.25, 0.45, 1.8)
		elapsed = 0.0
		set_process(true)
	if following:
		center = head
	queue_redraw()

func layer_info(city: Dictionary) -> String:
	match layer:
		1:
			var w = Weather.at(city, game.clock + forecast_offset)
			return "%s %d°C" % [w.name, w.outside]
		2:
			var resources: Array[String] = []
			for item in city.deposits:
				resources.append("%s%d" % [Data.item_name(item), city.deposits[item]])
			return " / ".join(resources) if resources else "无矿藏"
		3:
			var quotes = game.city_snapshot(city).quotes
			var prior = city.get("departure_snapshot", {}).get("quotes", {})
			var offer = "暂无货源"
			for item in quotes:
				offer = "%s%dC" % [Data.item_name(item), quotes[item]]
				if prior.has(item):
					offer += "(%+d)" % (quotes[item] - prior[item])
				break
			return (("需" + Data.item_name(city.demand[0]) + " · ") if not city.demand.is_empty() else "") + offer
		4:
			var accepted = 0
			for order in city.contracts:
				accepted += int(order.state == "accepted")
			return "待接%d · 交付%d" % [city.contracts.size() - accepted, accepted]
		6:
			return "Lv.%d · %s" % [city.development, Development.district(city).recovery]
	return ""

func scale_xy() -> Vector2:
	return Vector2(maxf(1, size.x - 152) / 6, maxf(1, size.y - 174) / 2) * zoom

func project(pos: Vector2) -> Vector2:
	return size * 0.5 + (pos - center) * scale_xy()

func unproject(pixel: Vector2) -> Vector2:
	return center + (pixel - size * 0.5) / scale_xy()

func set_follow(enabled: bool):
	following = enabled
	if enabled:
		center = head
		zoom = maxf(zoom, 1.65)
	follow_changed.emit(enabled)
	queue_redraw()

func zoom_at(pixel: Vector2, factor: float):
	pending.stop()
	var fixed = unproject(pixel)
	set_follow(false)
	zoom = clampf(zoom * factor, 1.0, 3.5)
	center = (center + fixed - unproject(pixel)).clamp(Vector2.ZERO, Vector2(6, 2))
	if zoom == 1.0:
		center = Vector2(3, 1)
	queue_redraw()

func focus_city(id: String):
	if game.world.nodes.has(id):
		set_follow(false)
		zoom = maxf(zoom, 2.0)
		center = game.world.nodes[id].pos
		queue_redraw()

func _process(delta: float):
	if game == null or duration <= 0:
		set_process(false)
		return
	elapsed += delta
	var t = minf(1, elapsed / duration)
	head = start.lerp(goal, smoothstep(0.0, 1.0, t))
	if following:
		center = head
	if t >= 1:
		duration = 0
		set_process(false)
	queue_redraw()

func terrain():
	var unit = clampf(scale_xy().x / 180.0, 0.6, 2.3)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#233d49"))
	for band in range(5):
		var tone = [Color("#574740"), Color("#244740"), Color("#344858"), Color("#414357"), Color("#514944")][band]
		var x = project(Vector2(band + 0.5, 0)).x
		draw_rect(Rect2(x, 0, scale_xy().x + 1, size.y), tone.darkened(0.20))
	# Repeatable relief anchored to the world, including off the railway.
	for i in range(420):
		var p = project(Vector2(fposmod(i * 3.827, 10.0) - 2, fposmod(i * 1.739, 6.0) - 2))
		if not Rect2(Vector2.ZERO, size).grow(62).has_point(p):
			continue
		var s = unit * (0.7 + posmod(i * 19, 13) / 18.0)
		var zone = roundi(unproject(p).x)
		draw_set_transform(p, 0, Vector2.ONE * s)
		if zone <= 1 or (zone == 4 and i % 3 == 0):
			draw_colored_polygon(PackedVector2Array([Vector2(-23, 10), Vector2(0, -21), Vector2(23, 10)]), Color("#54707e"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -21), Vector2(23, 10), Vector2(4, 10)]), Color("#304550"))
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -7), Vector2(0, -21), Vector2(10, -7), Vector2(1, -12)]), FROST)
		elif zone == 2 or i % 5 == 0:
			for x in [-9, 0, 9]:
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 8), Vector2(x, -12 + abs(x)), Vector2(x + 6, 8)]), Color("#142f31"))
				draw_line(Vector2(x, -12 + abs(x)), Vector2(x - 4, abs(x)), Color("#719d99"), 2)
		elif zone >= 4 and i % 3 == 1:
			draw_rect(Rect2(-10, -5, 18, 11), Color("#242f38"))
			draw_rect(Rect2(-8, -14, 4, 14), Color("#1c2832"))
			draw_line(Vector2(-10, -5), Vector2(8, -5), Color("#80766b"), 2)
		else:
			draw_line(Vector2(-13, 3), Vector2(14, -3), Color(0.77, 0.92, 1, 0.15), 3)
	draw_set_transform(Vector2.ZERO)
	var river = PackedVector2Array()
	for i in range(-32, 66):
		var y = i / 16.0
		river.append(project(Vector2(2.54 + 0.14 * sin(y * 5), y)))
	draw_polyline(river, Color("#396573"), 23 * unit, true)
	draw_polyline(river, Color("#7aadb9"), 13 * unit, true)
	draw_set_transform(project(Vector2(2.43, 0.89)), -0.3, Vector2(unit * 1.55, unit))
	draw_circle(Vector2.ZERO, 30, Color("#7aadb9"))
	draw_set_transform(Vector2.ZERO)

func draw_weather():
	var tick = game.clock + forecast_offset
	var key = str([tick, game.world.front_offset])
	if key != weather_key:
		weather_cells.clear()
		weather_key = key
		for x in range(-8, 56):
			for y in range(-8, 25):
				var p = Vector2(x, y) / 8.0
				var phase = Weather.at_position(p + Vector2.ONE / 16, tick, 0, game.world.front_offset).phase
				if phase != Weather.CALM:
					weather_cells.append([p, phase])
	var colors = [INK, Color("#cb853997"), Color("#cb3347ba"), Color("#4b99d99c")]
	for cell in weather_cells:
		draw_rect(Rect2(project(cell[0]), scale_xy() / 8.0 + Vector2.ONE * 0.3), colors[cell[1]])
	var front = project(Vector2(Weather.front_x(tick, game.world.front_offset), Weather.center_y(tick, game.world.front_offset)))
	draw_line(front, front + Vector2(46, 0), FROST, 3)
	draw_colored_polygon(PackedVector2Array([front + Vector2(55, 0), front + Vector2(40, -8), front + Vector2(40, 8)]), FROST)

func draw_track(track: Array):
	var a = project(track[0])
	var b = project(track[1])
	var segment = b - a
	draw_set_transform(a, segment.angle())
	var length = segment.length()
	draw_rect(Rect2(0, -5, length, 10), INK)
	for i in range(5, int(length), 11):
		draw_rect(Rect2(i, -6, 3, 12), Color("#51616a"))
	for y in [-2, 2]:
		draw_line(Vector2(0, y), Vector2(length, y), track[2], 1.6, true)
	if minf(track[0].x, track[1].x) == 2 and maxf(track[0].x, track[1].x) == 3:
		for y in [-8, 8]:
			draw_line(Vector2(length * 0.27, y), Vector2(length * 0.77, y), AMBER, 2)
	if track[0].x <= 1 and track[1].x <= 1:
		for x in [length * 0.36, length * 0.64]:
			draw_rect(Rect2(x - 4, -10, 8, 20), Color("#84979d"))
			draw_rect(Rect2(x - 4, -6, 8, 12), INK)
		draw_rect(Rect2(length * 0.36, -7, length * 0.28, 14), Color("#384957"))
	draw_set_transform(Vector2.ZERO)
	if layer == 5 or track[4] == 0:
		tag((a + b) / 2, "封锁" if track[4] == 0 else "T%d  %d%%" % [track[3], track[4]], 84, track[2])

func tag(p: Vector2, title: String, width: float, color: Color) -> Rect2:
	var fs = 14 if width >= 130 else 12
	var w = minf(width, map_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14)
	var rect = Rect2(p.x - w / 2, p.y - 11, w, 22)
	draw_rect(rect, Color("#0d1c27ed"))
	draw_string(map_font, rect.position + Vector2(4, 16), title, HORIZONTAL_ALIGNMENT_CENTER, w - 8, fs, color)
	return rect

func settlement(city: Dictionary, point: Vector2):
	var radius = 16 + city.development * 2
	var accent = AMBER if game.outposts.has(city.id) else (MINT if city.name in game.visited else FROST)
	draw_set_transform(point)
	draw_circle(Vector2.ZERO, radius + 4, Color("#10202bd0"))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, MINT if selected == city.id else accent, 3 if selected == city.id else 1, true)
	draw_set_transform(point, 0, Vector2.ONE * (radius / 20.0))
	match city.kind:
		"矿业站", "回收站", "废墟站":
			for side in [-1, 1]:
				draw_line(Vector2(side * 11, 11), Vector2(0, -11), accent, 3)
			draw_rect(Rect2(-7, -12, 14, 6), AMBER)
			draw_line(Vector2(0, -6), Vector2(0, 4), FROST, 1)
			draw_rect(Rect2(-4, 3, 8, 6), accent)
		"农业站":
			for r in [6, 13]:
				draw_arc(Vector2(0, 7), r, PI, TAU, 20, MINT, 2)
			draw_line(Vector2(-13, 7), Vector2(13, 7), AMBER, 3)
		"科研遗址":
			draw_arc(Vector2(0, -7), 12, 0.1, 2.45, 18, accent, 3)
			draw_line(Vector2(0, 11), Vector2(4, -10), accent, 3)
			draw_circle(Vector2(4, -10), 3, AMBER)
		"能源站":
			for x in [-7, 6]:
				draw_rect(Rect2(x - 5, -7, 10, 17), accent)
				draw_circle(Vector2(x, -7), 5, accent)
				draw_rect(Rect2(x - 5, -1, 10, 4), Color("#c97942"))
		"首府", "工业城市":
			for i in range(3):
				var y = -14 if i == 1 else -5
				draw_rect(Rect2(i * 9 - 12, y, 7, 10 - y), accent)
				draw_rect(Rect2(i * 9 - 11, y + 2, 5, 4), AMBER)
			if city.kind == "首府":
				draw_arc(Vector2.ZERO, 24, 0, TAU, 32, AMBER, 2)
		_:
			draw_rect(Rect2(-11, -4, 22, 14), accent)
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -4), Vector2(0, -13), Vector2(14, -4)]), AMBER)
			draw_rect(Rect2(-5, 1, 10, 9), INK)
	for i in range(city.development - 1):
		draw_rect(Rect2(-8 + i * 6, -28, 4, 5), AMBER)
	draw_set_transform(Vector2.ZERO)
	var width = clampf(scale_xy().x - 6, 50, 146)
	var title = city.name if width >= 120 else str(city.name).split(" · ")[0]
	if width < 81:
		title = city.id
	var rect = tag(point + Vector2(0, 40), title, width, AMBER if city.id == selected else Color.WHITE)
	if not captions[city.id].is_empty():
		rect = rect.merge(tag(point + Vector2(0, 62), captions[city.id], width, MINT))
	badges[city.id] = rect

# Sample the distance behind the locomotive along previously travelled segments.
func consist() -> Array:
	var points = [project(head)]
	for i in range(path.size() - 1, -1, -1):
		var p = project(path[i])
		if p.distance_to(points.back()) > 0.01:
			points.append(p)
	var pitch = minf(17, scale_xy().x / 8.5)
	if path.size() == 1 and game.phase == "station" and not following:
		pitch = minf(pitch, maxf(8, (size.x - 24) / 16))
	var cars = []
	var dir = Vector2.RIGHT
	if points.size() == 1 and game.phase == "travel":
		dir = points[0].direction_to(project(game.destination.pos))
	var tail = points[0]
	var segment = 1
	var offset = 0.0
	for i in range(game.cars.size() + 1):
		while segment < points.size():
			dir = points[segment].direction_to(tail)
			var length = tail.distance_to(points[segment])
			if offset <= length:
				break
			offset -= length
			tail = points[segment]
			segment += 1
		cars.append([tail - dir * offset, dir.angle(), pitch])
		offset += pitch
	return cars

func draw_consist():
	var cars = consist()
	for i in range(cars.size() - 1, -1, -1):
		var car = cars[i]
		var p = car[0]
		if path.size() == 1 and game.phase == "station" and duration == 0:
			p += Vector2(0, -39)
		draw_set_transform(p, car[1], Vector2.ONE * car[2] / 17.0)
		var color = AMBER if i == 0 else Data.CARRIAGES[game.cars[i - 1].id].color
		draw_rect(Rect2(-9, -7, 18, 14), INK)
		draw_rect(Rect2(-7, -5, 14, 10), color)
		draw_rect(Rect2(-5, -3, 9, 6), color.darkened(0.45))
		if i == 0:
			draw_rect(Rect2(2, -4, 3, 8), INK)
			draw_circle(Vector2(8, 0), 2, Color.WHITE)
		else:
			draw_line(Vector2(-1, -4), Vector2(-1, 4), color, 2)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if game == null or size.x < 180:
		return
	terrain()
	if layer == 1:
		draw_weather()
	badges.clear()
	for track in tracks:
		draw_track(track)
	if planned.get("found", false):
		for step in planned.actions:
			if step.kind == "travel":
				draw_line(project(game.world.nodes[step.from].pos), project(game.world.nodes[step.to].pos), MINT, 3, true)
	for id in game.world.nodes:
		var point = project(game.world.nodes[id].pos)
		if Rect2(Vector2.ZERO, size).grow(72).has_point(point):
			settlement(game.world_stations[id], point)
	draw_consist()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#50616a"), false, 1)

func hit(pixel: Vector2) -> String:
	for id in game.world.nodes:
		if project(game.world.nodes[id].pos).distance_to(pixel) < 25 or badges.get(id, Rect2()).has_point(pixel):
			return id
	return ""

func _get_tooltip(pixel: Vector2) -> String:
	var id = hit(pixel)
	if id.is_empty():
		return ""
	var city = game.world_stations[id]
	return "%s · %s · Lv.%d\n人口 %d · 合同 %d · %s\n%s" % [city.name, city.city_type, city.development, city.population, city.contracts.size(), Weather.at(city, game.clock + forecast_offset).name, captions[id]]

func _gui_input(event):
	if event is InputEventMouseMotion:
		if held:
			if event.position.distance_to(press_at) > 5:
				dragged = true
			if dragged:
				set_follow(false)
				center = (anchor - (event.position - press_at) / scale_xy()).clamp(Vector2.ZERO, Vector2(6, 2))
				queue_redraw()
		mouse_default_cursor_shape = CURSOR_DRAG if dragged and held else (CURSOR_POINTING_HAND if not hit(event.position).is_empty() else CURSOR_ARROW)
		return
	if not event is InputEventMouseButton:
		return
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pending.stop()
			held = true
			dragged = false
			press_at = event.position
			anchor = center
			clicked_id = hit(event.position)
			if event.double_click and not clicked_id.is_empty():
				focus_city(clicked_id)
				node_selected.emit(clicked_id)
				held = false
		elif held:
			held = false
			if not dragged and not clicked_id.is_empty():
				pending.start()
		accept_event()
