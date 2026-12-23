extends Control
## Base class for every lesson in the Teaching Lab.
##
## HOW A LESSON WORKS
## ------------------
## A lesson script `extends "res://core/lesson_base.gd"` and overrides:
##   _setup()            -> set title, explanation text, steps, legend and sliders
##   generate()          -> the algorithm itself, written as normal top-to-bottom code
##   draw_overlay(view)  -> (optional) extra drawing on top of the grid
##   cell_color(x, y)    -> (optional) custom colour for a grid cell
##   describe_cell(x, y) -> (optional) text shown when the mouse hovers a cell
##
## THE STEP TRICK
## --------------
## Inside generate() we write:
##       if not await step("What just happened", phase_index): return
## `step()` pauses the algorithm until the user presses Step / Play is ticking.
## This lets students read the algorithm as plain code while watching it run.
## It returns false when the run was restarted (new seed / slider moved), and
## then the old run simply stops.

signal back_requested
signal _advance

const DIRS4 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIRS8 := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0),                   Vector2i(1, 0),
	Vector2i(-1, 1),  Vector2i(0, 1),  Vector2i(1, 1),
]

# ---------------------------------------------------------------- lesson info
var lesson_title := "Untitled lesson"
var lesson_intro := ""                     ## BBCode shown in the right panel.
var algorithm_steps: Array[String] = []    ## Numbered steps, current one is highlighted.
var legend: Array = []                     ## [[Color, "text"], ...]
var lesson_doc := ""                       ## Path to the matching markdown lesson.

# ---------------------------------------------------------------- grid
var grid_w := 60
var grid_h := 40
var cells := PackedInt32Array()
var palette := {0: Color("1b1f27"), 1: Color("d9c9a3")}
var draw_grid_image := true    ## false = lesson draws everything in draw_overlay().
var show_grid_lines := true

# ---------------------------------------------------------------- runtime state
var rng := RandomNumberGenerator.new()     ## ALWAYS use this rng: same seed = same level.
var seed_value := 12345
var params := {}
var steps_per_second := 30.0
var playing := true
var instant := false
var running := false
var run_id := 0
var step_count := 0
var current_phase := -1
var status_text := ""
var hover_cell := Vector2i(-1, -1)
var cell_size := 10.0
var origin := Vector2.ZERO

var view: Control
var _param_defs: Array = []
var _acc := 0.0
var _dirty := true
var _img: Image
var _tex: ImageTexture
var _status_label: Label
var _hover_label: Label
var _steps_label: RichTextLabel
var _play_btn: Button
var _seed_edit: LineEdit
var _speed_label: Label


# =============================================================== override these
func _setup() -> void:
	pass


func generate() -> void:
	pass


func draw_overlay(_v: Control) -> void:
	pass


func cell_color(x: int, y: int) -> Color:
	return palette.get(cells[idx(x, y)], Color.MAGENTA)


func describe_cell(_x: int, _y: int) -> String:
	return ""


# =============================================================== helpers for lessons
## Pause here until the next tick. Returns false if this run was cancelled.
func step(message: String = "", phase: int = -1) -> bool:
	var my_id := run_id
	step_count += 1
	if message != "":
		status_text = message
	if phase >= 0 and phase != current_phase:
		current_phase = phase
		_update_steps_panel()
	_dirty = true
	if instant:
		return true
	await _advance
	return my_id == run_id


## Like step() but does not wait. Use it for the final message of an algorithm.
func note(message: String, phase: int = -1) -> void:
	status_text = message
	if phase >= 0 and phase != current_phase:
		current_phase = phase
		_update_steps_panel()
	_dirty = true


func add_slider(key: String, label: String, min_v: float, max_v: float, step_v: float, default_v: float) -> void:
	params[key] = default_v
	_param_defs.append({"type": "slider", "key": key, "label": label, "min": min_v, "max": max_v, "step": step_v})


func add_toggle(key: String, label: String, default_v: bool) -> void:
	params[key] = default_v
	_param_defs.append({"type": "toggle", "key": key, "label": label})


func get_i(key: String) -> int:
	return int(params[key])


func get_f(key: String) -> float:
	return float(params[key])


func get_b(key: String) -> bool:
	return bool(params[key])


func fill_grid(w: int, h: int, value: int) -> void:
	grid_w = w
	grid_h = h
	cells.resize(w * h)
	cells.fill(value)
	_dirty = true


func idx(x: int, y: int) -> int:
	return y * grid_w + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < grid_w and y < grid_h


func get_cell(x: int, y: int) -> int:
	return cells[idx(x, y)]


func set_cell(x: int, y: int, value: int) -> void:
	cells[idx(x, y)] = value


## Fisher-Yates shuffle that uses OUR seeded rng (Array.shuffle() would not).
func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func cell_rect(x: float, y: float) -> Rect2:
	return Rect2(origin + Vector2(x, y) * cell_size, Vector2.ONE * cell_size)


func cell_center(x: float, y: float) -> Vector2:
	return origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell_size


## Converts a rectangle in grid cells to a rectangle on screen.
func grid_rect_to_screen(r: Rect2i) -> Rect2:
	return Rect2(origin + Vector2(r.position) * cell_size, Vector2(r.size) * cell_size)


func draw_label(pos: Vector2, text: String, font_size: int = 14, color: Color = Color.WHITE, center: bool = true) -> void:
	if font_size < 6:
		return   # too small to read (tiny window) - skip
	var f := ThemeDB.fallback_font
	var p := pos
	if center:
		var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		p = Vector2(pos.x - sz.x / 2.0, pos.y + (f.get_ascent(font_size) - f.get_descent(font_size)) / 2.0)
	view.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.8))
	view.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# =============================================================== run control
func restart() -> void:
	run_id += 1
	var my_id := run_id
	instant = false
	rng.seed = seed_value
	step_count = 0
	current_phase = -1
	status_text = ""
	running = true
	_acc = 0.0
	_update_steps_panel()
	_update_buttons()
	await generate()
	if my_id != run_id:
		return
	running = false
	current_phase = algorithm_steps.size()
	_update_steps_panel()
	_update_buttons()
	status_text += "\n[Finished after %d steps. R = replay, S = new seed]" % step_count
	_dirty = true


func _toggle_play() -> void:
	if not running:
		playing = true
		restart()
		return
	playing = not playing
	_update_buttons()


func _step_once() -> void:
	if not running:
		return
	playing = false
	_update_buttons()
	_advance.emit()


func _finish() -> void:
	if not running:
		return
	instant = true
	_advance.emit()


func _new_seed() -> void:
	seed_value = randi() % 1000000
	_seed_edit.text = str(seed_value)
	restart()


# =============================================================== engine callbacks
func _ready() -> void:
	_setup()
	_build_ui()
	restart()


func _process(delta: float) -> void:
	if running and playing and not instant:
		_acc += delta * steps_per_second
		var n := mini(int(_acc), 5000)
		_acc -= n
		for i in n:
			if not running or instant:
				break
			_advance.emit()
	if _dirty:
		_dirty = false
		_status_label.text = status_text
		if draw_grid_image:
			_rebuild_image()
		view.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if k.echo and k.keycode != KEY_RIGHT:
		return
	match k.keycode:
		KEY_SPACE: _toggle_play()
		KEY_RIGHT, KEY_N: _step_once()
		KEY_F: _finish()
		KEY_R: restart()
		KEY_S: _new_seed()
		KEY_ESCAPE: back_requested.emit()
		_: return
	get_viewport().set_input_as_handled()


# =============================================================== drawing
func _rebuild_image() -> void:
	if cells.size() != grid_w * grid_h:
		return
	if _img == null or _img.get_width() != grid_w or _img.get_height() != grid_h:
		_img = Image.create(grid_w, grid_h, false, Image.FORMAT_RGBA8)
		_tex = null
	for y in grid_h:
		for x in grid_w:
			_img.set_pixel(x, y, cell_color(x, y))
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
	else:
		_tex.update(_img)


func _on_view_draw() -> void:
	view.draw_rect(Rect2(Vector2.ZERO, view.size), Color("101318"))
	var avail := view.size - Vector2(16, 16)
	cell_size = maxf(1.0, minf(avail.x / grid_w, avail.y / grid_h))
	origin = ((view.size - Vector2(grid_w, grid_h) * cell_size) / 2.0).floor()
	var full := Rect2(origin, Vector2(grid_w, grid_h) * cell_size)
	if draw_grid_image and _tex != null:
		view.draw_texture_rect(_tex, full, false)
	if show_grid_lines and cell_size >= 7.0:
		var c := Color(0, 0, 0, 0.22)
		for x in range(grid_w + 1):
			var px := origin.x + x * cell_size
			view.draw_line(Vector2(px, full.position.y), Vector2(px, full.end.y), c)
		for y in range(grid_h + 1):
			var py := origin.y + y * cell_size
			view.draw_line(Vector2(full.position.x, py), Vector2(full.end.x, py), c)
	draw_overlay(view)
	if in_bounds(hover_cell.x, hover_cell.y):
		view.draw_rect(cell_rect(hover_cell.x, hover_cell.y), Color(1, 1, 1, 0.9), false, 2.0)


func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var c := Vector2i(((e.position - origin) / cell_size).floor())
		if c != hover_cell:
			hover_cell = c
			if in_bounds(c.x, c.y):
				var extra := describe_cell(c.x, c.y)
				_hover_label.text = "Mouse over cell (%d, %d)%s" % [c.x, c.y, ("  -  " + extra) if extra != "" else ""]
			else:
				_hover_label.text = "Hover the grid to inspect a cell."
			view.queue_redraw()


func _update_steps_panel() -> void:
	if _steps_label == null:
		return
	var t := ""
	for i in algorithm_steps.size():
		var s := "%d. %s" % [i + 1, algorithm_steps[i]]
		if i < current_phase:
			t += "[color=#7fa67f]  ✓ %s[/color]\n" % s
		elif i == current_phase:
			t += "[bgcolor=#4a4020][color=#ffd970][b]> %s[/b][/color][/bgcolor]\n" % s
		else:
			t += "[color=#8b93a3]    %s[/color]\n" % s
	_steps_label.text = t


func _update_buttons() -> void:
	if _play_btn == null:
		return
	if not running:
		_play_btn.text = "Replay [Space]"
	else:
		_play_btn.text = "Pause [Space]" if playing else "Play [Space]"


# =============================================================== UI construction
func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _rich(text: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = true
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.text = text
	return r


## Label that wraps instead of forcing the panel wider.
func _wrap_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 1
	return l


func _section(parent: Control, text: String) -> void:
	var l := _wrap_label(text)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color("ffd970"))
	parent.add_child(HSeparator.new())
	parent.add_child(l)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# ---------- left side: title, canvas, status, controls
	var left_margin := MarginContainer.new()
	left_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_margin.size_flags_stretch_ratio = 2.0
	for side in ["left", "right", "top", "bottom"]:
		left_margin.add_theme_constant_override("margin_" + side, 8)
	root.add_child(left_margin)
	var left := VBoxContainer.new()
	left_margin.add_child(left)

	var top := HBoxContainer.new()
	top.add_child(_button("< Lessons [Esc]", func(): back_requested.emit()))
	var title := _wrap_label("  " + lesson_title)
	title.add_theme_font_size_override("font_size", 22)
	top.add_child(title)
	left.add_child(top)

	view = Control.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.clip_contents = true
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.draw.connect(_on_view_draw)
	view.gui_input.connect(_on_view_input)
	view.resized.connect(func(): _dirty = true)
	left.add_child(view)

	_status_label = _wrap_label("")
	_status_label.custom_minimum_size.y = 52
	_status_label.add_theme_font_size_override("font_size", 16)
	left.add_child(_status_label)

	_hover_label = _wrap_label("Hover the grid to inspect a cell.")
	_hover_label.add_theme_color_override("font_color", Color("8b93a3"))
	left.add_child(_hover_label)

	var bar := HFlowContainer.new()
	_play_btn = _button("Pause [Space]", _toggle_play)
	bar.add_child(_play_btn)
	bar.add_child(_button("Step [Right]", _step_once))
	bar.add_child(_button("Finish [F]", _finish))
	bar.add_child(_button("Restart [R]", restart))
	bar.add_child(_button("New seed [S]", _new_seed))
	var seed_lbl := Label.new()
	seed_lbl.text = "  Seed:"
	var seed_group := HBoxContainer.new()   # label + box wrap together
	seed_group.add_child(seed_lbl)
	bar.add_child(seed_group)
	_seed_edit = LineEdit.new()
	_seed_edit.text = str(seed_value)
	_seed_edit.custom_minimum_size.x = 90
	_seed_edit.text_submitted.connect(func(t: String):
		seed_value = t.to_int()
		_seed_edit.release_focus()
		restart())
	seed_group.add_child(_seed_edit)
	var speed_group := HBoxContainer.new()
	bar.add_child(speed_group)
	_speed_label = Label.new()
	_speed_label.custom_minimum_size.x = 170
	speed_group.add_child(_speed_label)
	var speed := HSlider.new()
	speed.min_value = 0
	speed.max_value = 100
	speed.custom_minimum_size.x = 160
	speed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed.focus_mode = Control.FOCUS_NONE
	speed.value = log(steps_per_second) / log(10.0) / 3.5 * 100.0
	_speed_label.text = "  Speed: %d steps/s" % roundi(steps_per_second)
	speed.value_changed.connect(func(v: float):
		steps_per_second = pow(10.0, v / 100.0 * 3.5)
		_speed_label.text = "  Speed: %d steps/s" % roundi(steps_per_second))
	speed_group.add_child(speed)
	left.add_child(bar)

	# ---------- right side: explanation panel
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 300
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	root.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(box)

	_section(box, "How it works")
	box.add_child(_rich(lesson_intro))
	_section(box, "Algorithm steps (current one highlighted)")
	_steps_label = _rich("")
	box.add_child(_steps_label)
	_update_steps_panel()

	if not _param_defs.is_empty():
		_section(box, "Parameters - change them and watch!")
		for def in _param_defs:
			_build_param(box, def)

	if not legend.is_empty():
		_section(box, "Legend")
		for item in legend:
			var row := HBoxContainer.new()
			var swatch := ColorRect.new()
			swatch.color = item[0]
			swatch.custom_minimum_size = Vector2(18, 18)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(swatch)
			var l := _wrap_label(" " + str(item[1]))
			row.add_child(l)
			box.add_child(row)

	_section(box, "Keyboard")
	box.add_child(_rich("[color=#8b93a3]Space play/pause · Right arrow single step · F finish instantly · R restart same seed · S new seed · Esc back[/color]"))
	if lesson_doc != "":
		box.add_child(_rich("[color=#8b93a3]Full lesson text: [b]teaching/%s[/b][/color]" % lesson_doc))


func _build_param(box: VBoxContainer, def: Dictionary) -> void:
	var key: String = def["key"]
	if def["type"] == "toggle":
		var cb := CheckBox.new()
		cb.text = def["label"]
		cb.button_pressed = params[key]
		cb.focus_mode = Control.FOCUS_NONE
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size.x = 1
		cb.toggled.connect(func(on: bool):
			params[key] = on
			restart())
		box.add_child(cb)
		return
	var lbl := _wrap_label("")
	var label_text: String = def["label"]
	var is_int: bool = def["step"] >= 1.0
	var fmt := func(v: float) -> String:
		return "%s: %s" % [label_text, str(int(v)) if is_int else "%.2f" % v]
	lbl.text = fmt.call(params[key])
	box.add_child(lbl)
	var s := HSlider.new()
	s.min_value = def["min"]
	s.max_value = def["max"]
	s.step = def["step"]
	s.value = params[key]
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v: float):
		params[key] = v
		lbl.text = fmt.call(v)
		restart())
	box.add_child(s)
