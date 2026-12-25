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

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func update_train(cars: Array, travel: bool, message: String, font: Font, climate: Dictionary = {}, ice: int = 0):
	car_list = cars
	moving = travel
	caption = message
	ui_font = font
	weather = climate
	icing = ice
	queue_redraw()

func _process(delta: float):
	if moving:
		scroll_offset = fmod(scroll_offset + delta * 60.0, 8000.0)
	if weather.get("rain", false) or weather.get("freeze", false):
		precip_offset = fmod(precip_offset + delta * 70.0, 12000.0)
	if moving or weather.get("rain", false) or weather.get("freeze", false):
		queue_redraw()

func _draw():
	var w = size.x
	var h = size.y
	if w <= 0.0 or h <= 0.0:
		return
	draw_rect(Rect2(0, 0, w, h), Color("#141f2a"))
	draw_rect(Rect2(0, h * 0.57, w, h * 0.43), Color("#1c252b"))
	# Distant skyline, low sun and illuminated windows.
	draw_circle(Vector2(w * 0.83, h * 0.22), 22, Color("#734b44"))
	for layer in range(2):
		var spacing = 64.0 if layer == 0 else 98.0
		var shift = fmod(scroll_offset * (0.32 if layer == 0 else 0.65), spacing)
		for i in range(int(w / spacing) + 3):
			var x = float(i) * spacing - spacing - shift
			var pattern = i + int(scroll_offset / spacing)
			var height = 15.0 + float((pattern * 31 + layer * 7) % 42)
			var bottom = h * (0.62 if layer == 0 else 0.76)
			var bw = spacing * 0.8
			var c = Color("#202c38") if layer == 0 else Color("#263139")
			draw_rect(Rect2(x, bottom - height, bw, height), c)
			draw_rect(Rect2(x + bw * 0.12, bottom - height - 8, 7, 8), c)
			if layer == 1:
				draw_line(Vector2(x + bw * 0.65, bottom - height), Vector2(x + bw * 0.65, bottom - height - 19), Color("#4a5050"), 2.0)
				draw_rect(Rect2(x + bw * 0.16, bottom - height + 8.0, 7, 3), Color("#b37943"))
				draw_rect(Rect2(x + bw * 0.40, bottom - height + 8.0, 7, 3), Color("#538e92"))
	var ground_y = h - 20.0
	draw_rect(Rect2(0, ground_y - 7.0, w, 27), Color("#11191e"))
	var sleeper_shift = fmod(scroll_offset * 2.0, 25.0)
	for i in range(int(w / 25.0) + 2):
		draw_rect(Rect2(i * 25.0 - sleeper_shift, ground_y - 4.0, 14.0, 14.0), Color("#46504d"))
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
		var title = "零号引擎" if i == 0 else "%d号%s" % [i, Data.CARRIAGES[car_list[i - 1]["id"]]["name"]]
		var body = Rect2(x, y, car_w, body_h)
		draw_rect(Rect2(x + 4, y + 4, car_w, body_h + 4), Color("#0d141a"))
		draw_rect(body, Color("#26323a"))
		draw_rect(body, base, false, 2.0)
		draw_rect(Rect2(x + 3, y + 3, car_w - 6, 8), base.darkened(0.2))
		draw_rect(Rect2(x + 6, y + body_h - 14.0, car_w - 12, 10), base.darkened(0.60))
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
			draw_circle(wheel_pos, 2.5, base)
		if i < count - 1:
			draw_line(Vector2(x + car_w, ground_y - 19.0), Vector2(x + car_w + 9, ground_y - 19.0), Color("#9aa6ad"), 3.0)
		if ui_font:
			draw_string(ui_font, Vector2(x + 2, y + body_h - 5), title, HORIZONTAL_ALIGNMENT_CENTER, car_w - 4, 11, Color("#e3e8eb"))
	if icing > 0:
		draw_rect(Rect2(0, h - 30, w, 13), Color(0.58, 0.78, 0.9, float(icing) * 0.035))
	if weather.get("rain", false) or weather.get("freeze", false):
		var rain = bool(weather.get("rain", false))
		for j in range(75):
			var px = fmod(float(j * 113) + precip_offset * (1.4 if rain else 0.42), w)
			var py = fmod(float(j * 41) + precip_offset * (2.5 if rain else 0.6), h)
			if rain:
				draw_line(Vector2(px, py), Vector2(px - 4, py - 12), Color(0.50, 0.72, 0.84, 0.35), 1.0)
			else:
				draw_circle(Vector2(px, py), 1.4, Color(0.82, 0.91, 1.0, 0.68))
	if ui_font and not caption.is_empty():
		draw_string(ui_font, Vector2(12, 21), caption, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 15, Color("#cfdfdf"))
