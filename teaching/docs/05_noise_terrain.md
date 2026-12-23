# Lesson 5: Noise Heightmaps (Value Noise + Octaves)

Code: `lessons/05_noise_terrain.gd`

## The idea in one sentence

Smooth random numbers (noise), layered at several sizes, give natural-looking terrain. Thresholds turn the numbers into water, grass and mountains.

## Why not just `randf()` per cell?

Pure random values change completely from one cell to the next. That's TV static. Terrain needs
**coherence**: neighbouring cells should have *similar* heights. Noise functions (Value, Perlin, Simplex) give exactly that.

## Value noise, step by step

1. **Lattice**: every `S` cells, store a random value 0..1 (the dots in the app).
2. **Interpolate**: for a cell at `(x, y)`:
   - `fx = x / S`, `x0 = floor(fx)`, `tx = fx − x0` (how far between two dots, 0..1). Same for y.
   - Get the 4 surrounding dots `v00, v10, v01, v11`.
   - Smooth the fraction: `t = t*t*(3 − 2t)` (smoothstep). Without it you see diamond-shaped creases.
   - `top = lerp(v00, v10, tx)`, `bottom = lerp(v01, v11, tx)`, `value = lerp(top, bottom, ty)`.

## Octaves (fBm, fractal Brownian motion)

One layer = big soft blobs. Real terrain has detail at every scale. So we add layers:

| Octave | Spacing (S) | Amplitude |
|---|---|---|
| 1 | 24 | 1.0 |
| 2 | 12 | 0.5 |
| 3 | 6 | 0.25 |
| 4 | 3 | 0.125 |

Each new octave: **frequency × 2** (spacing ÷ 2, the "lacunarity") and **amplitude × persistence** (≈ 0.5, the "gain").
Sum them up and divide by the total amplitude.

```
height = 0; amp = 1; total = 0; S = start_spacing
for o in octaves:
    height += amp * value_noise(x / S, y / S, lattice[o])
    total  += amp
    amp *= persistence; S /= 2
height /= total
```

## Normalise and classify

After all octaves, values rarely reach exactly 0 or 1, so we rescale to 0..1. Then thresholds:

```
h < water − 0.12  → deep water
h < water         → shallow water
h < water + 0.04  → sand
h < water + 0.22  → grass
h < water + 0.36  → forest
h < water + 0.48  → rock
else              → snow
```

## Godot's built-in noise

```gdscript
var noise := FastNoiseLite.new()
noise.seed = 123
noise.noise_type = FastNoiseLite.TYPE_PERLIN   # or SIMPLEX, CELLULAR (Voronoi), VALUE
noise.frequency = 1.0 / 24.0
noise.fractal_type = FastNoiseLite.FRACTAL_FBM
noise.fractal_octaves = 4
noise.fractal_gain = 0.5
var h := noise.get_noise_2d(x, y)              # -1..1
```

Tick "Use Godot FastNoiseLite" in the app to compare. Perlin noise uses random **gradients** at the lattice
points instead of random **values**, which removes the slightly "blocky" look of value noise.

## Uses in a dungeon game

- **Cave mask**: `FLOOR if noise(x, y) > 0.5` (then flood fill like lesson 2).
- **Decoration**: grass/moss where noise > 0.6, cracks where another noise > 0.7.
- **Variation per room**: sample noise at the room's grid position for difficulty or biome.
- **Lighting/colour** variation so tiles don't look copy-pasted.

## Parameters

| Slider | Effect |
|---|---|
| Lattice spacing | Small = busy/noisy; big = huge continents |
| Octaves | 1 = blobby; 4–6 = detailed coastlines |
| Persistence | Low = smooth; high = rough, rocky |
| Water level | Archipelago (high) vs continent (low). Same heights, new map! |

## Exercises

1. **Paper:** 1D noise. Put random numbers every 4 squares on graph paper and draw a smooth curve through them. Then add a second curve every 2 squares at half height. Add them.
2. In the app, set octaves = 1 and step through. Then octaves = 6. Describe the difference.
3. **Code:** make an island by subtracting distance from the centre: `h -= distance_to_centre * k`.
4. **Code:** use noise to make a cave map (`h > 0.5` = floor) and compare it with lesson 2.
5. **Code:** add a second noise for **moisture** and pick biomes from (height, moisture), e.g. desert = low moisture.
