extends Control
## Lightweight, asset-free train visualization. All artwork is original procedural drawing.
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

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func update_train(game, message: String, font: Font, reset := false):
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
	var count = car_list.size() + 1
	var car_w = clampf((w - 38.0) / float(count) - 9.0, 55.0, 153.0)
	var total = count * (car_w + 9.0) - 9.0
	var x_start = (w - total) * 0.5
	var body_h = minf(64.0, h * 0.5)
	var y = ground_y - body_h - 10.0
	for i in range(count):
		var x = x_start + i * (car_w + 9.0)
		var base = Color("#314653") if i == 0 else Data.CARRIAGES[car_list[i - 1]["id"]]["color"]
		var title = "零号引擎" if i == 0 else "%d号%s" % [i, Data.car_name(car_list[i - 1])]
		var body = Rect2(x, y, car_w, body_h)
		draw_rect(Rect2(x + 4, y + 4, car_w, body_h + 4), Color("#0d141a"))
		if i == 0:
			draw_colored_polygon(PackedVector2Array([Vector2(x - 13, y + body_h), Vector2(x + 1, y + 11), Vector2(x + 1, y + body_h)]), Color("#537080"))
			draw_rect(Rect2(x + 7, y - 6, car_w * 0.42, 6), Color("#182731"))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 9, y + 42), Vector2(x - 154, y + 23), Vector2(x - 154, ground_y)]), Color(1, 0.85, 0.5, 0.14))
			draw_circle(Vector2(x - 8, y + 42), 3, Color("#ffdd8e"))
		draw_rect(body, Color("#26323a"))
		draw_rect(body, base, false, 2.0)
		draw_rect(Rect2(x + 3, y + 3, car_w - 6, 8), base.darkened(0.2))
		draw_rect(Rect2(x + 6, y + body_h - 14.0, car_w - 12, 10), base.darkened(0.60))
		if i > 0:
			for mark in range(Data.car_level(car_list[i - 1]) - 1):
				draw_rect(Rect2(x + 6 + mark * 7, y + 5, 4, 4), Color("#ffe2a4"))
		if i == 0:
			draw_rect(Rect2(x + 8, y + 15, car_w * 0.37, 20), Color("#62b6ba"))
			draw_rect(Rect2(x + car_w * 0.58, y + 18, car_w * 0.29, 5), Color("#dcab62"))
			draw_rect(Rect2(x + 6, y + body_h - 8, 13, 4), Color("#eac88a"))
		else:
			for j in range(3):
				var win_w = (car_w - 26.0) / 3.0
				var win_x = x + 8.0 + float(j) * (win_w + 5.0)
				var warm = float(car_list[i - 1].get("temp", 18))
				var window = Color("#d6ad65") if warm >= 10 else (Color("#719ead") if warm >= 0 else Color("#46677f"))
				draw_rect(Rect2(win_x, y + 16.0, win_w, 18.0), window)
				draw_rect(Rect2(win_x + 2, y + 18, maxf(2, win_w - 4), 3), base.lightened(0.25))
		for j in range(2):
			var wheel_pos = Vector2(x + 15.0 + float(j) * (car_w - 30.0), ground_y - 6.0)
			draw_circle(wheel_pos, 7, Color("#111b21"))
			draw_arc(wheel_pos, 7, 0, TAU, 16, Color("#71818a"), 1.5)
			for spoke in range(4):
				var arm = Vector2.RIGHT.rotated(-scroll_offset / 7.0 + spoke * PI / 2)
				draw_line(wheel_pos, wheel_pos + arm * 6, Color("#adbabe"), 1.4)
			draw_circle(wheel_pos, 2.5, base)
		if i < count - 1:
			draw_line(Vector2(x + car_w, ground_y - 19.0), Vector2(x + car_w + 9, ground_y - 19.0), Color("#9aa6ad"), 3.0)
		if ui_font:
			draw_string(ui_font, Vector2(x + 2, y + body_h - 5), title, HORIZONTAL_ALIGNMENT_CENTER, car_w - 4, 11, Color("#e3e8eb"))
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
