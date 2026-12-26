extends Control
## Underground cutaway. The simulation supplies occupancy, activity and construction.
const Development = preload("res://scripts/city_development.gd")
const Survival = preload("res://scripts/city_survival.gd")
const INK = Color("#101c27")
const STEEL = Color("#486074")
const GOLD = Color("#ffc477")
const MINT = Color("#74dacc")
var district: Dictionary
var housing: int
var phase = 0.0
var elapsed = 0.0

func setup(city: Dictionary):
	district = Development.district(city)
	housing = Survival.housing(city)
	custom_minimum_size.y = 172
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(district.active + district.extracted + district.orders > 0)

func _process(delta: float):
	elapsed += delta
	if elapsed < 0.06 or not is_visible_in_tree():
		return
	phase = fmod(phase + elapsed / 5.0, 1.0)
	elapsed = 0.0
	queue_redraw()

func box(x, y, w, h, color):
	draw_rect(Rect2(x, y, w, h), color)

func beam(x, y, a, b, color, thickness = 2):
	draw_line(Vector2(x, y), Vector2(a, b), color, thickness, true)

func landmark():
	var light = MINT if district.extracted > 0 or district.active > 0 else STEEL
	match district.kind:
		"矿业站", "回收站", "废墟站":
			for foot in [22, 102]:
				beam(foot, 137, 62, 45, STEEL, 7)
			for y in [70, 95, 120]:
				beam(62 - (y - 45) * 0.44, y, 62 + (y - 45) * 0.44, y, STEEL)
			var pivot = Vector2(62, 44)
			draw_circle(pivot, 14, INK)
			draw_arc(pivot, 13, 0, TAU, 24, light, 3)
			for i in range(6):
				var angle = TAU * (i / 6.0 + (phase if district.extracted > 0 else 0.0))
				draw_line(pivot, pivot + Vector2.RIGHT.rotated(angle) * 12, light, 2)
			var lift = 78 + (sin(phase * TAU) * 23 if district.extracted > 0 else 0)
			beam(49, 44, 49, lift, GOLD, 1)
			box(42, lift, 14, 10, GOLD)
		"农业站":
			draw_circle(Vector2(64, 134), 49, Color("#225251"))
			for r in [16, 32, 49]:
				draw_arc(Vector2(64, 134), r, PI, TAU, 32, MINT, 2)
			for i in range(4):
				box(35 + i * 16, 117, 8, 17, Color("#9ccb81"))
		"首府", "科研遗址":
			box(39, 83, 50, 54, STEEL)
			draw_circle(Vector2(64, 84), 25, STEEL)
			draw_arc(Vector2(64, 53), 30, 0.25, 2.65, 28, MINT, 5)
			beam(65, 82, 74, 46, MINT)
			draw_circle(Vector2(74, 46), 4, GOLD)
			for i in range(3):
				box(44, 90 + i * 13, 40, 4, light)
		"工业城市", "能源站":
			for i in range(3):
				box(24 + i * 28, 43 + i * 16, 19, 96, STEEL)
				box(22 + i * 28, 43 + i * 16, 23, 6, light)
				box(25 + i * 28, 59 + i * 16, 17, 6, Color("#bd7254"))
		_:
			box(25, 66, 78, 72, STEEL)
			box(18, 58, 92, 10, GOLD)
			for i in range(3):
				box(31 + i * 24, 78, 17, 58, INK)
				box(31 + i * 24, 80, 17, 4, light)

func _draw():
	if size.x < 1 or district.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(size.x / 520.0, size.y / 172.0))
	box(0, 0, 520, 172, INK)
	for i in range(16):
		box(0, 12 + i * 8, 520, 8, INK.lerp(Color("#476577"), i / 18.0))
	for i in range(13):
		box(i * 42, 0, 43, 8 + (i * 13) % 19, INK)
		box(i * 42, 14, 42, 3, STEEL)
		if i % 3 == 1:
			beam(i * 42, 14, i * 42, 31, STEEL)
			box(i * 42 - 8, 31, 16, 3, GOLD)
	for i in range(20):
		var y = 117 - (i * 31) % 48 - district.level * 6
		box(i * 27, y, 24, 130, Color("#253949"))
	landmark()
	# Each additional tier adds a permanent block. Light windows by occupancy.
	var blocks = 2 + district.level
	var lit = roundi(20.0 * blocks * district.population / housing)
	for i in range(blocks):
		var x = 121 + i * 33
		var y = 81 - (i % 3) * 10
		box(x, y, 30, 139 - y, INK)
		box(x - 1, y - 4, 32, 4, STEEL)
		for j in range(20):
			box(x + 3 + j % 4 * 7, y + 5 + floori(j / 4.0) * 10, 4, 5, GOLD if j * blocks + i < lit else STEEL)
	if district.delivered > 0:
		var x = 121 + blocks * 33
		var y = 130 - 60.0 * district.delivered / district.required
		for dx in [0, 24]:
			beam(x + dx, 137, x + dx, y, GOLD)
		for at in range(134, int(y), -10):
			beam(x, at, x + 24, at - 9, STEEL)
		beam(x - 4, y, x + 29, y, GOLD, 4)
	for i in range(district.level):
		var x = 328 + i * 19
		box(x, 64 - i * 7, 12, 70, STEEL)
		box(x, 69 - i * 7, 12, 5, GOLD)
		if district.active > 0:
			var t = fmod(phase * 2 + i * 0.3, 1.0)
			draw_circle(Vector2(x + 6 + t * 10, 59 - i * 7 - t * 32), 4 + t * 6, Color(0.8, 0.9, 1, 0.45 * (1 - t)))
	box(322, 91, 84, 48, INK)
	for i in range(4):
		box(328 + i * 19, 100, 14, 21, MINT if i < district.active else STEEL)
	for i in range(3):
		box(418 + i * 33, 103, 29, 34, INK)
		box(415 + i * 33, 99, 35, 9, GOLD if i < district.orders else STEEL)
		box(424 + i * 33, 113, 17, 10, Color("#83573e"))
	box(0, 137, 520, 35, INK)
	for y in [144, 160]:
		box(0, y, 520, 2, STEEL)
	if district.orders > 0:
		var x = -60 + phase * 580
		box(x, 145, 56, 12, GOLD)
		box(x + 4, 147, 39, 6, INK)
		for dx in [9, 47]:
			draw_circle(Vector2(x + dx, 158), 4, STEEL)
