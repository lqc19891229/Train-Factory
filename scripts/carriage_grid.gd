extends Control
## Interactive orthographic cutaway. Geometry is independent from screen scaling.
const Data = preload("res://scripts/game_data.gd")
signal module_selected(uid: int)
signal placement_requested(uid: int, car_uid: int, pos: Vector2i)
var game
var car_uid: int = -1
var selected_uid: int = -1
var hover_uid: int = -1
var hover_cell = Vector2i(-1, -1)
var drag_offset = Vector2i.ZERO
var ui_font: Font
var underground = false

func setup(state, vehicle_uid: int, selection: int, font: Font, room: bool = false):
	underground = room
	game = state
	car_uid = vehicle_uid
	selected_uid = selection
	ui_font = font
	custom_minimum_size = Vector2(0, 220)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func():
		hover_uid = -1
		queue_redraw()
	)
	queue_redraw()

func board() -> Rect2:
	if not is_instance_valid(self) or game == null:
		return Rect2()
	var dim: Vector2i = game.car_size(car_uid)
	if dim.x == 0 or dim.y == 0:
		return Rect2()
	var cell = floorf(minf((size.x - 28.0) / dim.x, (size.y - 30.0) / dim.y))
	var extent = Vector2(dim) * maxf(1.0, cell)
	return Rect2((size - extent) / 2, extent)

func cell_size() -> float:
	return board().size.x / maxf(1, game.car_size(car_uid).x)

func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - board().position) / cell_size()).floor())

func fitted_rect(pos: Vector2i, dim: Vector2i) -> Rect2:
	var cell = cell_size()
	return Rect2(board().position + Vector2(pos) * cell, Vector2(dim) * cell)

func text_at(message: String, rect: Rect2, y: float, font_size: int, color: Color):
	if ui_font:
		draw_string(ui_font, Vector2(rect.position.x + 3, rect.position.y + y), message,
			HORIZONTAL_ALIGNMENT_CENTER, maxf(0, rect.size.x - 6), font_size, color)

func _draw():
	if game == null or game.car_index(car_uid) < 0:
		return
	var dim: Vector2i = game.car_size(car_uid)
	var area = board()
	if area.size.x < 1:
		return
	var c = cell_size()
	draw_rect(area.grow(10), Color("#111b21"))
	draw_rect(area.grow(7), Color("#47565a"))
	draw_rect(area.grow(7), Color("#71878a"), false, 2)
	draw_rect(area.grow(2), Color("#1b272b"))
	# Couplers and steel side rails emphasize the hull, not a generic inventory grid.
	if not underground:
		for x in [area.position.x - 11, area.end.x + 2]:
			draw_rect(Rect2(x, area.get_center().y - 14, 9, 28), Color("#899394"))
	else:
		draw_rect(area.grow(8), Color("#907955"), false, 4)
	for y in [area.position.y - 5, area.end.y + 2]:
		draw_line(Vector2(area.position.x + 2, y), Vector2(area.end.x - 2, y), Color("#95aaa6"), 2.0)
	for x in range(dim.x):
		for y in range(dim.y):
			var square = fitted_rect(Vector2i(x, y), Vector2i.ONE).grow(-1)
			draw_rect(square, Color("#2a383d") if (x + y) % 2 == 0 else Color("#293438"))
			draw_rect(square, Color("#425458"), false, 1)
			draw_circle(square.position + Vector2(3, 3), 1.0, Color("#617070"))
			draw_circle(square.end - Vector2(3, 3), 1.0, Color("#617070"))
	for module in game.modules_in_car(car_uid):
		var uid = int(module["uid"])
		var spec = Data.MODULES[module["id"]]
		var footprint: Vector2i = game.module_size(uid, module["rotated"])
		var rect = fitted_rect(module["pos"], footprint).grow(-2)
		var tint: Color = spec["color"]
		draw_rect(Rect2(rect.position + Vector2(2, 3), rect.size), Color("#121719"))
		draw_rect(rect, tint.darkened(0.60))
		draw_rect(rect, tint.lightened(0.1) if uid == selected_uid else tint.darkened(0.05), false, 2 if uid == selected_uid else 1)
		# The stripe indicates orientation, including when the footprint is square.
		if module["rotated"]:
			draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(3, rect.size.y - 8)), tint)
		else:
			draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(rect.size.x - 8, 3)), tint)
		# Original miniature equipment surfaces: vents, status light, steel plate.
		var plate = Rect2(rect.position + Vector2(5, 11), Vector2(rect.size.x - 10, maxf(5, rect.size.y * 0.32)))
		draw_rect(plate, tint.darkened(0.78))
		for vent in range(3):
			var vx = plate.position.x + 4 + vent * 5
			draw_line(Vector2(vx, plate.position.y + 2), Vector2(vx, plate.end.y - 2), tint.darkened(0.35), 2)
		var indicator = Color("#8ee7ab") if int(module["workers"]) > 0 or (spec.get("role", "") == "heater" and module.get("enabled", true)) else Color("#8d9699")
		if not underground:
			var flow = game.last_tick.get("flows", {}).get(uid, {})
			if not flow.is_empty():
				indicator = Color("#8ee7ab") if flow.count > 0 else Color("#ef8585")
				if flow.status.begins_with("停靠") or flow.status.begins_with("计划完成"):
					indicator = Color("#8d9699")
				elif not flow.get("blocked", "").is_empty():
					indicator = Color("#f5c675")
		draw_circle(Vector2(plate.end.x - 6, plate.get_center().y), 3.6, indicator)
		var font_size = mini(13, maxi(10, int(c * 0.27)))
		var short_name = str(spec["tag"])
		var compact = rect.size.x < 65
		text_at(short_name if compact else short_name + " #" + str(uid), rect, rect.size.y - (4 if rect.size.y < 65 else 22), font_size, Color("#f5f0e6"))
		if rect.size.y >= 65:
			text_at("#%d · %d人" % [uid, module["workers"]] if compact else "工人 %d" % module["workers"], rect, rect.size.y - 6, 10 if compact else 11, Color("#cad8d7"))
		if uid == selected_uid:
			draw_rect(rect.grow(1), Color("#f5c675"), false, 2.5)
	if hover_uid != -1 and game.modules.has(hover_uid):
		var hover_module = game.modules[hover_uid]
		var ghost = fitted_rect(hover_cell, game.module_size(hover_uid, hover_module["rotated"])).grow(-2)
		var valid = game.can_place(hover_uid, car_uid, hover_cell, hover_module["rotated"])
		var shade = Color("#77d8ad") if valid else Color("#ef8585")
		draw_rect(ghost, Color(shade.r, shade.g, shade.b, 0.26))
		draw_rect(ghost, shade, false, 2)

func _gui_input(event: InputEvent):
	if game == null or car_uid == -1:
		return
	if event is InputEventMouseMotion and not get_viewport().gui_is_dragging():
		hover_uid = -1
		if game.phase == "station" and game.modules.has(selected_uid) and board().has_point(event.position):
			var cell = cell_at(event.position)
			var stored = game.modules[selected_uid]["car_uid"] == -1
			if stored or game.module_at(car_uid, cell) == -1:
				hover_uid = selected_uid
				hover_cell = cell
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and board().has_point(event.position):
		if get_viewport().gui_is_dragging():
			return
		var cell = cell_at(event.position)
		var uid = game.module_at(car_uid, cell)
		var placing_stored = game.phase == "station" and game.modules.has(selected_uid) and game.modules[selected_uid]["car_uid"] == -1
		if placing_stored:
			# Keep the selected stored module on an invalid click, so the player
			# can try another cell instead of accidentally selecting a blocker.
			if game.can_place(selected_uid, car_uid, cell, game.modules[selected_uid]["rotated"]):
				placement_requested.emit(selected_uid, car_uid, cell)
		elif uid != -1:
			module_selected.emit(uid)
		elif game.phase == "station" and game.modules.has(selected_uid):
			var module = game.modules[selected_uid]
			if game.can_place(selected_uid, car_uid, cell, module["rotated"]):
				placement_requested.emit(selected_uid, car_uid, cell)
		accept_event()

func _get_drag_data(at_position: Vector2) -> Variant:
	if game.phase != "station" or not board().has_point(at_position):
		return null
	var cell = cell_at(at_position)
	var uid = game.module_at(car_uid, cell)
	if uid == -1:
		return null
	drag_offset = cell - game.modules[uid]["pos"]
	var preview = Label.new()
	preview.text = Data.MODULES[game.modules[uid]["id"]]["name"] + " #" + str(uid)
	preview.modulate = Color("#ffe1a3")
	preview.add_theme_font_size_override("font_size", 16)
	set_drag_preview(preview)
	return {"module_uid": uid, "offset": drag_offset}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary or not data.has("module_uid") or not game.modules.has(data["module_uid"]):
		return false
	hover_uid = int(data["module_uid"])
	hover_cell = cell_at(at_position) - data.get("offset", Vector2i.ZERO)
	queue_redraw()
	return game.can_place(hover_uid, car_uid, hover_cell, game.modules[hover_uid]["rotated"])

func _drop_data(at_position: Vector2, data: Variant):
	var uid = int(data["module_uid"])
	var pos = cell_at(at_position) - data.get("offset", Vector2i.ZERO)
	hover_uid = -1
	queue_redraw()
	placement_requested.emit(uid, car_uid, pos)

func _notification(what: int):
	if what == NOTIFICATION_DRAG_END:
		hover_uid = -1
		queue_redraw()
