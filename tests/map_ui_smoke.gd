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
	assert(scene.train.is_visible_in_tree() and map.is_visible_in_tree() and map.size.x < width)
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
	click.position = map.badges[id].get_center()
	map._gui_input(click)
	await settle()
	assert(scene.selected_station_id == id and scene.center_mode == "node")
	press(scene.center_content, "驶向此站（按当前时钟）")
	await settle()
	assert(scene.game.phase == "travel" and not scene.drawer.visible)
	press(scene.map_tools, "推进 1 回合")
	await settle()
	assert(scene.game.clock == 1)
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
	print("V0.25.1 MAP UI PASS")
	quit()
