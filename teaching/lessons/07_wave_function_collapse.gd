extends "res://core/lesson_base.gd"
## LESSON 07 - Wave Function Collapse (simple tiled model)
## 16 path tiles. Each tile says, for each side (N, E, S, W), whether a path
## touches that side. Two neighbouring tiles fit if their touching sides match.
## Loop: pick the cell with the fewest options, choose one, remove the options
## that no longer fit from its neighbours (propagation). Contradiction = restart.

const N := 1
const E := 2
const S := 4
const W := 8
const ALL_TILES := 16

var domain := PackedInt32Array()       ## per cell: bitmask of tiles still possible
var weights: Array[float] = []
var compat: Array = []                 ## compat[tile][dir] = mask of tiles allowed on that side
var allowed_mask := 0
var last_collapsed := -1
var changed := {}
var contradiction := -1


func _setup() -> void:
	lesson_title = "07 - Wave Function Collapse (Tiled Model)"
	lesson_intro = """WFC is like solving a [b]Sudoku[/b] made of tiles.

We have [b]16 path tiles[/b]. Each side of a tile either has a path or grass. [b]Rule:[/b] two neighbours fit only if the sides that touch match (path meets path, grass meets grass).

[b]At the start every cell could be any tile[/b] ("superposition" - the number shows how many options a cell still has).

Repeat:
1. [b]Observe:[/b] pick the cell with the [b]fewest options[/b] (lowest "entropy"). Least options = most constrained = do it first, like in Sudoku.
2. [b]Collapse:[/b] choose one of its tiles at random (weighted: grass is common, crossings rare).
3. [b]Propagate:[/b] neighbours lose the tiles that don't fit any more. If they changed, [i]their[/i] neighbours are checked too, like a ripple ([color=#5ad1ff]cyan[/color] cells).
4. If a cell ends with [b]0 options[/b] -> [color=#ff5a5a]contradiction[/color]. The simple fix: start again with the next attempt. (Advanced: backtracking.)

Turn [i]Allow dead-end tiles[/i] off and keep [i]Closed border[/i] on to get contradictions more often - good to discuss in class!

[b]Real use:[/b] Townscaper, Bad North, Caves of Qud use WFC ideas. You can make the tiles room-pieces, wall pieces, or whole rooms with door sockets."""
	algorithm_steps = [
		"Every cell = all tiles possible (apply border rule)",
		"Observe + collapse the lowest-entropy cell (weighted random)",
		"Propagate: remove tiles that no longer fit, ripple outwards",
		"Contradiction? (a cell has 0 options) -> restart",
	]
	legend = [[Color("4f8a3c"), "Grass side"], [Color("d9c28a"), "Path"], [Color("ffd970"), "Just collapsed"],
		[Color("5ad1ff"), "Options reduced by propagation"], [Color("ff5a5a"), "Contradiction"], [Color("2a3140"), "Not collapsed (number = options left)"]]
	add_slider("width", "Width", 4, 40, 1, 22)
	add_slider("height", "Height", 4, 26, 1, 14)
	add_slider("grass", "Grass tile weight", 0.2, 10, 0.1, 3.0)
	add_slider("cross", "Crossing / T weight", 0.0, 3, 0.05, 0.3)
	add_toggle("dead_ends", "Allow dead-end tiles", true)
	add_toggle("border", "Closed border (no path leaves the map)", true)
	draw_grid_image = false
	show_grid_lines = false
	steps_per_second = 15


func generate() -> void:
	_build_rules()
	var attempt := 0
	while attempt < 60:
		attempt += 1
		fill_grid(get_i("width"), get_i("height"), 0)
		domain.resize(grid_w * grid_h)
		domain.fill(allowed_mask)
		last_collapsed = -1
		contradiction = -1
		changed = {}
		var ok := true
		if get_b("border"):
			var stack: Array[int] = []
			for y in grid_h:
				for x in grid_w:
					var m := allowed_mask
					if y == 0: m &= _tiles_without(N)
					if x == grid_w - 1: m &= _tiles_without(E)
					if y == grid_h - 1: m &= _tiles_without(S)
					if x == 0: m &= _tiles_without(W)
					if m != domain[idx(x, y)]:
						domain[idx(x, y)] = m
						stack.append(idx(x, y))
			ok = propagate(stack)
		if not await step("Attempt %d: every cell starts with up to %d possible tiles%s." % [
				attempt, _popcount(allowed_mask), " (border cells can't have paths pointing outside)" if get_b("border") else ""], 0): return

		while ok:
			# ---- observe: lowest entropy cell (ties broken randomly)
			var best := -1
			var best_count := 999
			var ties := 0
			for i in domain.size():
				var c := _popcount(domain[i])
				if c <= 1:
					continue
				if c < best_count:
					best_count = c
					best = i
					ties = 1
				elif c == best_count:
					ties += 1
					if rng.randi() % ties == 0:   # reservoir sampling: fair random tie-break
						best = i
			if best == -1:
				break   # everything collapsed
			# ---- collapse (weighted random)
			var tile := _weighted_pick(domain[best])
			domain[best] = 1 << tile
			last_collapsed = best
			changed = {}
			if not await step("Cell (%d, %d) had %d options (fewest) -> collapsed to %s." % [best % grid_w, best / grid_w, best_count, tile_name(tile)], 1): return
			# ---- propagate
			ok = propagate([best])
			if ok:
				if not await step("Propagation: %d cell(s) lost options because they must match (%d, %d)." % [changed.size(), best % grid_w, best / grid_w], 2): return

		if ok:
			last_collapsed = -1
			changed = {}
			note("Solved on attempt %d! Every cell has exactly one tile and every edge matches." % attempt, 2)
			return
		if not await step("CONTRADICTION at (%d, %d): no tile fits its neighbours. Throw away and try again." % [contradiction % grid_w, contradiction / grid_w], 3): return
	note("Too many contradictions - allow dead ends or turn off the closed border.", 3)


## Remove impossible tiles from neighbours. Returns false on contradiction.
func propagate(stack: Array) -> bool:
	while not stack.is_empty():
		var i: int = stack.pop_back()
		var x := i % grid_w
		var y := i / grid_w
		for d in 4:
			var nx: int = x + DIRS4[d].x
			var ny: int = y + DIRS4[d].y
			if not in_bounds(nx, ny):
				continue
			# union of everything my remaining tiles allow on side d
			var allowed := 0
			for t in ALL_TILES:
				if domain[i] & (1 << t):
					allowed |= compat[t][d]
			var j := idx(nx, ny)
			var new_dom := domain[j] & allowed
			if new_dom != domain[j]:
				domain[j] = new_dom
				changed[j] = true
				if new_dom == 0:
					contradiction = j
					return false
				stack.append(j)
	return true


func _build_rules() -> void:
	weights.clear()
	allowed_mask = 0
	for t in ALL_TILES:
		var w := 0.0
		match _popcount(t):
			0: w = get_f("grass")
			1: w = 0.25 if get_b("dead_ends") else 0.0
			2: w = 1.0
			_: w = get_f("cross")
		weights.append(w)
		if w > 0.0:
			allowed_mask |= 1 << t
	compat = []
	for t in ALL_TILES:
		var per_dir := []
		for d in 4:
			var m := 0
			for other in ALL_TILES:
				if (allowed_mask & (1 << other)) and _edge(t, d) == _edge(other, (d + 2) % 4):
					m |= 1 << other
			per_dir.append(m)
		compat.append(per_dir)


func _edge(tile: int, dir: int) -> int:
	return (tile >> dir) & 1          # dir 0=N 1=E 2=S 3=W, same order as DIRS4


func _tiles_without(side: int) -> int:
	var m := 0
	for t in ALL_TILES:
		if (t & side) == 0:
			m |= 1 << t
	return m


func _weighted_pick(mask: int) -> int:
	var total := 0.0
	for t in ALL_TILES:
		if mask & (1 << t):
			total += weights[t]
	var r := rng.randf() * total
	var last := 0
	for t in ALL_TILES:
		if mask & (1 << t):
			last = t
			r -= weights[t]
			if r <= 0.0:
				return t
	return last


func _popcount(m: int) -> int:
	var c := 0
	while m:
		c += m & 1
		m >>= 1
	return c


func tile_name(t: int) -> String:
	if t == 0:
		return "GRASS"
	var sides := PackedStringArray()
	for d in 4:
		if _edge(t, d):
			sides.append(["N", "E", "S", "W"][d])
	return "PATH " + "+".join(sides)


func draw_overlay(_v: Control) -> void:
	var total := maxi(1, _popcount(allowed_mask))
	for y in grid_h:
		for x in grid_w:
			var i := idx(x, y)
			var r := cell_rect(x, y)
			var c := _popcount(domain[i])
			if c == 1:
				_draw_tile(r, _single_tile(domain[i]))
			else:
				var k := 1.0 - float(c) / total
				view.draw_rect(r.grow(-1), Color("2a3140").lerp(Color("6a7897"), k))
				if cell_size >= 18:
					draw_label(r.get_center(), str(c), int(cell_size * 0.38), Color(1, 1, 1, 0.75))
			if changed.has(i):
				view.draw_rect(r.grow(-2), Color("5ad1ff"), false, 2.0)
	if last_collapsed >= 0:
		view.draw_rect(cell_rect(last_collapsed % grid_w, last_collapsed / grid_w).grow(-1), Color("ffd970"), false, 3.0)
	if contradiction >= 0:
		var r := cell_rect(contradiction % grid_w, contradiction / grid_w)
		view.draw_rect(r, Color(1, 0.2, 0.2, 0.6))
		view.draw_rect(r, Color("ff5a5a"), false, 3.0)


func _draw_tile(r: Rect2, t: int) -> void:
	view.draw_rect(r, Color("4f8a3c"))
	if t == 0:
		return
	var w := r.size.x * 0.34
	var c := r.get_center()
	var path := Color("d9c28a")
	view.draw_rect(Rect2(c - Vector2(w, w) / 2.0, Vector2(w, w)), path)
	if _edge(t, 0): view.draw_rect(Rect2(c.x - w / 2, r.position.y, w, r.size.y / 2), path)
	if _edge(t, 1): view.draw_rect(Rect2(c.x, c.y - w / 2, r.size.x / 2, w), path)
	if _edge(t, 2): view.draw_rect(Rect2(c.x - w / 2, c.y, w, r.size.y / 2), path)
	if _edge(t, 3): view.draw_rect(Rect2(r.position.x, c.y - w / 2, r.size.x / 2, w), path)


func _single_tile(mask: int) -> int:
	for t in ALL_TILES:
		if mask == 1 << t:
			return t
	return 0


func describe_cell(x: int, y: int) -> String:
	var m := domain[idx(x, y)] if domain.size() == grid_w * grid_h else 0
	var c := _popcount(m)
	if c == 1:
		return "collapsed: " + tile_name(_single_tile(m))
	var names := PackedStringArray()
	for t in ALL_TILES:
		if m & (1 << t):
			names.append(tile_name(t))
	return "%d options: %s" % [c, ", ".join(names)]
