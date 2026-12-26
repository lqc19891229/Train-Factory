extends Control
const Weather = preload("res://scripts/weather.gd")
signal node_selected(id: String)
var game
var forecast_offset = 0
var selected = ""
var map_font: Font
var planned = {}
var badges = {}

func setup(state, future: int, selected_id: String, font: Font):
	game = state
	forecast_offset = future
	selected = selected_id
	map_font = font
	planned = game.rail_plan(selected_id) if game.phase != "ended" and game.world.nodes.has(selected_id) and selected_id != game.station["id"] else {}
	custom_minimum_size = Vector2(0, 290)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func project(pos: Vector2) -> Vector2:
	return Vector2(66 + pos.x / 6.0 * (size.x - 132), 65 + pos.y / 2.0 * (size.y - 138))

func _draw():
	if game == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#14212a"))
	# Weather is sampled at map coordinates, with the same forecast function as travel.
	var tick = game.clock + forecast_offset
	var colors = [Color("#192e30"), Color("#75512b"), Color("#772e40"), Color("#255072")]
	var cell = Vector2(size.x / 48.0, size.y / 24.0)
	for x in range(48):
		for y in range(24):
			var point = Vector2((x + 0.5) * cell.x, (y + 0.5) * cell.y)
			var pos = Vector2((point.x - 66) * 6.0 / maxf(1, size.x - 132), (point.y - 65) * 2.0 / maxf(1, size.y - 138))
			var weather = Weather.at_position(pos, tick, 0, game.world.front_offset)
			draw_rect(Rect2(Vector2(x, y) * cell, cell + Vector2.ONE), colors[weather["phase"]])
	badges.clear()
	for x in range(0, int(size.x), 36):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.8, 1, 1, 0.045))
	for y in range(0, int(size.y), 36):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.8, 1, 1, 0.045))
	for edge in game.world.edges:
		var a = project(game.world.nodes[edge["a"]]["pos"])
		var b = project(game.world.nodes[edge["b"]]["pos"])
		var adjacent = game.phase == "station" and game.station["id"] in [edge["a"], edge["b"]]
		draw_line(a, b, Color("#101820"), 5.0, true)
		var track = game.track_profile(edge["a"], edge["b"], tick)
		var rail_color = Color("#8195a2") if int(track["tier"]) == 1 else Color("#91d4c6")
		if int(track["condition"]) <= 70:
			rail_color = Color("#e8a34f")
		if int(track["condition"]) == 0:
			rail_color = Color("#eb6d78")
		if adjacent and int(track["condition"]) > 0:
			if int(track["condition"]) > 70:
				rail_color = Color("#e8be7b")
			for i in range(game.routes.size()):
				var target_id = game.routes[i]["station"]["id"]
				if target_id in [edge["a"], edge["b"]]:
					if not game.forecast_route(i, tick)["safe"]:
						rail_color = Color("#eb6d78")
					break
		draw_line(a, b, rail_color, 2.1 if int(track["tier"]) == 1 else 3.0, true)
		if int(track["condition"]) == 0:
			var mid = a.lerp(b, 0.5)
			draw_line(mid - Vector2(5, 5), mid + Vector2(5, 5), Color("#f4b0ad"), 2.0)
			draw_line(mid - Vector2(5, -5), mid + Vector2(5, -5), Color("#f4b0ad"), 2.0)
	if planned.get("found", false):
		for action in planned["actions"]:
			if action["kind"] == "travel":
				var a = project(game.world.nodes[action["from"]]["pos"])
				var b = project(game.world.nodes[action["to"]]["pos"])
				draw_line(a, b, Color("#65d3c6"), 4.0, true)
	for id in game.world.nodes:
		var point = project(game.world.nodes[id]["pos"])
		var visited = game.world_stations[id]["name"] in game.visited
		var color = Color("#91d4c6") if visited else Color("#d2dde2")
		if game.outposts.has(id):
			color = Color("#f3bf70")
		draw_circle(point, 10, Color("#13212c"))
		draw_circle(point, 7, color)
		if id == game.CAPITAL_ID:
			draw_arc(point, 13, 0, TAU, 32, Color("#f3bf70"), 3.0, true)
		if id == selected:
			draw_arc(point, 14, 0, TAU, 32, Color("#ffffff"), 2.0, true)
		var built = game.world_stations[id].development_completed.size()
		for stage in range(built):
			draw_rect(Rect2(point + Vector2(-8 + stage * 6, -21), Vector2(4, 5)), Color("#ffce80"))
		if map_font:
			var title = str(game.world_stations[id].name)
			var width = minf(150, (size.x - 132) / 6.0 - 6)
			var font_size = 15 if width >= 136 else 12
			if width < 114:
				title = title.split(" · ")[0]
			if width < 80:
				title = id
			width = clampf(map_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 20, 44, maxf(44, width))
			var badge = Rect2(clampf(point.x - width / 2, 2, size.x - width - 2), point.y + 19, width, 26)
			badges[id] = badge
			draw_rect(badge, Color("#0f1e26"))
			if id == selected:
				draw_rect(badge, Color("#65d3c6"), false, 1)
			draw_string(map_font, badge.position + Vector2(2, 18), title, HORIZONTAL_ALIGNMENT_CENTER, width - 4, font_size, Color("#ecf6f4"))
	var train_point = project(game.train_position())
	draw_circle(train_point, 15, Color("#14212a"))
	draw_circle(train_point, 11, Color("#ff6976") if not game.fatal_weather.is_empty() else Color("#ffb657"))
	draw_rect(Rect2(train_point - Vector2(7, 4), Vector2(14, 8)), Color("#302c24"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#50616a"), false, 1.0)

func _get_tooltip(at_position: Vector2) -> String:
	for id in game.world.nodes:
		if project(game.world.nodes[id].pos).distance_to(at_position) < 23 or badges.get(id, Rect2()).has_point(at_position):
			var city = game.world_stations[id]
			return "%s · %s · Lv.%d" % [city.name, city.city_type, city.development]
	return ""

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id in game.world.nodes:
			if project(game.world.nodes[id]["pos"]).distance_to(event.position) < 23 or badges.get(id, Rect2()).has_point(event.position):
				node_selected.emit(id)
				accept_event()
				return
