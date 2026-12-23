extends "res://core/lesson_base.gd"
## LESSON 02 - Cellular Automata caves
## 1) random noise, 2) smoothing passes with a neighbour rule (double-buffered),
## 3) flood fill to find separate caves, 4) keep only the biggest cave.

const WALL := 0
const FLOOR := 1
const REGION := 10          ## cells >= 10 are "floor that belongs to region (value - 10)"

var scan_row := -1          ## row currently being computed (for the yellow scanline)
var next_cells := PackedInt32Array()
var largest_region := -1


func _setup() -> void:
	lesson_title = "02 - Cellular Automata Caves"
	lesson_intro = """A [b]cellular automaton[/b] is a grid where every cell looks at its [b]8 neighbours[/b] and changes according to a simple rule. (Conway's Game of Life is one!)

[b]Recipe for caves:[/b]
1. Fill the map with random noise: each cell is a wall with ~45% chance.
2. Smoothing pass: count wall neighbours (map edge counts as wall).
   • a [b]wall[/b] stays wall if it has [b]>= 4[/b] wall neighbours
   • a [b]floor[/b] becomes wall if it has [b]>= 5[/b] wall neighbours
   This is a "majority vote": lonely walls crumble, crowded floors fill in.
3. Repeat 4-5 times. Noise turns into smooth caves.

[b]Important trick - double buffering:[/b] we compute the new grid into a [i]second array[/i] while reading the old one. If we wrote into the same array, cells on the left would already be changed when the cells on the right read them, and the result would smear in one direction. Watch the yellow scanline: rows above it show the NEW values.

4. Caves may be split into separate pockets the player can't reach. A [b]flood fill[/b] (like the paint-bucket tool) labels each pocket in its own colour, then we keep the biggest."""
	algorithm_steps = [
		"Random fill: each cell is WALL with fill% chance (border always WALL)",
		"Smoothing passes: apply neighbour rule into a NEW grid, then swap",
		"Flood fill: find every separate cave region",
		"Fill small regions with rock, keep the largest",
	]
	palette = {WALL: Color("1b1f27"), FLOOR: Color("c9b98f")}
	legend = [[palette[WALL], "Wall"], [palette[FLOOR], "Floor"], [Color("ffd970"), "Scanline (row being computed)"],
		[Color.from_hsv(0.3, 0.55, 0.9), "Region colours (flood fill)"]]
	add_slider("width", "Map width", 30, 140, 1, 80)
	add_slider("height", "Map height", 20, 90, 1, 50)
	add_slider("fill", "Initial wall chance %", 30, 65, 1, 45)
	add_slider("passes", "Smoothing passes", 0, 10, 1, 5)
	add_slider("survive", "Wall stays wall if wall-neighbours >=", 1, 8, 1, 4)
	add_slider("birth", "Floor becomes wall if wall-neighbours >=", 1, 8, 1, 5)
	add_toggle("keep_largest", "Remove unreachable caves (keep largest)", true)
	steps_per_second = 25


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), WALL)
	scan_row = -1
	largest_region = -1

	# ---- 1. random noise
	for y in grid_h:
		for x in grid_w:
			var border := x == 0 or y == 0 or x == grid_w - 1 or y == grid_h - 1
			if border or rng.randf() * 100.0 < get_f("fill"):
				set_cell(x, y, WALL)
			else:
				set_cell(x, y, FLOOR)
		if y % 2 == 1 or y == grid_h - 1:
			if not await step("Random fill, row %d: every cell rolls a dice - %d%% chance to be a wall." % [y, get_i("fill")], 0): return

	# ---- 2. smoothing passes (double buffered)
	var survive := get_i("survive")
	var birth := get_i("birth")
	for pass_i in get_i("passes"):
		next_cells = cells.duplicate()
		for y in grid_h:
			scan_row = y
			for x in grid_w:
				var n := count_wall_neighbours(x, y)
				var i := idx(x, y)
				if cells[i] == WALL:
					next_cells[i] = WALL if n >= survive else FLOOR
				else:
					next_cells[i] = WALL if n >= birth else FLOOR
			if not await step("Pass %d/%d, row %d: each cell counts its 8 neighbours (reading the OLD grid, writing the NEW grid)." % [pass_i + 1, get_i("passes"), y], 1): return
		cells = next_cells
		scan_row = -1
		if not await step("Pass %d finished: the NEW grid replaces the old one. Fewer isolated specks, smoother walls." % (pass_i + 1), 1): return

	# ---- 3. flood fill regions
	var regions: Array = []   # Array of Array[Vector2i]
	for y in grid_h:
		for x in grid_w:
			if get_cell(x, y) != FLOOR:
				continue
			var region := flood_fill(Vector2i(x, y), REGION + regions.size())
			regions.append(region)
			if not await step("Flood fill from %s found region #%d with %d cells." % [Vector2i(x, y), regions.size(), region.size()], 2): return

	if regions.is_empty():
		note("No floor left! Lower the wall chance or the birth number.", 3)
		return

	# ---- 4. keep the largest region
	var largest := 0
	for r in regions.size():
		if regions[r].size() > regions[largest].size():
			largest = r
	largest_region = largest
	if get_b("keep_largest"):
		for r in regions.size():
			if r == largest:
				continue
			for c in regions[r]:
				set_cell(c.x, c.y, WALL)
			if not await step("Region #%d (%d cells) can't be reached from the main cave -> filled with rock." % [r + 1, regions[r].size()], 3): return
	for r in regions.size():
		for c in regions[r]:
			if get_cell(c.x, c.y) != WALL:
				set_cell(c.x, c.y, FLOOR)
	note("Done! Largest cave = region #%d with %d cells. %d regions found in total." % [largest + 1, regions[largest].size(), regions.size()], 3)


func count_wall_neighbours(x: int, y: int) -> int:
	var n := 0
	for d in DIRS8:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if not in_bounds(nx, ny) or cells[idx(nx, ny)] == WALL:
			n += 1   # outside the map counts as wall -> keeps caves closed
	return n


## Classic flood fill with a queue (Breadth First Search).
## Paints every FLOOR cell connected to `start` with `value` and returns them.
func flood_fill(start: Vector2i, value: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var queue: Array[Vector2i] = [start]
	set_cell(start.x, start.y, value)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		out.append(c)
		for d in DIRS4:
			var nb: Vector2i = c + d
			if in_bounds(nb.x, nb.y) and get_cell(nb.x, nb.y) == FLOOR:
				set_cell(nb.x, nb.y, value)
				queue.append(nb)
	return out


func cell_color(x: int, y: int) -> Color:
	var v := cells[idx(x, y)]
	if scan_row >= 0 and y <= scan_row:
		v = next_cells[idx(x, y)]
	if v >= REGION:
		return Color.from_hsv(fmod((v - REGION) * 0.618, 1.0), 0.55, 0.9)
	return palette[v]


func draw_overlay(_v: Control) -> void:
	if scan_row >= 0:
		var r := Rect2(origin + Vector2(0, scan_row) * cell_size, Vector2(grid_w, 1) * cell_size)
		view.draw_rect(r, Color(1, 0.85, 0.4, 0.35))
		view.draw_rect(r, Color("ffd970"), false, 2.0)


func describe_cell(x: int, y: int) -> String:
	var v := get_cell(x, y)
	var kind := "WALL" if v == WALL else ("FLOOR" if v == FLOOR else "region #%d" % (v - REGION + 1))
	return "%s, wall neighbours = %d" % [kind, count_wall_neighbours(x, y)]
