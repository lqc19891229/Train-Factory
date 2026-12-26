extends SceneTree

const State = preload("res://scripts/run_state.gd")
const View = preload("res://scripts/train_view.gd")
const Climate = preload("res://scripts/weather.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = State.new()
	game.persist_archive = false
	game.start(36)
	var view = View.new()
	root.add_child(view)
	view.size = Vector2(1024, 147)
	view.set_process(false)
	for i in range(5):
		game.station = game.station.duplicate()
		game.station.pos = Vector2(i + 1, 1)
		view.update_train(game, "Station", ThemeDB.fallback_font, true)
		assert(view.region == i)
		for phase in range(4):
			view.weather = {"phase": phase, "rain": phase == Climate.ICE_RAIN}
			view._process(0.5)
			view.queue_redraw()
			await process_frame
			assert(view.scroll_offset == 0.0)
	game.start(36)
	view.size = Vector2(1200, 400)
	for kind in ["freight", "food", "workshop", "electronics", "smelter"]:
		game.add_car(kind)
	var food = game.add_module("bio")
	assert(game.place_module(food, game.cars[3].uid, Vector2i.ZERO))
	var snapshot = game.inventory.duplicate(true)
	var clock = game.clock
	view.update_train(game, "Inspect", ThemeDB.fallback_font, true)
	view.inspect_cars(game, game.cars[0].uid)
	assert(view.rooms.size() == 7 and view.rooms[0].parts == ["material", "chemical"])
	assert(view.rooms[3].parts == ["bio"] and view.rooms[2].parts.is_empty())
	assert(view.vehicle_rect(7).end.x <= view.size.x)
	assert(view.art.get_width() == 1672)
	await process_frame
	var picks = []
	view.picked.connect(func(uid): picks.append(uid))
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = view.vehicle_rect(3).get_center()
	view.zoom_at(1, click.position.x)
	assert(view.hit(click.position) == 3)
	click.pressed = true
	view._gui_input(click)
	var drag = InputEventMouseMotion.new()
	drag.position = click.position - Vector2(70,0)
	view._gui_input(drag)
	click.pressed = false
	view._gui_input(click)
	assert(picks.is_empty() and view.pan > 0)
	click.position = view.vehicle_rect(2).get_center()
	click.pressed = true
	view._gui_input(click)
	click.pressed = false
	view._gui_input(click)
	assert(picks == [game.cars[1].uid])
	view.zoom_at(0, 600)
	assert(view.pan == 0 and game.inventory == snapshot and game.clock == clock)
	var previous = 0.0
	for mode in ["eco", "normal", "express"]:
		game.start(36)
		game.set_engine_mode(mode)
		view.update_train(game, "Station", ThemeDB.fallback_font, true)
		game.depart(0)
		assert(game.phase == "travel")
		view.update_train(game, "Departure", ThemeDB.fallback_font)
		view._process(3.0)
		assert(view.speed > previous)
		previous = view.speed
		var offset = view.scroll_offset
		view.update_train(game, "Refresh", ThemeDB.fallback_font)
		assert(view.scroll_offset == offset and view.speed == previous)
		game.run_to_station()
		view.update_train(game, "Arrival", ThemeDB.fallback_font)
		var braking_distance = -view.platform
		view._process(5.0)
		assert(view.docked and view.speed == 0.0 and is_equal_approx(view.scroll_offset - offset, braking_distance))
		await process_frame
	print("V0.26.0 TRAIN VIEW PASS")
	quit()
