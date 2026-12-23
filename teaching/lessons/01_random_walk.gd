extends "res://core/lesson_base.gd"
## LESSON 01 - Random Walk ("Drunkard's Walk")
## A walker starts in the middle of a solid map and stumbles around randomly.
## Every cell it steps on becomes floor. Stop when enough floor is carved.

const WALL := 0
const FLOOR := 1

var walkers: Array[Vector2i] = []


func _setup() -> void:
	lesson_title = "01 - Random Walk (Drunkard's Walk)"
	lesson_intro = """Imagine the map is [b]solid rock[/b]. We drop a little digger (the [color=#ff8c3a]walker[/color]) in the middle.
Every step it picks a [b]random direction[/b] (up / right / down / left), moves one cell and digs that cell out.

We keep walking until a chosen percentage of the map is floor.

[b]Why it is great:[/b] 10 lines of code, the result is [b]always connected[/b] (the walker can only dig where it already is), it looks like natural caves.
[b]Weakness:[/b] you can't control the shape much - it is blobby. Try [i]Keep-direction chance[/i] to get long tunnels, or several walkers for wider caves.

[b]Teacher tip:[/b] do it on paper first with a dice! 1=up 2=right 3=down 4=left, 5-6 = roll again."""
	algorithm_steps = [
		"Fill the whole map with WALL",
		"Put walker(s) in the centre, carve that cell",
		"Loop: each walker picks a random direction, moves 1 cell, carves FLOOR",
		"Stop when floor cells >= target %",
	]
	palette = {WALL: Color("1b1f27"), FLOOR: Color("d9c9a3")}
	legend = [[palette[WALL], "Wall (solid rock)"], [palette[FLOOR], "Floor (carved)"], [Color("ff8c3a"), "Walker"]]
	add_slider("width", "Map width", 20, 120, 1, 60)
	add_slider("height", "Map height", 15, 80, 1, 40)
	add_slider("fill", "Target floor %", 5, 75, 1, 40)
	add_slider("walkers", "Number of walkers", 1, 6, 1, 1)
	add_slider("straight", "Keep-direction chance %", 0, 95, 5, 0)
	steps_per_second = 60


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), WALL)
	walkers.clear()
	if not await step("The map starts as solid rock: every one of the %d cells is a WALL." % cells.size(), 0): return

	var start := Vector2i(grid_w / 2, grid_h / 2)
	var dirs: Array[Vector2i] = []
	for i in get_i("walkers"):
		walkers.append(start)
		dirs.append(DIRS4[rng.randi() % 4])
	set_cell(start.x, start.y, FLOOR)
	if not await step("%d walker(s) placed at the centre %s. That cell becomes FLOOR." % [walkers.size(), start], 1): return

	var target := int(grid_w * grid_h * get_f("fill") / 100.0)
	var carved := 1
	var moves := 0
	while carved < target:
		for i in walkers.size():
			# Usually pick a brand-new random direction; sometimes keep going straight.
			if rng.randf() * 100.0 >= get_f("straight"):
				dirs[i] = DIRS4[rng.randi() % 4]
			var next: Vector2i = walkers[i] + dirs[i]
			# Never dig the outer border: the map always keeps a wall around it.
			if next.x < 1 or next.y < 1 or next.x > grid_w - 2 or next.y > grid_h - 2:
				dirs[i] = DIRS4[rng.randi() % 4]
				continue
			walkers[i] = next
			moves += 1
			if get_cell(next.x, next.y) == WALL:
				set_cell(next.x, next.y, FLOOR)
				carved += 1
		var msg := "Move %d: walker 1 went %s to %s.  Floor: %d / %d cells (%d%%)." % [
			moves, _dir_name(dirs[0]), walkers[0], carved, target, int(100.0 * carved / (grid_w * grid_h))]
		if not await step(msg, 2): return

	note("Target reached: %d floor cells after %d moves. Notice: many moves walked over already-dug floor - that's why random walk gets slower as the cave grows." % [carved, moves], 3)


func _dir_name(d: Vector2i) -> String:
	match d:
		Vector2i(0, -1): return "UP"
		Vector2i(1, 0): return "RIGHT"
		Vector2i(0, 1): return "DOWN"
	return "LEFT"


func draw_overlay(_v: Control) -> void:
	for w in walkers:
		view.draw_circle(cell_center(w.x, w.y), maxf(3.0, cell_size * 0.45), Color("ff8c3a"))


func describe_cell(x: int, y: int) -> String:
	return "FLOOR" if get_cell(x, y) == FLOOR else "WALL"
