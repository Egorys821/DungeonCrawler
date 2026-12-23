extends "res://core/lesson_base.gd"
## LESSON 04 - Random room placement + Minimum Spanning Tree corridors
## 1) try to drop random rooms, reject overlaps
## 2) imagine every room connected to every other room (complete graph)
## 3) Prim's algorithm keeps only the cheapest edges that connect everything (MST)
## 4) add back a few extra edges so the dungeon has loops
## 5) carve L-shaped corridors along the chosen edges

const WALL := 0
const FLOOR := 1
const CORRIDOR := 2

var rooms: Array[Rect2i] = []
var candidate := Rect2i()
var candidate_ok := true
var edges: Array = []            # [a, b, kind]  kind 0 = MST, 1 = extra loop
var show_complete_graph := false
var carved_edges := 0


func _setup() -> void:
	lesson_title = "04 - Room Scatter + Minimum Spanning Tree"
	lesson_intro = """[b]Part 1 - scatter rooms.[/b] Pick a random size and a random position. If the room (plus a little spacing) overlaps an existing room, [color=#ff5a5a]throw it away[/color]. Otherwise [color=#6fdc6f]keep it[/color]. Repeat N attempts. Simple and very common ("rejection sampling").

[b]Part 2 - which rooms to connect?[/b] Think of rooms as [b]dots[/b] and possible corridors as [b]lines[/b] between dots: that's a [b]graph[/b]. Connecting every pair is way too many corridors. We want the [b]fewest, shortest[/b] corridors that still connect everything: a [b]Minimum Spanning Tree (MST)[/b].

[b]Prim's algorithm (MST):[/b]
• start with room 0 "in the tree"
• repeat: of all lines from a room [i]inside[/i] the tree to a room [i]outside[/i], take the [b]shortest[/b], add that room to the tree
• stop when every room is in the tree (N rooms -> N-1 edges)

[b]Part 3 - loops.[/b] A pure tree means lots of dead ends and backtracking. Good level design adds a few [b]loops[/b]: we add back some short edges that weren't in the MST.

[b]Pro version:[/b] games like TinyKeep first build a [i]Delaunay triangulation[/i] instead of the complete graph (fewer, nicer edges), then run the MST on it. Same idea!"""
	algorithm_steps = [
		"Scatter: try random rooms, reject overlapping ones",
		"Build the complete graph (every room to every room)",
		"Prim's MST: repeatedly add the shortest edge leaving the tree",
		"Add some extra short edges back -> loops",
		"Carve an L-shaped corridor for every chosen edge",
	]
	palette = {WALL: Color("1b1f27"), FLOOR: Color("d9c9a3"), CORRIDOR: Color("a07a4a")}
	legend = [[Color("6fdc6f"), "Candidate accepted / MST edge"], [Color("ff5a5a"), "Candidate rejected (overlap)"],
		[Color("ffa53a"), "Extra loop edge"], [Color(1, 1, 1, 0.3), "Complete graph edge (all options)"], [palette[CORRIDOR], "Corridor"]]
	add_slider("width", "Map width", 40, 140, 1, 90)
	add_slider("height", "Map height", 25, 90, 1, 56)
	add_slider("attempts", "Placement attempts", 5, 300, 1, 80)
	add_slider("min_size", "Min room size", 3, 10, 1, 4)
	add_slider("max_size", "Max room size", 4, 20, 1, 12)
	add_slider("spacing", "Min gap between rooms", 0, 6, 1, 2)
	add_slider("loops", "Extra loop chance %", 0, 100, 5, 20)
	steps_per_second = 8


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), WALL)
	rooms.clear()
	edges.clear()
	candidate = Rect2i()
	show_complete_graph = false
	carved_edges = 0

	# ---- 1. scatter
	var lo := get_i("min_size")
	var hi := maxi(lo, get_i("max_size"))
	var gap := get_i("spacing")
	for attempt in get_i("attempts"):
		var w := rng.randi_range(lo, hi)
		var h := rng.randi_range(lo, hi)
		if w > grid_w - 2 or h > grid_h - 2:
			continue
		var r := Rect2i(rng.randi_range(1, grid_w - w - 1), rng.randi_range(1, grid_h - h - 1), w, h)
		candidate = r
		candidate_ok = true
		for other in rooms:
			if other.grow(gap).intersects(r):
				candidate_ok = false
				break
		if candidate_ok:
			rooms.append(r)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					set_cell(x, y, FLOOR)
		var verdict := "fits -> KEPT as room %d" % (rooms.size() - 1) if candidate_ok else "overlaps another room -> REJECTED"
		if not await step("Attempt %d/%d: %dx%d room at %s %s." % [attempt + 1, get_i("attempts"), w, h, r.position, verdict], 0): return
	candidate = Rect2i()
	if rooms.size() < 2:
		note("Only %d room fit - add attempts or make rooms smaller." % rooms.size(), 0)
		return

	# ---- 2. complete graph
	show_complete_graph = true
	var n := rooms.size()
	if not await step("%d rooms -> %d possible connections (n*(n-1)/2). Way too many! We'll keep only %d of them." % [n, n * (n - 1) / 2, n - 1], 1): return

	# ---- 3. Prim's MST
	var in_tree: Array[bool] = []
	in_tree.resize(n)
	in_tree.fill(false)
	in_tree[0] = true
	for added in range(1, n):
		var best_a := -1
		var best_b := -1
		var best_d := INF
		for a in n:
			if not in_tree[a]:
				continue
			for b in n:
				if in_tree[b]:
					continue
				var d := dist(a, b)
				if d < best_d:
					best_d = d
					best_a = a
					best_b = b
		in_tree[best_b] = true
		edges.append([best_a, best_b, 0])
		if not await step("Prim: the shortest edge from the tree to an outside room is %d -> %d (length %.1f). Room %d joins the tree (%d/%d)." % [best_a, best_b, best_d, best_b, added + 1, n], 2): return
	show_complete_graph = false

	# ---- 4. extra edges for loops: consider the n shortest non-MST edges
	var others: Array = []
	for a in n:
		for b in range(a + 1, n):
			if not _has_edge(a, b):
				others.append([a, b, dist(a, b)])
	others.sort_custom(func(e1, e2): return e1[2] < e2[2])
	var loop_count := 0
	for k in mini(n, others.size()):
		var e: Array = others[k]
		if rng.randf() * 100.0 < get_f("loops"):
			edges.append([e[0], e[1], 1])
			loop_count += 1
			if not await step("Extra edge %d <-> %d (length %.1f) creates a LOOP - the player gets a second route." % [e[0], e[1], e[2]], 3): return
	if loop_count == 0:
		if not await step("No loops added this time (try raising 'Extra loop chance').", 3): return

	# ---- 5. carve corridors
	for e in edges:
		var ca: Vector2i = rooms[e[0]].get_center()
		var cb: Vector2i = rooms[e[1]].get_center()
		var corner := Vector2i(cb.x, ca.y) if rng.randf() < 0.5 else Vector2i(ca.x, cb.y)
		_carve_line(ca, corner)
		_carve_line(corner, cb)
		carved_edges += 1
		if not await step("Corridor %d/%d carved between room %d and room %d (via corner %s)." % [carved_edges, edges.size(), e[0], e[1], corner], 4): return
	note("Done: %d rooms, %d MST corridors + %d loop corridors." % [n, n - 1, loop_count], 4)


func dist(a: int, b: int) -> float:
	return Vector2(rooms[a].get_center()).distance_to(Vector2(rooms[b].get_center()))


func _has_edge(a: int, b: int) -> bool:
	for e in edges:
		if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
			return true
	return false


func _carve_line(a: Vector2i, b: Vector2i) -> void:
	var p := a
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	while true:
		if get_cell(p.x, p.y) == WALL:
			set_cell(p.x, p.y, CORRIDOR)
		if p == b:
			break
		p += d


func _center_px(i: int) -> Vector2:
	var c := rooms[i].get_center()
	return cell_center(c.x, c.y)


func draw_overlay(_v: Control) -> void:
	if show_complete_graph:
		for a in rooms.size():
			for b in range(a + 1, rooms.size()):
				view.draw_line(_center_px(a), _center_px(b), Color(1, 1, 1, 0.07), 1.0)
	for i in rooms.size():
		view.draw_rect(grid_rect_to_screen(rooms[i]), Color(1, 1, 1, 0.35), false, 1.0)
	var drawn := 0
	for e in edges:
		drawn += 1
		if drawn <= carved_edges:
			continue   # already carved: the corridor tiles show it
		var col := Color("6fdc6f") if e[2] == 0 else Color("ffa53a")
		view.draw_line(_center_px(e[0]), _center_px(e[1]), col, 3.0)
	for i in rooms.size():
		var p := _center_px(i)
		view.draw_circle(p, 9, Color("2a3140"))
		draw_label(p, str(i), 12)
	if candidate.size.x > 0:
		var col := Color("6fdc6f") if candidate_ok else Color("ff5a5a")
		view.draw_rect(grid_rect_to_screen(candidate.grow(get_i("spacing"))), Color(col, 0.25), false, 1.0)
		view.draw_rect(grid_rect_to_screen(candidate), Color(col, 0.35))
		view.draw_rect(grid_rect_to_screen(candidate), col, false, 3.0)


func describe_cell(x: int, y: int) -> String:
	for i in rooms.size():
		if rooms[i].has_point(Vector2i(x, y)):
			return "room %d (%dx%d)" % [i, rooms[i].size.x, rooms[i].size.y]
	return ["WALL", "ROOM", "CORRIDOR"][get_cell(x, y)]
