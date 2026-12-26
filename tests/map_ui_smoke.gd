extends SceneTree

func _initialize():
	call_deferred("run")

func press(parent: Node, title: String):
	for node in parent.find_children("*", "Button", true, false):
		if node.text == title and not node.disabled and node.is_visible_in_tree():
			node.pressed.emit()
			return
	assert(false, "Missing action: " + title)

func settle():
	for i in range(4):
		await process_frame

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.game.persist_archive = false
	scene.action("start", [36])
	await settle()
	var map = scene.map_view
	var width = map.size.x
	print("Home ", scene.size, " map ", map.size, " badges ", map.badges.size())
	assert(width > scene.size.x * 0.90 and map.size.y > scene.size.y * 0.65)
	assert(not scene.train.is_visible_in_tree() and not scene.drawer.visible)
	press(scene.toolbar, "列车")
	await settle()
	print("Train ", scene.drawer.size, " map ", map.size, " scroll ", scene.scrolls[0].get_h_scroll_bar().visible)
	assert(not scene.scrolls[0].get_h_scroll_bar().visible)
	assert(scene.train.is_visible_in_tree() and not map.is_visible_in_tree() and scene.train.size.x > width * 0.9)
	scene.train.picked.emit(scene.game.cars[1].uid)
	await settle()
	assert(scene.center_mode == "module" and scene.selected_car_uid == scene.game.cars[1].uid)
	press(scene.center_content, "剖面")
	await settle()
	scene.train.picked.emit(-1)
	await settle()
	assert(scene.center_mode == "energy")
	press(scene.center_content, "车厢")
	await settle()
	assert(scene.center_mode == "module")
	press(scene.drawer, "关闭  ×")
	await settle()
	assert(is_equal_approx(map.size.x, width))
	var id = scene.game.routes[0].station.id
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert(map.badges.size() == scene.game.world.nodes.size())
	for badge in map.badges.values():
		assert(Rect2(Vector2.ZERO, map.size).encloses(badge))
	for layer in range(map.LAYERS.size()):
		scene.action("map_layer", [layer])
		await settle()
		assert(map.layer == layer and scene.game.clock == 0)
		if layer in [1, 2, 3, 4, 6]:
			assert(not map.captions[id].is_empty())
	scene.action("map_layer", [0])
	var cursor = map.project(Vector2(2, 1))
	var fixed = map.unproject(cursor)
	map.zoom_at(cursor, 1.5)
	assert(map.unproject(cursor).is_equal_approx(fixed))
	map.reset_camera()
	click.position = map.project(scene.game.world.nodes[id].pos)
	map._gui_input(click)
	var drag = InputEventMouseMotion.new()
	drag.position = click.position + Vector2(75, 0)
	map._gui_input(drag)
	click.pressed = false
	map._gui_input(click)
	await settle()
	assert(not scene.drawer.visible and map.center.x < 3)
	map.reset_camera()
	await settle()
	click.pressed = true
	click.position = map.badges[id].get_center()
	map._gui_input(click)
	click.pressed = false
	map._gui_input(click)
	await create_timer(0.35).timeout
	await settle()
	assert(scene.selected_station_id == id and scene.center_mode == "node")
	press(scene.center_content, "市场")
	await settle()
	assert(scene.center_mode == "city_market")
	scene.action("center_mode", ["node"])
	press(scene.center_content, "合同")
	await settle()
	assert(scene.center_mode == "city_orders")
	scene.action("center_mode", ["map"])
	await settle()
	click.pressed = true
	click.double_click = true
	click.position = map.project(scene.game.world.nodes[id].pos)
	map._gui_input(click)
	await settle()
	assert(map.zoom >= 2 and map.center == scene.game.world.nodes[id].pos)
	map.set_follow(true)
	press(scene.center_content, "驶向此站（按当前时钟）")
	await settle()
	assert(scene.game.phase == "travel" and not scene.drawer.visible)
	press(scene.map_tools, "推进 1 回合")
	await settle()
	assert(scene.game.clock == 1)
	map._process(2.0)
	assert(map.center.is_equal_approx(scene.game.train_position()))
	assert(map.consist().size() == scene.game.cars.size() + 1)
	press(scene.map_tools, "到站")
	await settle()
	assert(scene.game.station.id == id and scene.game.phase == "station")
	press(scene.toolbar, "市场")
	await settle()
	var event = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	scene._unhandled_input(event)
	await settle()
	assert(not scene.drawer.visible and map.size.x == width)
	map.reset_camera()
	map.path.assign([Vector2(1, 1), Vector2(2, 1)])
	map.head = Vector2(2, 1.02)
	var train = map.consist()
	assert(is_equal_approx(train[0][1], PI / 2) and is_zero_approx(train[-1][1]))
	print("V0.26.0 MAP UI PASS")
	quit()
