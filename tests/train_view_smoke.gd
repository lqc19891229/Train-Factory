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
	print("V0.25.2 TRAIN VIEW PASS")
	quit()
