extends Control
## Interactive side elevation with a shared illustration atlas.
const Data = preload("res://scripts/game_data.gd")
var car_list: Array = []
var moving = false
var scroll_offset = 0.0
var caption = ""
var ui_font: Font
var weather: Dictionary = {}
var icing = 0
var precip_offset = 0.0

const Regions = preload("res://scripts/regions.gd")
const Core = preload("res://scripts/perpetual_engine.gd")
const Climate = preload("res://scripts/weather.gd")
const HORIZONS = ["#ad7154", "#649987", "#698cb2", "#8d789f", "#bc945e"]
var region = 0
var speed = 0.0
var cruise = 0.0
var platform = 0.0
var docked = true
var progress = -1.0
var mode = ""

# Raw fallback also supports smoke tests before the first editor import.
var art: Texture2D = load_art()

func load_art() -> Texture2D:
	var path = "res://art/train.webp"
	if ResourceLoader.exists(path):
		return load(path)
	return ImageTexture.create_from_image(Image.load_from_file(path))

const ROOMS = {
	"material": Rect2(578, 451, 349, 188),
	"assembly": Rect2(949, 451, 349, 188),
	"bio": Rect2(1316, 451, 348, 188)
}
signal picked(uid: int)
var rooms = []
var selected = -1
var fill_ratio = 0.0
var zoom = 1.0
var pan = 0.0
var down = false
var dragged = false
var origin = Vector2.ZERO
var start_pan = 0.0
var pulse = 0.0

func inspect_cars(game, uid):
	selected = uid
	rooms.clear()
	fill_ratio = clampf(float(game.cargo_used()) / maxf(1, game.cargo_capacity()), 0, 1)
	var jobs = game.preview_jobs()
	for car in car_list:
		var room = {"parts": [], "label": "空舱", "color": Color("#ccd5da"), "tip": "", "active": {}}
		var warning = ""
		for m in game.modules_in_car(car.uid):
			if game.role(m.uid) != "production":
				continue
			var result = jobs.get(m.uid, {})
			var status = result.get("status", "暂无预报")
			room.tip += Data.MODULES[m.id].name + " · " + status + "\n"
			var kind = m.id
			if kind == "rolling":
				kind = "material"
			if kind != "chemical" and not ROOMS.has(kind):
				kind = "assembly"
			if not room.parts.has(kind):
				room.parts.append(kind)
			if result.get("count", 0) > 0:
				room.active[kind] = true
			elif warning == "":
				warning = status.split(" · ")[0].left(6)
		if room.parts.is_empty():
			if car.id == "freight":
				room.label = "共享 %d%%" % roundi(fill_ratio * 100)
			elif not game.modules_in_car(car.uid).is_empty():
				room.label = "辅助设备"
			if game.cargo_free() <= 0:
				warning = "货舱已满"
		if not room.active.is_empty():
			room.label = "可生产"
			room.color = Color("#94da93")
		if warning != "":
			room.label = warning
			room.color = Color("#ffce72")
			if "冻结" in warning:
				room.color = Color("#ff7966")
			elif "货舱" in warning:
				room.color = Color("#ff9844")
			elif "待机" in warning or "完成" in warning or "预报" in warning:
				room.color = Color("#ccd5da")
		rooms.append(room)
	clamp_pan()
	queue_redraw()

func pitch():
	return minf((size.x - 20) / (car_list.size() + 1.5) * zoom, (size.y - 90) / 0.68)

func clamp_pan():
	pan = clampf(pan, 0, maxf(0, pitch() * (car_list.size() + 1.5) + 20 - size.x))

func zoom_at(step, anchor):
	var old = maxf(1, pitch())
	zoom = 1.0 if step == 0 else clampf(zoom * pow(1.25, step), 1, 10)
	pan = (pan + anchor - 10) * pitch() / old - anchor + 10
	clamp_pan()
	queue_redraw()

func vehicle_rect(index):
	var unit = pitch()
	var left = maxf(10, (size.x - unit * (car_list.size() + 1.5)) / 2) - pan
	var height = unit * 0.68
	return Rect2(left + (0 if index == 0 else index + 0.5) * unit, size.y - 20 - height,
		unit * (1.5 if index == 0 else 1) - 4, height)

func hit(point):
	for i in range(car_list.size() + 1):
		var box = vehicle_rect(i).grow_individual(0, 26, 0, 0)
		if box.has_point(point):
			return i
	return -1

func _get_tooltip(point):
	var i = hit(point)
	if i == 0:
		return "零号引擎 · 查看引擎设置"
	if i > 0 and i <= rooms.size():
		return Data.car_name(car_list[i-1]) + " · " + rooms[i-1].label + "\n" + rooms[i-1].tip.strip_edges()
	return ""

func _gui_input(event):
	if event is InputEventMouseMotion and down:
		dragged = dragged or event.position.distance_to(origin) > 5
		if dragged:
			pan = start_pan + origin.x - event.position.x
			clamp_pan()
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position.x)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				down = true
				dragged = false
				origin = event.position
				start_pan = pan
			elif down:
				down = false
				var i = hit(event.position)
				if not dragged and i >= 0 and hit(origin) == i:
					picked.emit(-1 if i == 0 else car_list[i-1].uid)
		accept_event()

func interior(kind, r, active):
	var tint = Color.WHITE if active else Color("#b2b6bf")
	if ROOMS.has(kind):
		var src = ROOMS[kind]
		var width = minf(src.size.x, src.size.y * r.size.x / r.size.y)
		src.position.x += (src.size.x - width) / 2
		src.size.x = width
		draw_texture_rect_region(art, r, src, tint)
		if active and kind == "material":
			draw_circle(r.get_center(), r.size.x * 0.17, Color(1, 0.55, 0.1, 0.14 + 0.09 * sin(pulse * 6)))
	elif kind == "chemical":
		draw_rect(r, Color("#342c41"))
		for j in range(3):
			var tank = Rect2(r.position + r.size * Vector2(0.06 + j * 0.31, 0.13), r.size * Vector2(0.25, 0.79))
			draw_rect(tank, Color("#80669a"))
			draw_rect(tank, Color("#bfaf98"), false, 2)
			for f in [0.17, 0.78]:
				draw_rect(Rect2(tank.position + Vector2(0, f * tank.size.y), Vector2(tank.size.x, 4)), Color("#564758"))
			if active:
				draw_circle(tank.position + tank.size * Vector2(0.45, 0.75 - fmod(pulse + j * 0.4, 1) * 0.5), 2, Color("#efd4ff"))
	else:
		draw_rect(r, Color("#332e29"))
		for n in range(ceili(fill_ratio * 18)):
			var crate = Rect2(r.position + r.size * Vector2((n % 6) / 6.0, (2 - floori(n / 6.0)) / 3.0), r.size / Vector2(6, 3)).grow(-1)
			draw_rect(crate, Color("#94643b"))
			draw_rect(crate, Color("#e1b377"), false, 1)
			draw_line(crate.position, crate.end, Color("#d2a265"), 2)

func draw_engine(r):
	# Clip the illustrated locomotive to its silhouette, excluding the original sky and HUD.
	var uv = PackedVector2Array([Vector2(2,686),Vector2(35,590),Vector2(66,578),Vector2(66,492),
		Vector2(119,467),Vector2(145,466),Vector2(145,424),Vector2(202,424),Vector2(202,459),
		Vector2(241,459),Vector2(241,439),Vector2(294,439),Vector2(294,455),Vector2(356,440),
		Vector2(409,440),Vector2(436,450),Vector2(538,443),Vector2(562,461),Vector2(562,690)])
	var points = PackedVector2Array()
	for pt in uv:
		points.append(r.position + (pt - Vector2(2,424)) / Vector2(560,266) * r.size)
	for i in range(uv.size()):
		uv[i] /= art.get_size()
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)
	# The three crank pins share a phase, keeping the coupling rod horizontal.
	var crank = Vector2.RIGHT.rotated(-scroll_offset / maxf(1, r.size.y * 0.15)) * r.size.y * 0.065
	var axle = r.position + r.size * Vector2(0.398, 0.84)
	var spacing = Vector2(0.18 * r.size.x, 0)
	for n in range(3):
		var center = axle + n * spacing
		draw_line(center, center + crank, Color("#514436"), r.size.y * 0.034)
		draw_circle(center + crank, r.size.y * 0.027, Color("#b18e58"))
	draw_line(axle + crank, axle + spacing * 2 + crank, Color("#c6ad85"), r.size.y * 0.018)
	var hub = r.position + r.size * Vector2(0.68, 0.38)
	draw_arc(hub, r.size.y * 0.19, 0, TAU, 48, Color(1,0.76,0.24,0.5 + 0.3 * sin(pulse * 3)), 3)
	for k in range(3):
		var point = hub + Vector2.RIGHT.rotated(pulse + k * TAU / 3) * r.size.y * 0.19
		draw_circle(point, 2, Color("#ffed91"))

func draw_consist():
	clamp_pan()
	for i in range(car_list.size() + 1):
		var r = vehicle_rect(i)
		if r.end.x < 0 or r.position.x > size.x:
			continue
		var title = "零号引擎"
		var lamp = Color("#ffca64")
		if i == 0:
			draw_engine(r)
		else:
			var car = car_list[i-1]
			var room = rooms[i-1] if i <= rooms.size() else {"parts": [], "label": "", "active": {}, "color": Color.WHITE}
			var level = Data.car_level(car)
			lamp = room.color
			title = "%02d  %s Lv.%d" % [i, Data.car_name(car), level]
			if r.size.x > 235:
				title += " · " + room.label
			elif r.size.x < 155:
				title = "%02d · Lv.%d" % [i, level]
			draw_rect(Rect2(r.position + Vector2(-6, r.size.y * 0.83), Vector2(8, 5)), Color("#8c8478"))
			draw_texture_rect_region(art, r, Rect2(569,442,367,248))
			var bay = Rect2(r.position + r.size * Vector2(0.024,0.036), r.size * Vector2(0.952,0.76))
			var parts = room.parts if not room.parts.is_empty() else ["cargo"]
			var section = bay.size / Vector2(parts.size(), 1)
			for j in range(parts.size()):
				var area = Rect2(bay.position + Vector2(j * section.x,0), section)
				interior(parts[j], area, room.active.has(parts[j]) and moving)
				draw_rect(area, Color("#292825"), false, 2)
			var trim = Color("#deb771") if level >= 4 else Data.CARRIAGES[car.id].color
			if level >= 2:
				draw_line(bay.position, Vector2(bay.end.x,bay.position.y), trim, 4)
			if level >= 3:
				draw_rect(bay, trim, false, 3)
			if level >= 4:
				for n in range(9):
					draw_circle(bay.position + Vector2(bay.size.x * n / 8,0), 3, Color("#ffdf91"))
			if selected == car.uid:
				draw_rect(r.grow(1), Color("#ffcb75"), false, 2)
		draw_rect(Rect2(r.position - Vector2(0,26),Vector2(r.size.x,24)),Color("#222528"))
		draw_circle(r.position + Vector2(11,-14), 5, lamp)
		if ui_font:
			draw_string(ui_font, r.position + Vector2(22,-9), title, HORIZONTAL_ALIGNMENT_LEFT, maxf(1,r.size.x-25), 13, Color("#ffe7bb"))

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(func(): down = false)
	mouse_force_pass_scroll_events = false
	clip_contents = true

func update_train(game, message: String, font: Font, reset := false):
	if reset:
		zoom = 1
		pan = 0
		rooms.clear()
	var was_moving = moving
	car_list = game.cars
	moving = game.phase == "travel"
	docked = game.phase == "station"
	region = clampi(roundi(game.train_position().x) - 1, 0, Regions.NAMES.size() - 1)
	var setting = Core.MODES[game.engine_mode]
	mode = setting.name
	cruise = 124.0 * setting.speed
	progress = float(game.distance - game.remaining) / game.distance if moving and game.distance > 0 else -1.0
	if reset or (not moving and not docked):
		speed = 0.0
		scroll_offset = 0.0
		platform = 0.0
	elif was_moving and docked:
		# Fast-forward may arrive before even one frame of acceleration.
		speed = maxf(speed, cruise * 0.8)
		platform = -speed * speed / (2.0 * 84.0)
	elif moving and not was_moving:
		platform = 0.0
	caption = message
	ui_font = font
	weather = game.current_weather()
	icing = game.icing
	queue_redraw()

func _process(delta: float):
	if is_visible_in_tree():
		pulse += delta
		queue_redraw()
	if moving or speed > 0.0:
		var previous = speed
		speed = move_toward(speed, cruise if moving else 0.0, 84.0 * delta)
		var dx = (speed + previous) * 0.5 * minf(delta, absf(speed - previous) / 84.0)
		if moving:
			dx += speed * maxf(0, delta - absf(speed - previous) / 84.0)
		scroll_offset += dx
		platform = platform + dx if moving else -speed * speed / 168.0
		queue_redraw()
	if weather.get("rain", false) or weather.get("freeze", false) or weather.get("phase") == Climate.WARNING:
		precip_offset += delta * 70.0
		queue_redraw()

func skyline(w: float, h: float):
	var horizon = Color(HORIZONS[region])
	match weather.get("phase", 0):
		Climate.WARNING: horizon = Color("#9b6370")
		Climate.ICE_RAIN: horizon = Color("#405b73")
		Climate.THAW: horizon = Color("#8ebdb5")
	for band in range(16):
		draw_rect(Rect2(0, band * h / 16, w, h / 16 + 1), Color("#142235").lerp(horizon, minf(1, band / 10.0)))
	var sun = Vector2(w * 0.78, h * 0.34)
	draw_circle(sun, 29, Color(1, 0.83, 0.53, 0.12))
	draw_circle(sun, 17, Color("#f7d494") if not weather.get("freeze", false) else Color("#90abba"))
	for layer in range(2):
		var spacing = 119.0 if layer == 0 else 86.0
		var offset = scroll_offset * (0.12 if layer == 0 else 0.4)
		for i in range(-2, ceili(w / spacing) + 1):
			var n = i - floori(offset / spacing)
			var x = i * spacing + fmod(offset, spacing)
			var top = h * 0.47 - posmod(n * 17, 29)
			var ink = Color("#233746")
			if layer == 0:
				var peak = Vector2(x + 52, top)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 66, h), peak, Vector2(x + 201, h)]), horizon.darkened(0.42))
				draw_colored_polygon(PackedVector2Array([peak, peak + Vector2(-13, 12), peak + Vector2(1, 8), peak + Vector2(18, 13)]), horizon.lightened(0.28))
				continue
			match region:
				0: # Mine headframes
					for foot in [0, 51]:
						draw_line(Vector2(x + foot, h), Vector2(x + 25, top), ink, 6)
					draw_rect(Rect2(x + 9, top, 33, 12), ink)
					draw_line(Vector2(x + 26, top), Vector2(x + 112, h * 0.47 - posmod((n + 1) * 17, 29)), ink, 2)
				1:
					draw_circle(Vector2(x + 40, h * 0.69), 39, ink)
					for r in [24, 36]:
						draw_arc(Vector2(x + 40, h * 0.69), r, PI, TAU, 20, Color("#70ab97"), 2)
				2:
					draw_rect(Rect2(x, top, 56, h), ink)
					draw_rect(Rect2(x + 14, top - 9, 29, 10), ink)
					for j in range(4):
						draw_rect(Rect2(x + 6 + j * 12, top + 5, 7, 4), Color("#dab479"))
				3:
					draw_line(Vector2(x, h), Vector2(x, top), ink, 5)
					draw_arc(Vector2(x, top), 19, 0.2, 2.5, 12, ink, 5)
					draw_line(Vector2(x, top + 15), Vector2(x + 10, top - 3), ink, 2)
					draw_circle(Vector2(x + 10, top - 3), 3, Color("#ff997a"))
				4:
					for j in range(2):
						draw_rect(Rect2(x + j * 24, top + j * 12, 14, h), ink)
						draw_rect(Rect2(x + j * 24, top + j * 12 + 5, 14, 5), Color("#c78965"))
	draw_rect(Rect2(0, h * 0.62, w, h), Color("#1c2a31"))
	if (moving or docked) and platform < w:
		for x in [platform + 42, platform + w - 42]:
			draw_rect(Rect2(x - 3, 36, 6, h), Color("#142029"))
			draw_rect(Rect2(x - 21, 34, 42, 6), Color("#152831"))
			draw_rect(Rect2(x - 16, 40, 32, 3), Color("#ffd282"))
		draw_rect(Rect2(platform, h - 43, w, 13), Color("#465761"))
		draw_rect(Rect2(platform, h - 43, w, 2), Color("#e9ae64"))

func _draw():
	var w = size.x
	var h = size.y
	if w < 80 or h < 90:
		return
	skyline(w, h)
	var ground_y = h - 20.0
	draw_rect(Rect2(0, ground_y - 7.0, w, 27), Color("#11191e"))
	var sleeper_shift = fmod(scroll_offset, 25.0)
	for i in range(int(w / 25.0) + 2):
		draw_rect(Rect2((i - 1) * 25.0 + sleeper_shift, ground_y - 4.0, 14.0, 14.0), Color("#46504d"))
	draw_line(Vector2(0, ground_y), Vector2(w, ground_y), Color("#829096"), 2.0)
	draw_line(Vector2(0, ground_y + 8.0), Vector2(w, ground_y + 8.0), Color("#55616c"), 2.0)
	draw_consist()
	if icing > 0:
		draw_rect(Rect2(0, h - 30, w, 13), Color(0.58, 0.78, 0.9, float(icing) * 0.035))
	if weather.get("rain", false) or weather.get("freeze", false) or weather.get("phase") == Climate.WARNING:
		var rain = bool(weather.get("rain", false))
		for j in range(105 if rain else 55):
			var px = fmod(float(j * 113) + scroll_offset * 0.65 + precip_offset * (1.4 if rain else 0.42), w)
			var py = fmod(float(j * 41) + precip_offset * (2.5 if rain else 0.6), h)
			if rain:
				draw_line(Vector2(px, py), Vector2(px - 4, py - 12), Color(0.50, 0.72, 0.84, 0.35), 1.0)
			else:
				draw_circle(Vector2(px, py), 1.4, Color(0.82, 0.91, 1.0, 0.68))
	if ui_font and not caption.is_empty():
		draw_rect(Rect2(0, 0, w, 27), Color(0.04, 0.09, 0.13, 0.88))
		var info = "%s · %s %d°C" % [Regions.NAMES[region], weather.get("name", ""), weather.get("outside", 0)]
		if moving:
			info = mode + " · " + info
		var right = 308 if w >= 680 else 0
		draw_string(ui_font, Vector2(12, 19), caption, HORIZONTAL_ALIGNMENT_LEFT, w - right - 24, 14, Color("#e4eeee"))
		if right > 0:
			draw_string(ui_font, Vector2(w - right - 12, 19), info, HORIZONTAL_ALIGNMENT_RIGHT, right, 13, Color("#f2cc90"))
	if moving:
		draw_rect(Rect2(0, h - 4, w, 4), Color("#293f4c"))
		draw_rect(Rect2(0, h - 4, w * progress, 4), Color("#76dfca"))
