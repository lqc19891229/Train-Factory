extends SceneTree
const Guide = preload("res://scripts/onboarding.gd")

func _initialize():
	call_deferred("run")

func press(parent: Node, prefix: String):
	for node in parent.find_children("*", "Button", true, false):
		if node.text.begins_with(prefix) and not node.disabled:
			node.pressed.emit()
			return
	assert(false, "Missing enabled action: " + prefix)

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var game = scene.game
	game.persist_archive = false
	scene.action("start", [36])
	scene.action("center_mode", ["guide"])
	await process_frame
	var before = game.inventory.duplicate(true)
	var modules = game.modules.duplicate(true)
	var pick = Guide.suggestion(game)
	assert(pick.held >= pick.qty and game.can_depart(pick.route))
	assert(game.clock == 0 and game.inventory == before and game.modules == modules)
	for command in ["接受这份合同", "发车前往", "推进 1 回合", "继续行驶至车站", "交付本期货物", "查看第 1 节升级路线"]:
		press(scene.find_child("FirstJourney", true, false), command)
		await process_frame
	press(scene.center_content, "升级至 Lv.2")
	await process_frame
	scene.action("center_mode", ["guide"])
	press(scene.find_child("FirstJourney", true, false), "投入 1 件")
	await process_frame
	assert(Guide.progress(game).values().count(true) == 6)
	scene.action("guide_toggle", [])
	var path = "user://guide_%d.save" % Time.get_ticks_usec()
	assert(game.save_campaign(path))
	scene.action("start", [15])
	assert(Guide.progress(game).values().count(true) == 0 and game.guide.is_empty())
	assert(Guide.suggestion(game).is_empty() and Guide.practice_route(game).jobs > 0)
	assert(game.load_campaign(path))
	assert(game.guide.hidden and Guide.progress(game).values().count(true) == 6)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("V0.26.0 ONBOARDING PASS")
	quit()
