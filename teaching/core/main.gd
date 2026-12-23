extends Control
## Lesson menu. Opens a lesson script and returns here when it emits back_requested.

const LESSONS := [
	["res://lessons/01_random_walk.gd", "01  Random Walk (Drunkard's Walk)",
		"A 'drunk' walker wanders and carves floor.\nSimplest algorithm - perfect first lesson. Organic caves."],
	["res://lessons/02_cellular_automata.gd", "02  Cellular Automata Caves",
		"Random noise + 'majority vote' smoothing = natural caves.\nAlso teaches flood fill to remove unreachable pockets."],
	["res://lessons/03_bsp_dungeon.gd", "03  BSP Dungeon (Binary Space Partitioning)",
		"Cut the map in half again and again, put a room in each piece,\nthen connect siblings. Classic roguelike dungeon."],
	["res://lessons/04_room_scatter_mst.gd", "04  Room Scatter + Minimum Spanning Tree",
		"Throw random rooms, reject overlaps, connect them with\nPrim's MST + a few extra loops. Graph theory in games!"],
	["res://lessons/05_noise_terrain.gd", "05  Noise Heightmaps (Value Noise + Octaves)",
		"Build smooth noise from scratch, stack octaves (fBm),\nturn heights into water / sand / grass / mountains."],
	["res://lessons/06_room_grid_floor.gd", "06  Room-Grid Floor (Roguelite Floor Plan)",
		"Grow a floor of square rooms from a start room. Dead ends become\nBoss / Treasure / Shop. Same idea as the DungeonCrawler floor!"],
	["res://lessons/07_wave_function_collapse.gd", "07  Wave Function Collapse (Tiled)",
		"Every cell starts as 'any tile', then collapse + propagate rules\nuntil the whole map fits together. Constraint solving."],
	["res://lessons/08_distance_maps.gd", "08  Distance Maps & Gameplay Placement",
		"BFS / Dijkstra map from the start: place the exit far away,\ntrace the critical path, spread enemies and treasure fairly."],
]

var _menu: Control
var _lesson: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_menu()
	_handle_cmdline()


func _build_menu() -> void:
	var bg := ColorRect.new()
	bg.color = Color("161a21")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_menu = MarginContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		_menu.add_theme_constant_override("margin_" + side, 32)
	add_child(_menu)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_menu.add_child(box)

	var title := Label.new()
	title.text = "Procedural Level Generation - Teaching Lab"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("ffd970"))
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Pick a lesson. Every algorithm runs step by step: press Step to see one move at a time, " \
		+ "Play to animate, move the sliders to change parameters.\nTeacher notes, pseudocode and exercises: teaching/docs/*.md   (start with docs/00_basics.md)"
	sub.add_theme_color_override("font_color", Color("aab2c0"))
	box.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)

	for i in LESSONS.size():
		var info: Array = LESSONS[i]
		var b := Button.new()
		b.text = "%s\n%s" % [info[1], info[2]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(300, 110)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(open_lesson.bind(i))
		grid.add_child(b)


func open_lesson(i: int) -> void:
	var script: GDScript = load(LESSONS[i][0])
	_lesson = script.new()
	_lesson.lesson_doc = "docs/%s.md" % LESSONS[i][0].get_file().get_basename()
	_lesson.back_requested.connect(close_lesson)
	_menu.visible = false
	add_child(_lesson)


func close_lesson() -> void:
	if _lesson:
		_lesson.queue_free()
		_lesson = null
	_menu.visible = true


## Dev helper: `godot --path teaching -- --lesson=3 --shot=C:/tmp/a.png`
## opens a lesson, finishes it instantly and saves a screenshot.
func _handle_cmdline() -> void:
	var lesson := -1
	var shot := ""
	var steps := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lesson="):
			lesson = a.trim_prefix("--lesson=").to_int() - 1
		elif a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		elif a.begins_with("--steps="):
			steps = a.trim_prefix("--steps=").to_int()
	if lesson >= 0:
		open_lesson(lesson)
	if shot == "":
		return
	await get_tree().process_frame
	if _lesson == null:
		pass
	elif steps < 0:
		_lesson._finish()
	else:
		_lesson.playing = false
		for i in steps:
			_lesson._advance.emit()
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()
