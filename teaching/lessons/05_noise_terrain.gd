extends "res://core/lesson_base.gd"
## LESSON 05 - Noise heightmaps (Value noise + octaves / fBm)
## We build smooth noise from scratch so students see what Perlin-style noise
## really is, then compare with Godot's built-in FastNoiseLite.

var heights := PackedFloat32Array()
var show_biomes := false
var lattice_pts: Array = []       # [Vector2 grid position, value]
var scan_row := -1


func _setup() -> void:
	lesson_title = "05 - Noise Heightmaps (Value Noise + Octaves)"
	lesson_intro = """[b]Pure random[/b] numbers per cell look like TV static - useless for terrain. We want [b]smooth randomness[/b]: neighbouring cells should have similar values. That's what [b]noise[/b] (Perlin, Simplex, Value noise) gives us.

[b]Value noise in 2 steps:[/b]
1. Make a coarse [b]lattice[/b]: a random number (0..1) every [i]S[/i] cells (the dots).
2. For every cell, find the 4 surrounding dots and [b]blend[/b] (interpolate) between them. We use [i]smoothstep[/i] t*t*(3-2t) instead of a straight line, so there are no sharp creases.

[b]Octaves (fBm - fractal Brownian motion):[/b] one layer is too blobby. Add another layer with [b]2x the frequency[/b] (dots twice as close) and [b]half the strength[/b] (persistence), then another... Big layers = continents, small layers = rocky detail. Like mountains + hills + pebbles.

3. Finally [b]classify[/b] heights with thresholds: deep water < water < sand < grass < forest < rock < snow.

[b]In dungeons[/b] noise is used for: cave masks (floor if noise > 0.5), placing decoration / grass / lava, biome per room, enemy density, lighting variation.

Tick [i]Use Godot FastNoiseLite[/i] to see the engine doing all of this in one call."""
	algorithm_steps = [
		"Create a coarse lattice of random values (one every S cells)",
		"Octave 1: smooth interpolation between lattice points",
		"More octaves: frequency x2, amplitude x persistence, add them up",
		"Normalise all heights to the range 0..1",
		"Classify heights into terrain with thresholds",
	]
	legend = [[Color("1d3b6e"), "Deep water"], [Color("3a6fb0"), "Shallow water"], [Color("d8c88a"), "Sand"],
		[Color("5f9e45"), "Grass"], [Color("2f6b33"), "Forest"], [Color("7c736a"), "Rock"], [Color("f2f2f2"), "Snow"]]
	add_slider("width", "Map width", 40, 200, 1, 128)
	add_slider("height", "Map height", 30, 120, 1, 80)
	add_slider("scale", "Lattice spacing S (bigger = smoother)", 4, 64, 1, 24)
	add_slider("octaves", "Octaves", 1, 7, 1, 4)
	add_slider("persistence", "Persistence (strength of each next octave)", 0.1, 0.9, 0.05, 0.5)
	add_slider("water", "Water level", 0.2, 0.7, 0.01, 0.45)
	add_toggle("builtin", "Use Godot FastNoiseLite instead", false)
	add_toggle("biomes", "Colour as terrain at the end (else grayscale)", true)
	show_grid_lines = false
	steps_per_second = 12


func generate() -> void:
	fill_grid(get_i("width"), get_i("height"), 0)
	heights.resize(grid_w * grid_h)
	heights.fill(0.0)
	show_biomes = false
	lattice_pts = []
	scan_row = -1

	if get_b("builtin"):
		var fnl := FastNoiseLite.new()
		fnl.seed = seed_value
		fnl.noise_type = FastNoiseLite.TYPE_PERLIN
		fnl.frequency = 1.0 / get_f("scale")
		fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
		fnl.fractal_octaves = get_i("octaves")
		fnl.fractal_gain = get_f("persistence")
		for y in grid_h:
			for x in grid_w:
				heights[idx(x, y)] = fnl.get_noise_2d(x, y)
		if not await step("FastNoiseLite: Perlin noise + %d fBm octaves in ONE call: noise.get_noise_2d(x, y). Values are -1..1." % get_i("octaves"), 2): return
	else:
		var octaves := get_i("octaves")
		var persistence := get_f("persistence")
		var spacing := get_f("scale")
		var amp := 1.0
		var total_amp := 0.0
		var acc := PackedFloat32Array()
		acc.resize(grid_w * grid_h)
		acc.fill(0.0)
		for o in octaves:
			# lattice for this octave: (grid / spacing) + 2 random values per axis
			var lw := int(ceil(grid_w / spacing)) + 2
			var lh := int(ceil(grid_h / spacing)) + 2
			var lattice := PackedFloat32Array()
			lattice.resize(lw * lh)
			for i in lattice.size():
				lattice[i] = rng.randf()
			if o == 0:
				for ly in lh:
					for lx in lw:
						lattice_pts.append([Vector2(lx, ly) * spacing, lattice[ly * lw + lx]])
				if not await step("Octave 1 lattice: %d x %d random values, one every %d cells. Everything in between is still unknown (black)." % [lw, lh, int(spacing)], 0): return
			var phase := 1 if o == 0 else 2
			for y in grid_h:
				scan_row = y
				for x in grid_w:
					var fx := x / spacing
					var fy := y / spacing
					var x0 := int(fx)
					var y0 := int(fy)
					var tx := smooth(fx - x0)
					var ty := smooth(fy - y0)
					var v00 := lattice[y0 * lw + x0]
					var v10 := lattice[y0 * lw + x0 + 1]
					var v01 := lattice[(y0 + 1) * lw + x0]
					var v11 := lattice[(y0 + 1) * lw + x0 + 1]
					var v := lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)
					var i := idx(x, y)
					acc[i] += v * amp
					heights[i] = acc[i] / (total_amp + amp)
				if y % 4 == 3 or y == grid_h - 1:
					var msg := "Octave %d (spacing %.1f, amplitude %.3f): blending the 4 nearest lattice values, row %d." % [o + 1, spacing, amp, y]
					if not await step(msg, phase): return
			scan_row = -1
			lattice_pts = []
			total_amp += amp
			if not await step("Octave %d added. Next octave: spacing / 2 = %.1f, amplitude x %.2f = %.3f." % [o + 1, spacing / 2.0, persistence, amp * persistence], phase): return
			amp *= persistence
			spacing = maxf(1.0, spacing / 2.0)

	# ---- normalise to 0..1
	var lo := INF
	var hi := -INF
	for h in heights:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	for i in heights.size():
		heights[i] = (heights[i] - lo) / maxf(0.0001, hi - lo)
	if not await step("Normalised: lowest value %.3f -> 0, highest %.3f -> 1. Now thresholds are easy to choose." % [lo, hi], 3): return

	if get_b("biomes"):
		show_biomes = true
		note("Classified: below %.2f = water, then sand, grass, forest, rock, snow. Hover a cell to see its height. Try the Water level slider!" % get_f("water"), 4)
	else:
		note("Grayscale heightmap: black = low, white = high.", 4)


func smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func cell_color(x: int, y: int) -> Color:
	var h := heights[idx(x, y)]
	if not show_biomes:
		return Color(h, h, h)
	var w := get_f("water")
	if h < w - 0.12: return Color("1d3b6e")
	if h < w: return Color("3a6fb0")
	if h < w + 0.04: return Color("d8c88a")
	if h < w + 0.22: return Color("5f9e45")
	if h < w + 0.36: return Color("2f6b33")
	if h < w + 0.48: return Color("7c736a")
	return Color("f2f2f2")


func draw_overlay(_v: Control) -> void:
	for p in lattice_pts:
		var pos: Vector2 = origin + p[0] * cell_size
		if pos.x > origin.x + grid_w * cell_size + 1 or pos.y > origin.y + grid_h * cell_size + 1:
			continue
		var g: float = p[1]
		view.draw_circle(pos, 7, Color(g, g, g))
		view.draw_arc(pos, 7, 0, TAU, 16, Color("ffd970"), 1.5)
	if scan_row >= 0:
		var r := Rect2(origin + Vector2(0, scan_row) * cell_size, Vector2(grid_w, 1) * cell_size)
		view.draw_rect(r, Color("ffd970"), false, 2.0)


func describe_cell(x: int, y: int) -> String:
	return "height = %.3f" % heights[idx(x, y)]
