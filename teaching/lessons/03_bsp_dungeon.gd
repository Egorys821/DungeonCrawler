extends "res://core/lesson_base.gd"
## LESSON 03 - BSP (Binary Space Partitioning) dungeon
## Recursively cut the map into two pieces until pieces are small ("leaves"),
## place one room per leaf, then walk back UP the tree connecting siblings.

const WALL := 0
const FLOOR := 1
const CORRIDOR := 2

## Every node of the tree: {"rect": Rect2i, "depth": int, "left": int, "right": int, "room": Rect2i}
var nodes: Array = []
var highlight := Rect2i()
var split_line: Array = []          # [Vector2, Vector2] in grid coordinates
var connect_line: Array = []


func _setup() -> void:
	lesson_title = "03 - BSP Dungeon (Binary Space Partitioning)"
	lesson_intro = """[b]Binary Space Partitioning[/b] = "cut space in two, again and again".

Start with the whole map as one rectangle. Cut it into two smaller rectangles (vertically or horizontally, at a random position). Then cut each of those... until the pieces are too small to cut. This forms a [b]binary tree[/b]: every rectangle has 2 children, the smallest ones are [b]leaves[/b].

Then:
• put one random room [b]inside each leaf[/b] - rooms can never overlap because leaves never overlap!
• go back up the tree: for every cut, connect a room from the left side with a room from the right side using an L-shaped corridor. Because every pair of siblings is connected, [b]the whole dungeon is guaranteed connected[/b].

[b]Rule to avoid thin noodles:[/b] if a rectangle is much wider than tall, cut it vertically; if much taller than wide, cut horizontally; otherwise choose randomly.

[b]Good for:[/b] classic roguelike dungeons with evenly spread rooms. [b]Weakness:[/b] looks a bit grid-like / predictable, no loops (it's a tree)."""
	algorithm_steps = [
		"Root = the whole map as one rectangle",
		"Split rectangles in two (queue) until they're smaller than 2 x min leaf size",
		"Place a random room inside every leaf",
		"Bottom-up: connect the closest rooms of each pair of siblings",
	]
	palette = {WALL: Color("1b1f27"), FLOOR: Color("d9c9a3"), CORRIDOR: Color("a07a4a")}
	legend = [[palette[FLOOR], "Room floor"], [palette[CORRIDOR], "Corridor"], [Color("5aa0ff"), "Partition (leaf) borders"],
		[Color("ffd970"), "Rectangle being processed"], [Color("ff5a5a"), "Cut line"]]
	add_slider("width", "Map width", 30, 140, 1, 80)
	add_slider("height", "Map height", 20, 90, 1, 50)
	add_slider("min_leaf", "Min leaf size", 6, 25, 1, 10)
	add_slider("min_room", "Min room size", 3, 10, 1, 4)
	add_slider("padding", "Gap between room and leaf border", 1, 4, 1, 1)
	add_toggle("show_parts", "Show partitions", true)
	steps_per_second = 6


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), WALL)
	nodes.clear()
	split_line = []
	connect_line = []
	nodes.append(_make_node(Rect2i(0, 0, grid_w, grid_h), 0))
	highlight = nodes[0]["rect"]
	if not await step("The ROOT of the tree is the whole %d x %d map." % [grid_w, grid_h], 0): return

	# ---- 1. split with a queue (breadth first => we see the tree level by level)
	var min_s := get_i("min_leaf")
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var id: int = queue.pop_front()
		var r: Rect2i = nodes[id]["rect"]
		highlight = r
		split_line = []
		var can_vertical := r.size.x >= min_s * 2
		var can_horizontal := r.size.y >= min_s * 2
		if not can_vertical and not can_horizontal:
			if not await step("%dx%d is too small to cut (needs %d) -> it stays a LEAF." % [r.size.x, r.size.y, min_s * 2], 1): return
			continue
		var vertical: bool
		if can_vertical and can_horizontal:
			if r.size.x > r.size.y * 1.25:
				vertical = true
			elif r.size.y > r.size.x * 1.25:
				vertical = false
			else:
				vertical = rng.randf() < 0.5
		else:
			vertical = can_vertical
		var a: Rect2i
		var b: Rect2i
		if vertical:
			var cut := rng.randi_range(min_s, r.size.x - min_s)
			a = Rect2i(r.position, Vector2i(cut, r.size.y))
			b = Rect2i(r.position + Vector2i(cut, 0), Vector2i(r.size.x - cut, r.size.y))
			split_line = [Vector2(r.position.x + cut, r.position.y), Vector2(r.position.x + cut, r.end.y)]
		else:
			var cut := rng.randi_range(min_s, r.size.y - min_s)
			a = Rect2i(r.position, Vector2i(r.size.x, cut))
			b = Rect2i(r.position + Vector2i(0, cut), Vector2i(r.size.x, r.size.y - cut))
			split_line = [Vector2(r.position.x, r.position.y + cut), Vector2(r.end.x, r.position.y + cut)]
		var depth: int = nodes[id]["depth"] + 1
		nodes.append(_make_node(a, depth))
		nodes[id]["left"] = nodes.size() - 1
		nodes.append(_make_node(b, depth))
		nodes[id]["right"] = nodes.size() - 1
		queue.append(nodes.size() - 2)
		queue.append(nodes.size() - 1)
		if not await step("Cut %dx%d %s -> two children %dx%d and %dx%d (depth %d)." % [
				r.size.x, r.size.y, "VERTICALLY" if vertical else "HORIZONTALLY",
				a.size.x, a.size.y, b.size.x, b.size.y, depth], 1): return
	split_line = []

	# ---- 2. one room per leaf
	var pad := get_i("padding")
	var leaf_count := 0
	for id in nodes.size():
		if nodes[id]["left"] != -1:
			continue
		var r: Rect2i = nodes[id]["rect"]
		highlight = r
		var max_w := r.size.x - pad * 2
		var max_h := r.size.y - pad * 2
		if max_w < 2 or max_h < 2:
			continue
		var rw := rng.randi_range(mini(get_i("min_room"), max_w), max_w)
		var rh := rng.randi_range(mini(get_i("min_room"), max_h), max_h)
		var rx := rng.randi_range(r.position.x + pad, r.end.x - pad - rw)
		var ry := rng.randi_range(r.position.y + pad, r.end.y - pad - rh)
		var room := Rect2i(rx, ry, rw, rh)
		nodes[id]["room"] = room
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				set_cell(x, y, FLOOR)
		leaf_count += 1
		if not await step("Leaf %d: random room %dx%d inside its %dx%d rectangle." % [leaf_count, rw, rh, r.size.x, r.size.y], 2): return

	# ---- 3. connect siblings bottom-up. Children are always created after their
	# parent, so walking the node list BACKWARDS visits deeper nodes first.
	for id in range(nodes.size() - 1, -1, -1):
		var left: int = nodes[id]["left"]
		if left == -1:
			continue
		var right: int = nodes[id]["right"]
		highlight = nodes[id]["rect"]
		var rooms_a := rooms_in(left)
		var rooms_b := rooms_in(right)
		if rooms_a.is_empty() or rooms_b.is_empty():
			continue
		# choose the pair of rooms (one from each side) whose centres are closest
		var best_a: Rect2i = rooms_a[0]
		var best_b: Rect2i = rooms_b[0]
		var best_d := INF
		for ra in rooms_a:
			for rb in rooms_b:
				var d: float = Vector2(ra.get_center()).distance_to(Vector2(rb.get_center()))
				if d < best_d:
					best_d = d
					best_a = ra
					best_b = rb
		var ca := best_a.get_center()
		var cb := best_b.get_center()
		connect_line = [Vector2(ca) + Vector2(0.5, 0.5), Vector2(cb) + Vector2(0.5, 0.5)]
		carve_l_corridor(ca, cb)
		if not await step("Connect the two halves of this rectangle: closest rooms %s <-> %s with an L-shaped corridor." % [ca, cb], 3): return
	highlight = Rect2i()
	connect_line = []
	note("Dungeon finished: %d rooms, %d tree nodes. Every cut was connected, so every room is reachable." % [leaf_count, nodes.size()], 3)


func _make_node(r: Rect2i, depth: int) -> Dictionary:
	return {"rect": r, "depth": depth, "left": -1, "right": -1, "room": Rect2i()}


## All rooms in the subtree below node `id` (recursive).
func rooms_in(id: int) -> Array:
	var n: Dictionary = nodes[id]
	if n["left"] == -1:
		return [n["room"]] if n["room"].size.x > 0 else []
	return rooms_in(n["left"]) + rooms_in(n["right"])


## Horizontal then vertical (or the other way round, randomly).
func carve_l_corridor(a: Vector2i, b: Vector2i) -> void:
	var corner := Vector2i(b.x, a.y) if rng.randf() < 0.5 else Vector2i(a.x, b.y)
	_carve_line(a, corner)
	_carve_line(corner, b)


func _carve_line(a: Vector2i, b: Vector2i) -> void:
	var p := a
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	while true:
		if get_cell(p.x, p.y) == WALL:
			set_cell(p.x, p.y, CORRIDOR)
		if p == b:
			break
		p += d


func draw_overlay(_v: Control) -> void:
	if get_b("show_parts"):
		for n in nodes:
			if n["left"] == -1:
				view.draw_rect(grid_rect_to_screen(n["rect"]).grow(-1), Color(0.35, 0.63, 1.0, 0.8), false, 1.5)
	if highlight.size.x > 0:
		view.draw_rect(grid_rect_to_screen(highlight), Color(1, 0.85, 0.4, 0.12))
		view.draw_rect(grid_rect_to_screen(highlight), Color("ffd970"), false, 3.0)
	if split_line.size() == 2:
		view.draw_line(origin + split_line[0] * cell_size, origin + split_line[1] * cell_size, Color("ff5a5a"), 3.0)
	if connect_line.size() == 2:
		view.draw_line(origin + connect_line[0] * cell_size, origin + connect_line[1] * cell_size, Color(1, 1, 1, 0.6), 2.0)


func describe_cell(x: int, y: int) -> String:
	var depth := 0
	for n in nodes:
		if n["left"] == -1 and n["rect"].has_point(Vector2i(x, y)):
			depth = n["depth"]
	return ["WALL", "ROOM", "CORRIDOR"][get_cell(x, y)] + ", leaf at tree depth %d" % depth
