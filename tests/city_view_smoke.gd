extends SceneTree
const State = preload("res://scripts/run_state.gd")
const City = preload("res://scripts/city_development.gd")
const Economy = preload("res://scripts/city_economy.gd")
const View = preload("res://scripts/city_view.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = State.new()
	game.persist_archive = false
	game.start(36)
	for original in game.world_stations.values():
		var city = original.duplicate(true)
		for level in range(1, 5):
			var view = View.new()
			Economy.consume_and_produce(city)
			view.setup(city)
			view.size = Vector2(520, 172)
			root.add_child(view)
			await process_frame
			assert(view.district.level == level and view.district.delivered == 0)
			assert(view.district.orders == city.contracts.size())
			for item in view.district.output:
				assert(view.district.output[item] == city.last_industry[item].output)
			view.queue_free()
			if level == 4:
				assert(view.district.required == 0 and city.development_completed.size() == 3)
				break
			var stage = City.current(city)
			for item in stage.needs:
				City.contribute(city, item, stage.needs[item])
		city.survival.stability = 25
		assert(City.district(city).recovery == "危机")
	var home = game.station
	assert(game.city_changes(home).is_empty())
	var snapshot = game.city_snapshot(home)
	game.depart(0)
	assert(home.departure_snapshot == snapshot)
	game.run_to_station()
	assert(game.phase == "station")
	var path = "user://city23_%d.save" % Time.get_ticks_usec()
	assert(game.save_campaign(path))
	game.start(77)
	assert(game.load_campaign(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	home = game.world_stations[City.CAPITAL]
	assert(home.departure_snapshot == snapshot)
	home.population = snapshot.population + 4
	assert(game.city_changes(home).contains("人口 +4"))
	for i in range(game.routes.size()):
		if game.routes[i].station.id == City.CAPITAL:
			game.depart(i)
			game.run_to_station()
			break
	assert(game.phase == "station" and game.station.id == City.CAPITAL)
	assert(game.station.departure_snapshot == snapshot)
	print("V0.25.2 CITY VIEW PASS")
	quit()
