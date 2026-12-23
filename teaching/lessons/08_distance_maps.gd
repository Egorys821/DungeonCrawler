extends "res://core/lesson_base.gd"
## LESSON 08 - Distance maps (BFS "Dijkstra map") and gameplay placement
## A layout alone is not a level. We flood a distance map from the start,
## put the exit far away, trace the critical path, and spread enemies and
## treasure with simple fairness rules.

const WALL := 0
const FLOOR := 1

var dist := PackedInt32Array()
var max_dist := 1
var start := Vector2i(-1, -1)
var exit := Vector2i(-1, -1)
var path: Array[Vector2i] = []
var enemies: Array[Vector2i] = []
var treasures: Array[Vector2i] = []
var frontier: Array[Vector2i] = []
var candidate := Vector2i(-1, -1)


func _setup() -> void:
	lesson_title = "08 - Distance Maps & Gameplay Placement"
	lesson_intro = """Every generator in this course makes a [b]shape[/b]. A [b]level[/b] also needs: where does the player start? Where is the exit? Where do enemies and loot go?

The magic tool is a [b]distance map[/b] (also called a [i]Dijkstra map[/i]): for every floor cell, how many steps it takes to walk there from the start. We get it with [b]Breadth First Search[/b]: start = 0, its neighbours = 1, their neighbours = 2... it spreads like a [b]wave[/b] / water ([color=#5aa0ff]blue[/color] near, [color=#ff5a5a]red[/color] far).

With the distance map we can:
• put the [b]exit at the farthest cell[/b] - the player has to explore
• walk [b]downhill[/b] from the exit (always to a neighbour with distance - 1) to get the [b]shortest path[/b] = the critical path
• place [b]enemies[/b] only farther than a [i]safe radius[/i] (no enemy next to spawn) and keep them apart (min spacing). Picking random spots and rejecting ones that are too close is a simple form of [b]Poisson-disk sampling[/b].
• place [b]treasure[/b] far from the critical path - rewards exploring side areas.

Same BFS also tells you if the level is [b]connected[/b] (cells with no distance are unreachable) - lesson 02's flood fill is the same algorithm!"""
	algorithm_steps = [
		"Make a cave layout (random walk, instantly)",
		"Choose the player start (random floor cell)",
		"BFS wave: distance of every floor cell from the start",
		"Exit = cell with the largest distance",
		"Trace the shortest path back from exit (always distance - 1)",
		"Place enemies: far from start, spaced apart (rejection sampling)",
		"Place treasure: as far as possible from the critical path",
	]
	palette = {WALL: Color("1b1f27"), FLOOR: Color("6b6f78")}
	legend = [[Color("5aa0ff"), "Near the start"], [Color("ff5a5a"), "Far from the start"], [Color("5fd35f"), "Start (S)"],
		[Color("b77dff"), "Exit (E)"], [Color.WHITE, "Critical path"], [Color("ff3030"), "Enemy"], [Color("ffd24a"), "Treasure"]]
	add_slider("width", "Map width", 30, 120, 1, 70)
	add_slider("height", "Map height", 20, 80, 1, 44)
	add_slider("fill", "Cave floor %", 15, 60, 1, 35)
	add_slider("enemies", "Enemy count", 0, 40, 1, 12)
	add_slider("safe", "Safe radius around start", 0, 40, 1, 10)
	add_slider("spacing", "Min distance between enemies", 1, 15, 1, 5)
	add_slider("treasure", "Treasure count", 0, 10, 1, 4)
	steps_per_second = 10


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), WALL)
	path.clear()
	enemies.clear()
	treasures.clear()
	frontier.clear()
	start = Vector2i(-1, -1)
	exit = Vector2i(-1, -1)
	candidate = Vector2i(-1, -1)
	dist.resize(grid_w * grid_h)
	dist.fill(-1)
	max_dist = 1

	# ---- 0. quick cave: 3 random walkers (lesson 01) without visual steps
	var target := int(grid_w * grid_h * get_f("fill") / 100.0)
	var carved := 0
	var walkers: Array[Vector2i] = [Vector2i(grid_w / 2, grid_h / 2), Vector2i(grid_w / 2, grid_h / 2), Vector2i(grid_w / 2, grid_h / 2)]
	while carved < target:
		for i in walkers.size():
			var n: Vector2i = walkers[i] + DIRS4[rng.randi() % 4]
			if n.x < 1 or n.y < 1 or n.x > grid_w - 2 or n.y > grid_h - 2:
				continue
			walkers[i] = n
			if get_cell(n.x, n.y) == WALL:
				set_cell(n.x, n.y, FLOOR)
				carved += 1
	var floors: Array[Vector2i] = []
	for y in grid_h:
		for x in grid_w:
			if get_cell(x, y) == FLOOR:
				floors.append(Vector2i(x, y))
	if not await step("A cave with %d floor cells (made with lesson 01's random walk). Now let's turn it into a LEVEL." % floors.size(), 0): return

	# ---- 1. start
	start = floors[rng.randi() % floors.size()]
	dist[idx(start.x, start.y)] = 0
	frontier = [start]
	if not await step("Player start = random floor cell %s. Its distance is 0." % start, 1): return

	# ---- 2. BFS wave, one layer per step
	var d := 0
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for c in frontier:
			for dir in DIRS4:
				var nb: Vector2i = c + dir
				if in_bounds(nb.x, nb.y) and get_cell(nb.x, nb.y) == FLOOR and dist[idx(nb.x, nb.y)] == -1:
					dist[idx(nb.x, nb.y)] = d + 1
					next.append(nb)
		if next.is_empty():
			break
		d += 1
		max_dist = d
		frontier = next
		if not await step("Wave %d: %d new cells are exactly %d steps from the start." % [d, next.size(), d], 2): return
	frontier.clear()

	# ---- 3. exit = farthest
	var unreachable := 0
	exit = start
	for c in floors:
		var cd := dist[idx(c.x, c.y)]
		if cd == -1:
			unreachable += 1
		elif cd > dist[idx(exit.x, exit.y)]:
			exit = c
	if not await step("Exit = farthest cell %s, %d steps away. (Unreachable floor cells: %d)" % [exit, max_dist, unreachable], 3): return

	# ---- 4. critical path: walk downhill
	var p := exit
	path = [p]
	while p != start:
		for dir in DIRS4:
			var nb: Vector2i = p + dir
			if in_bounds(nb.x, nb.y) and dist[idx(nb.x, nb.y)] == dist[idx(p.x, p.y)] - 1:
				p = nb
				break
		path.append(p)
		if path.size() % 3 == 0 or p == start:
			if not await step("Walking downhill: at %s, distance %d. Path length so far %d." % [p, dist[idx(p.x, p.y)], path.size()], 4): return

	# ---- 5. enemies (rejection sampling)
	var candidates := floors.duplicate()
	shuffle(candidates)
	var safe := get_i("safe")
	var spacing := get_i("spacing")
	for c in candidates:
		if enemies.size() >= get_i("enemies"):
			break
		var cd := dist[idx(c.x, c.y)]
		if cd < safe or c == exit:
			continue
		var too_close := false
		for e in enemies:
			if Vector2(c).distance_to(Vector2(e)) < spacing:
				too_close = true
				break
		candidate = c
		if too_close:
			continue
		enemies.append(c)
		if not await step("Enemy %d at %s: distance %d >= safe radius %d and >= %d cells from other enemies." % [enemies.size(), c, cd, safe, spacing], 5): return
	candidate = Vector2i(-1, -1)
	if enemies.size() < get_i("enemies"):
		if not await step("Only %d enemies fit with these rules - the cave is too small or the rules too strict." % enemies.size(), 5): return

	# ---- 6. treasure: multi-source BFS from the whole critical path
	var path_dist := PackedInt32Array()
	path_dist.resize(grid_w * grid_h)
	path_dist.fill(-1)
	var q: Array[Vector2i] = []
	for c in path:
		path_dist[idx(c.x, c.y)] = 0
		q.append(c)
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for dir in DIRS4:
			var nb: Vector2i = c + dir
			if in_bounds(nb.x, nb.y) and get_cell(nb.x, nb.y) == FLOOR and path_dist[idx(nb.x, nb.y)] == -1:
				path_dist[idx(nb.x, nb.y)] = path_dist[idx(c.x, c.y)] + 1
				q.append(nb)
	var by_detour := floors.duplicate()
	by_detour.sort_custom(func(a, b): return path_dist[idx(a.x, a.y)] > path_dist[idx(b.x, b.y)])
	for c in by_detour:
		if treasures.size() >= get_i("treasure"):
			break
		var ok := true
		for t in treasures:
			if Vector2(c).distance_to(Vector2(t)) < 8:
				ok = false
				break
		if not ok or path_dist[idx(c.x, c.y)] <= 0:
			continue
		treasures.append(c)
		if not await step("Treasure %d at %s: %d steps away from the critical path - a reward for exploring." % [treasures.size(), c, path_dist[idx(c.x, c.y)]], 6): return
	note("Level ready: start, exit %d steps away, %d enemies, %d treasures. Hover cells to read their distance." % [max_dist, enemies.size(), treasures.size()], 6)


func cell_color(x: int, y: int) -> Color:
	var v := get_cell(x, y)
	if v == WALL:
		return palette[WALL]
	var d := dist[idx(x, y)] if dist.size() == cells.size() else -1
	if d < 0:
		return palette[FLOOR]
	return Color("5aa0ff").lerp(Color("ff5a5a"), float(d) / max_dist)


func draw_overlay(_v: Control) -> void:
	for c in frontier:
		view.draw_rect(cell_rect(c.x, c.y), Color(1, 1, 1, 0.55))
	for i in range(1, path.size()):
		view.draw_line(cell_center(path[i - 1].x, path[i - 1].y), cell_center(path[i].x, path[i].y), Color.WHITE, maxf(2.0, cell_size * 0.25))
	var rad := maxf(6.0, cell_size * 0.5)
	for e in enemies:
		var c := cell_center(e.x, e.y)
		view.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, rad * 0.8), c + Vector2(-rad, rad * 0.8)]), Color("ff3030"))
	for t in treasures:
		var c := cell_center(t.x, t.y)
		view.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)]), Color("ffd24a"))
	if in_bounds(candidate.x, candidate.y):
		view.draw_arc(cell_center(candidate.x, candidate.y), get_i("spacing") * cell_size, 0, TAU, 48, Color(1, 0.2, 0.2, 0.6), 1.5)
	if in_bounds(start.x, start.y):
		view.draw_circle(cell_center(start.x, start.y), rad * 1.3, Color("5fd35f"))
		draw_label(cell_center(start.x, start.y), "S", int(rad * 1.6))
	if in_bounds(exit.x, exit.y) and exit != start:
		view.draw_circle(cell_center(exit.x, exit.y), rad * 1.3, Color("b77dff"))
		draw_label(cell_center(exit.x, exit.y), "E", int(rad * 1.6))


func describe_cell(x: int, y: int) -> String:
	if get_cell(x, y) == WALL:
		return "WALL"
	var d := dist[idx(x, y)]
	return "FLOOR, distance from start = %s" % (str(d) if d >= 0 else "unreachable / not reached yet")
