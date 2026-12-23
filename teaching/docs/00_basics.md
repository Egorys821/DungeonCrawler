# Lesson 0: Basics you need for every generator

## 1. What is procedural generation?

**Procedural generation (PCG)** means the computer builds content (levels, maps, rooms, loot) from
**rules + randomness** instead of a designer placing every tile by hand.

Why games use it:
- **Replayability**: every run of a roguelike is different.
- **Less hand work**: 6 hand-made room layouts plus a generator can give thousands of floors.
- **Surprise**: even the developer doesn't know exactly what will come out.

The danger: random ≠ fun. A good generator has **rules that guarantee quality**: the level is connected,
the boss is far from the start, no enemy spawns on top of the player. Most of this course is about those rules.

## 2. The grid

Almost every lesson uses a **2D grid** stored in a 1D array:

```gdscript
var cells := PackedInt32Array()      # size = width * height
func idx(x, y): return y * grid_w + x
```

Row `y`, column `x` → index `y * width + x`. Ask students to compute the index of (3, 2) on a 10-wide grid (answer: 23).

Each cell holds a small number: `0 = WALL`, `1 = FLOOR`, `2 = CORRIDOR`... The lesson's `palette` maps numbers to colours.

**Neighbours:**
- 4-neighbourhood (von Neumann): up, right, down, left → `DIRS4`
- 8-neighbourhood (Moore): also the diagonals → `DIRS8`

## 3. Seeds and deterministic randomness

Computers don't make true random numbers. They use a **pseudo-random number generator (PRNG)**:
a formula that turns a **seed** into a long sequence of numbers that *look* random.

**Same seed → same sequence → same level.** That's how games share "seeds" and how you reproduce a bug.

```gdscript
var rng := RandomNumberGenerator.new()
rng.seed = 12345
rng.randi_range(1, 6)   # always the same answer for seed 12345
```

Class demo: everybody types seed `777` in lesson 1 and compares screens. Identical! Then change one slider and compare again.

**Common mistake:** using the global `randi()`, `randf()` or `Array.shuffle()` in a generator. They
don't use your seed, so the level changes every time. That's why `lesson_base.gd` has its own `shuffle()`
that uses `rng`.

## 4. The "step" trick used in this lab

To *watch* an algorithm, it must pause in the middle. GDScript can pause a function with `await`:

```gdscript
func generate() -> void:
    fill_grid(60, 40, WALL)
    if not await step("Map is solid rock", 0): return
    while carved < target:
        ...dig one cell...
        if not await step("Dug a cell", 2): return
```

`step()` (in `core/lesson_base.gd`) waits for the `_advance` signal. The Play timer or the Step button
emits that signal. **Finish** sets `instant = true`, and from then on `step()` returns immediately so
the rest runs in one go.

It returns `false` when the user restarted (new seed / slider moved). Then the old run stops with `return`.

**In a real game** just delete the `step()` lines. The algorithm is the same.

## 5. Two families of generators

| Constructive (lessons 1–6) | Search / constraint based (lesson 7) |
|---|---|
| Build the level in one pass with rules | Try, check, fix or retry |
| Fast and predictable | More control over local patterns |
| Random Walk, Cellular Automata, BSP, Room scatter, Noise, Room grid | Wave Function Collapse, generate-and-test |

Lesson 6 already mixes both: build fast, then **check** and **retry** if the result is bad. Retrying is a
real technique, not cheating. It's cheap when one attempt takes a millisecond.

## 6. Vocabulary sheet for students

- **Seed**: number that decides the whole random sequence
- **Tile / cell**: one square of the grid
- **Connected**: you can walk from any floor cell to any other
- **Graph**: dots (nodes) connected by lines (edges)
- **Tree**: graph with no loops; N nodes → N − 1 edges
- **BFS (breadth-first search)**: explore in rings using a queue (lessons 2, 6, 8)
- **Heuristic**: a rule of thumb ("cut the long side")

## Exercises

1. On squared paper, draw a 10×10 grid and number cells using `y * 10 + x`.
2. In any lesson, find a seed you like and write it down. Restart and check you get the same map.
3. Open `lessons/01_random_walk.gd` and find each `step(...)` call. What does each pause show?
