extends RefCounted
## A persistent, seeded, undirected railway network.
const Regions = preload("res://scripts/regions.gd")
var nodes: Dictionary = {}
var edges: Array = []
var front_offset = 0

func generate(rng: RandomNumberGenerator, templates: Array):
	nodes.clear()
	edges.clear()
	front_offset = rng.randi_range(0, 2)
	_add_node("start", Vector2(0, 1), -1)
	for x in range(1, 6):
		for y in range(3):
			_add_node("%d%s" % [x, ["A", "B", "C"][y]], Vector2(x, y), Regions.template(x, y, rng.randi_range(0, templates.size() - 1)))
	_add_node("goal", Vector2(6, 1), -1)
	for y in range(3):
		_link("start", _id(1, y), rng.randi_range(2, 3))
		_link(_id(5, y), "goal", rng.randi_range(3, 4))
		for x in range(1, 5):
			_link(_id(x, y), _id(x + 1, y), rng.randi_range(2, 4))
	for x in range(1, 6):
		var y = rng.randi_range(0, 1)
		_link(_id(x, y), _id(x, y + 1), rng.randi_range(2, 3))
		if x < 5:
			var from_y = rng.randi_range(0, 1)
			var to_y = from_y + 1
			if rng.randf() < 0.5:
				var swap = from_y
				from_y = to_y
				to_y = swap
			_link(_id(x, from_y), _id(x + 1, to_y), rng.randi_range(3, 5))

func _id(x: int, y: int) -> String:
	return "%d%s" % [x, ["A", "B", "C"][y]]

func _add_node(id: String, pos: Vector2, template: int):
	nodes[id] = {"id": id, "pos": pos, "template": template, "front_offset": front_offset}

func _link(a: String, b: String, ticks: int):
	edges.append({"a": a, "b": b, "ticks": ticks})

func adjacent(id: String) -> Array:
	var result = []
	for edge in edges:
		if edge["a"] == id or edge["b"] == id:
			result.append({"id": edge["b"] if edge["a"] == id else edge["a"], "ticks": edge["ticks"]})
	return result

func hops_to_goal(id: String) -> int:
	var queue = [id]
	var seen = {id: 0}
	while not queue.is_empty():
		var here = queue.pop_front()
		if here == "goal":
			return int(seen[here])
		for link in adjacent(here):
			if not seen.has(link["id"]):
				seen[link["id"]] = int(seen[here]) + 1
				queue.append(link["id"])
	return 999
