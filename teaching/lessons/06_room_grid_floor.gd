extends "res://core/lesson_base.gd"
## LESSON 06 - Room-grid floor plan (roguelite style)
## A floor is a small grid of square room slots. Rooms grow outward from the
## start room with a BFS queue. Rooms that add no neighbours are dead ends;
## the farthest dead end becomes the Boss room, others become Treasure / Shop.
## Output = a list of rooms with a RoomType and the doors they need -
## exactly what DungeonCrawler's RoomLayoutResource / DoorResource describe.

const EMPTY := 0
const FIGHT := 1
const STARTING := 2
const BOSS := 3
const TREASURE := 4
const SHOP := 5
const LORE := 6
const TYPE_NAMES := ["Empty", "Fight", "Starting", "Boss", "Treasure", "Shop", "Lore"]
const TYPE_COLORS := [Color("1b1f27"), Color("8f9bb3"), Color("5fd35f"), Color("e04848"), Color("ffd24a"), Color("4ab8ff"), Color("b77dff")]
const TYPE_LETTERS := ["", "", "S", "B", "T", "$", "L"]

var dist := {}            # Vector2i -> distance (rooms) from start
var parent := {}          # Vector2i -> Vector2i (the room it grew from = where its door is)
var queue_view: Array[Vector2i] = []
var current := Vector2i(-1, -1)
var looking_at := Vector2i(-1, -1)
var looking_ok := false
var end_rooms: Array[Vector2i] = []


func _setup() -> void:
	lesson_title = "06 - Room-Grid Floor (Roguelite Floor Plan)"
	lesson_intro = """Many roguelites build a floor out of [b]same-size rooms on a small grid[/b] (here 9 x 8 slots). Each room later gets a hand-made layout, and doors connect neighbouring rooms. This is exactly what [b]DungeonCrawler[/b] needs: "Floor with rooms, doors closed until enemies die".

[b]Growing the floor (Breadth First Search):[/b]
Put the start room in the middle and in a [b]queue[/b]. Take the next room from the queue and look at its 4 neighbours. Add a neighbour room [b]only if[/b]:
• it is inside the grid and still empty
• we haven't reached the target room count
• it would touch [b]only one[/b] existing room (no clumps / 2x2 blocks - keeps rooms in corridors)
• a coin flip says yes (50%) - this randomness makes branches

Added rooms go to the back of the queue. If a room added [b]no[/b] neighbours, it's a [b]dead end[/b].
Not enough rooms when the queue is empty? Throw it away and [b]try again[/b] (cheap!).

[b]Special rooms:[/b] sort dead ends by distance from start. The [b]farthest[/b] = Boss. Next ones = Treasure, Shop, Lore. Dead ends are perfect: the player must make a choice to visit them.

[b]Doors:[/b] each room has a door towards the room it grew from (Top / Bottom / Left / Right = your DoorOrientation enum)."""
	algorithm_steps = [
		"Place the Starting room in the centre, put it in the queue",
		"Pop a room; try to add each of its 4 neighbours (rules + 50% chance)",
		"Room that added nobody = dead end",
		"Check: enough rooms & dead ends? otherwise retry",
		"Farthest dead end = Boss, then Treasure, Shop, Lore",
		"Export: every room -> RoomType + list of door orientations",
	]
	legend = []
	for t in range(1, TYPE_NAMES.size()):
		legend.append([TYPE_COLORS[t], "%s room %s" % [TYPE_NAMES[t], ("(" + TYPE_LETTERS[t] + ")") if TYPE_LETTERS[t] != "" else "(number = distance from start)"]])
	legend.append([Color("ffd970"), "Room being processed (queue front)"])
	add_slider("width", "Floor grid width", 5, 15, 1, 9)
	add_slider("height", "Floor grid height", 5, 12, 1, 8)
	add_slider("rooms", "Target room count", 6, 40, 1, 13)
	add_slider("chance", "Chance to grow into a neighbour %", 10, 100, 5, 50)
	add_toggle("lore", "Add a Lore room", true)
	draw_grid_image = false
	show_grid_lines = false
	steps_per_second = 4


func generate() -> void:
	var target := get_i("rooms")
	var attempt := 0
	while true:
		attempt += 1
		if attempt > 300:
			note("Gave up after 300 attempts - these settings are (almost) impossible. Lower the room count or raise the grid size / chance.", 3)
			return
		fill_grid(get_i("width"), get_i("height"), EMPTY)
		dist.clear()
		parent.clear()
		end_rooms.clear()
		current = Vector2i(-1, -1)
		looking_at = Vector2i(-1, -1)
		target = mini(target, grid_w * grid_h)

		# ---- 1. start room
		var start := Vector2i(grid_w / 2, grid_h / 2)
		set_cell(start.x, start.y, STARTING)
		dist[start] = 0
		var count := 1
		queue_view = [start]
		if not await step("Attempt %d: Starting room at %s goes into the queue." % [attempt, start], 0): return

		# ---- 2. grow with a BFS queue
		while not queue_view.is_empty():
			var cur: Vector2i = queue_view.pop_front()
			current = cur
			var added := 0
			var dirs := DIRS4.duplicate()
			shuffle(dirs)
			for d in dirs:
				var nb: Vector2i = cur + d
				looking_at = nb
				var reason := ""
				if not in_bounds(nb.x, nb.y):
					reason = "outside the grid"
				elif get_cell(nb.x, nb.y) != EMPTY:
					reason = "already a room there"
				elif count >= target:
					reason = "target of %d rooms reached" % target
				elif count_neighbours(nb) > 1:
					reason = "it would touch 2+ rooms (would make a clump)"
				elif rng.randf() * 100.0 >= get_f("chance"):
					reason = "coin flip said no"
				looking_ok = reason == ""
				if looking_ok:
					set_cell(nb.x, nb.y, FIGHT)
					dist[nb] = int(dist[cur]) + 1
					parent[nb] = cur
					queue_view.append(nb)
					count += 1
					added += 1
					if not await step("From %s: neighbour %s ADDED (room %d/%d, distance %d). Queue: %d rooms." % [cur, nb, count, target, dist[nb], queue_view.size()], 1): return
				elif in_bounds(nb.x, nb.y):
					if not await step("From %s: neighbour %s skipped - %s." % [cur, nb, reason], 1): return
			looking_at = Vector2i(-1, -1)
			if added == 0 and cur != start:
				end_rooms.append(cur)
				if not await step("%s added no neighbours -> DEAD END #%d (distance %d)." % [cur, end_rooms.size(), dist[cur]], 2): return
		current = Vector2i(-1, -1)

		# ---- 3. validate
		var needed := 3 + (1 if get_b("lore") else 0)
		if count < target:
			if not await step("Queue is empty but we only have %d/%d rooms -> throw this floor away and RETRY." % [count, target], 3): return
			continue
		if end_rooms.size() < needed:
			if not await step("Only %d dead ends, we need %d for the special rooms -> RETRY." % [end_rooms.size(), needed], 3): return
			continue
		if not await step("Valid floor: %d rooms, %d dead ends (attempt %d)." % [count, end_rooms.size(), attempt], 3): return
		break

	# ---- 4. special rooms: farthest dead end first
	end_rooms.sort_custom(func(a, b): return dist[a] > dist[b])
	var specials := [BOSS, TREASURE, SHOP]
	if get_b("lore"):
		specials.append(LORE)
	for i in specials.size():
		var c: Vector2i = end_rooms[i]
		set_cell(c.x, c.y, specials[i])
		var why := "the FARTHEST dead end (distance %d) - player must cross the floor" % dist[c] if i == 0 else "next farthest dead end (distance %d)" % dist[c]
		if not await step("%s room = %s." % [TYPE_NAMES[specials[i]], why], 4): return

	# ---- 5. export
	var lines := PackedStringArray()
	for y in grid_h:
		for x in grid_w:
			var c := Vector2i(x, y)
			if get_cell(x, y) != EMPTY:
				lines.append("%s %s doors=%s" % [TYPE_NAMES[get_cell(x, y)], c, ",".join(doors_of(c))])
	print("--- Floor export (seed %d) ---\n" % seed_value + "\n".join(lines))
	note("Floor ready! Hover a room to see its RoomType and doors. The full list was printed to the Output panel - that's what you'd turn into RoomLayoutResources.", 5)


func count_neighbours(c: Vector2i) -> int:
	var n := 0
	for d in DIRS4:
		var nb: Vector2i = c + d
		if in_bounds(nb.x, nb.y) and get_cell(nb.x, nb.y) != EMPTY:
			n += 1
	return n


## Door orientations of a room, named like DungeonCrawler's DoorOrientation enum.
func doors_of(c: Vector2i) -> PackedStringArray:
	var out := PackedStringArray()
	var names := {Vector2i(0, -1): "Top", Vector2i(1, 0): "Right", Vector2i(0, 1): "Bottom", Vector2i(-1, 0): "Left"}
	for d in DIRS4:
		var nb: Vector2i = c + d
		if _connected(c, nb):
			out.append(names[d])
	return out


func _connected(a: Vector2i, b: Vector2i) -> bool:
	return (parent.has(a) and parent[a] == b) or (parent.has(b) and parent[b] == a)


func draw_overlay(_v: Control) -> void:
	var gap := cell_size * 0.12
	# grid slots
	for y in grid_h:
		for x in grid_w:
			view.draw_rect(cell_rect(x, y).grow(-gap), Color(1, 1, 1, 0.04))
	# doors (drawn under rooms so they look like connectors)
	for child in parent:
		var a := cell_center(child.x, child.y)
		var b := cell_center(parent[child].x, parent[child].y)
		view.draw_line(a, b, Color("c9a46a"), cell_size * 0.18)
	# rooms
	for y in grid_h:
		for x in grid_w:
			var t := get_cell(x, y)
			if t == EMPTY:
				continue
			var r := cell_rect(x, y).grow(-gap)
			view.draw_rect(r, TYPE_COLORS[t])
			var c := Vector2i(x, y)
			var text: String = TYPE_LETTERS[t] if TYPE_LETTERS[t] != "" else str(dist.get(c, ""))
			draw_label(r.get_center(), text, int(cell_size * 0.35), Color.WHITE)
	# queue markers
	for q in queue_view:
		view.draw_circle(cell_rect(q.x, q.y).position + Vector2(cell_size * 0.25, cell_size * 0.25), cell_size * 0.07, Color("ffd970"))
	if in_bounds(current.x, current.y):
		view.draw_rect(cell_rect(current.x, current.y).grow(-gap * 0.5), Color("ffd970"), false, 4.0)
	if in_bounds(looking_at.x, looking_at.y):
		var col := Color("6fdc6f") if looking_ok else Color("ff5a5a")
		view.draw_rect(cell_rect(looking_at.x, looking_at.y).grow(-gap * 1.5), col, false, 3.0)


func describe_cell(x: int, y: int) -> String:
	var t := get_cell(x, y)
	if t == EMPTY:
		return "empty slot, touches %d room(s)" % count_neighbours(Vector2i(x, y))
	var c := Vector2i(x, y)
	return "RoomType.%s, distance %s, doors: %s" % [TYPE_NAMES[t], dist.get(c, "?"), ", ".join(doors_of(c))]
