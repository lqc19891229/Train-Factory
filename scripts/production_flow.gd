extends Control
## One looping illustration of a batch, never a simulation clock.
var active = false
var phase = 0.0
var accent = Color("#83dec4")
var elapsed = 0.0

var machine = ""

func setup(running: bool, tint: Color, kind: String = ""):
	machine = kind
	active = running
	accent = tint
	custom_minimum_size.y = 38
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(active)

func _process(delta: float):
	elapsed += delta
	if elapsed < 0.04 or not is_visible_in_tree():
		return
	phase = fmod(phase + elapsed / 3.0, 1.0)
	elapsed = 0.0
	queue_redraw()

func _draw():
	var mid = size.x * 0.5
	if mid < 50:
		return
	var belt = Color("#48616a")
	var gold = Color("#efbb71")
	draw_rect(Rect2(0, 0, size.x, 38), Color("#101c24"))
	draw_line(Vector2(10, 26), Vector2(size.x - 10, 26), belt, 6)
	for x in range(12, int(size.x) - 9, 14):
		draw_circle(Vector2(x, 26), 2, Color("#182930"))
	for edge in [8.0, size.x - 22.0]:
		draw_rect(Rect2(edge, 10, 14, 18), belt)
		for y in [13, 18, 23]:
			draw_line(Vector2(edge + 3, y), Vector2(edge + 11, y), Color("#99b0b3"), 2)
	var press = 0.0
	if active:
		if phase < 0.4:
			var x = lerpf(22, mid - 17, phase / 0.4)
			draw_rect(Rect2(x - 5, 13, 10, 10), gold)
			draw_line(Vector2(x - 3, 15), Vector2(x + 3, 21), gold.darkened(0.4), 2)
		elif phase < 0.6:
			press = sin((phase - 0.4) * 5 * PI)
		else:
			var x = lerpf(mid + 17, size.x - 22, (phase - 0.6) / 0.4)
			for y in [15, 20]:
				draw_rect(Rect2(x - 7, y, 14, 3), accent)
	var light = accent if active else belt
	draw_rect(Rect2(mid - 19, 3, 38, 31), Color("#20333a"))
	draw_rect(Rect2(mid - 19, 3, 38, 31), light, false, 2)
	if machine == "rolling":
		for side in [-1, 1]:
			var center = Vector2(mid + side * 8, 18)
			draw_circle(center, 7, light)
			draw_line(center, center + Vector2.RIGHT.rotated(side * phase * TAU * 3) * 6, belt, 2)
		return
	if machine == "material":
		draw_rect(Rect2(mid - 12, 9, 24, 17), belt)
		for i in range(3):
			var h = 4 + (sin(phase * TAU * 4 + i) + 1) * 5 if active else 3.0
			draw_rect(Rect2(mid - 10 + 7 * i, 24 - h, 5, h), gold if active else light)
		return
	if machine in ["chemical", "bio", "energy"]:
		for i in range(3):
			var x = mid - 9 + i * 9
			draw_rect(Rect2(x - 3, 8, 6, 21), belt)
			draw_circle(Vector2(x, 26 - 15 * fmod(phase * 2 + i / 3.0, 1.0)), 2.5, light)
		return
	draw_rect(Rect2(mid - 10, 7, 20, 7 + press * 10), light)
	draw_rect(Rect2(mid - 10, 25, 20, 4), gold if press > 0 else belt)
