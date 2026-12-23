# Procedural Level Generation: Teaching Lab (Godot 4.6)

A standalone Godot project for learning and teaching procedural level generation.
It is **separate from the DungeonCrawler game**: nothing in `dangen-crawler/` is used or changed.

Each lesson is an **interactive, step-by-step visualisation**. Students can pause any algorithm,
advance it one step at a time, read what just happened, and drag sliders to see how the parameters
change the result.

## How to open

1. Start Godot 4.6 (the regular or the .NET/mono build both work. The lab is pure GDScript and needs no C# build).
2. Project Manager → **Import** → select `teaching/project.godot`.
3. Press **F5** (Run Project). The lesson menu opens.

## Controls (every lesson)

| Key / button | What it does |
|---|---|
| `Space` | Play / pause the animation |
| `Right arrow` | One single step (hold it to step fast) |
| `F` | Finish instantly |
| `R` | Restart with the same seed (same result!) |
| `S` | New random seed |
| Seed box | Type a seed + Enter: share seeds with students |
| Speed slider | 1 to 3000 steps per second |
| Sliders / checkboxes on the right | Change the parameters. The algorithm restarts with the same seed |
| Mouse over the grid | Inspect a cell (value, distance, options...) |
| `Esc` | Back to the menu |

## Course plan

| # | Lesson | Big idea | Family | Lesson text |
|---|---|---|---|---|
| 0 | Basics | grids, seeds, RNG, the "step" trick | — | [docs/00_basics.md](docs/00_basics.md) |
| 1 | Random Walk | an agent carves the map | agent-based | [docs/01_random_walk.md](docs/01_random_walk.md) |
| 2 | Cellular Automata | local rules → global shapes, flood fill | simulation | [docs/02_cellular_automata.md](docs/02_cellular_automata.md) |
| 3 | BSP Dungeon | recursive splitting, trees | space partitioning | [docs/03_bsp_dungeon.md](docs/03_bsp_dungeon.md) |
| 4 | Room Scatter + MST | rejection sampling, graphs, Prim | graph-based | [docs/04_room_scatter_mst.md](docs/04_room_scatter_mst.md) |
| 5 | Noise Heightmaps | smooth randomness, octaves | noise / signal | [docs/05_noise_terrain.md](docs/05_noise_terrain.md) |
| 6 | Room-Grid Floor | BFS growth, dead ends, special rooms | graph / grid | [docs/06_room_grid_floor.md](docs/06_room_grid_floor.md) |
| 7 | Wave Function Collapse | constraint solving, propagation | constraint-based | [docs/07_wave_function_collapse.md](docs/07_wave_function_collapse.md) |
| 8 | Distance Maps | BFS / Dijkstra map, placing content | analysis | [docs/08_distance_maps.md](docs/08_distance_maps.md) |
| 9 | Putting it together | hybrids + a plan for DungeonCrawler | — | [docs/09_combining_for_dungeoncrawler.md](docs/09_combining_for_dungeoncrawler.md) |

Suggested pacing: one lesson per session of 45–90 minutes. Demo first (5 min), work through the steps on
paper or the whiteboard, step through in the app together, then the exercises at the end of each lesson file.

## Project layout

```
teaching/
├── project.godot          standalone project (main scene = main.tscn)
├── main.tscn
├── core/
│   ├── main.gd            lesson menu
│   └── lesson_base.gd     shared UI, grid drawing, step / play / finish machinery
├── lessons/               ONE FILE PER ALGORITHM, read these with students
│   ├── 01_random_walk.gd
│   ├── ...
│   └── 08_distance_maps.gd
└── docs/                  lesson texts: theory, pseudocode, exercises
```

Every lesson script reads from top to bottom like the algorithm itself. Wherever you see

```gdscript
if not await step("what just happened", phase): return
```

the algorithm pauses so the screen can show that moment. Remove those lines and you have the plain
algorithm, ready to copy into a game. `docs/00_basics.md` explains the trick.

## Making your own lesson

1. Copy any file in `lessons/`. It must start with `extends "res://core/lesson_base.gd"`.
2. Fill `_setup()` (title, text, steps, sliders) and `generate()` (the algorithm).
3. Add a line to `LESSONS` in `core/main.gd`.

## Sources used to pick the algorithms

- Marco Niemann, *Constructive Generation Methods for Dungeons* (thesis, Univ. Münster): https://www.wi.uni-muenster.de/sites/wi/files/users/mpreu_02/games-material/ba-vm-ss2015/marco_niemann_-_constructive_generation_methods_for_dungeons_-_thesis.pdf
- *Procedural Content Generation in Games*, ch. 3 "Constructive generation methods for dungeons and levels": https://pure.tudelft.nl/ws/files/45041707/chapter03.Online.pdf
- PulseGeek, *Dungeon Generation Algorithms: Patterns and Tradeoffs*: https://pulsegeek.com/articles/dungeon-generation-algorithms-patterns-and-tradeoffs/
- Boris the Brave, *Dungeon Generation in Binding of Isaac*: https://boristhebrave.com/2020/09/12/dungeon-generation-in-binding-of-isaac
- Boris the Brave, *Dungeon Generation in Unexplored*: https://www.boristhebrave.com/2021/04/10/dungeon-generation-in-unexplored/
- Bob Nystrom, *Rooms and Mazes*: https://journal.stuffwithstuff.com/2014/12/21/rooms-and-mazes
- Red Blob Games, *BFS dungeons*: https://www.redblobgames.com/x/2043-bfs-dungeons/
- 80.lv, *Studying Dungeon Generation in Enter the Gungeon*: https://80.lv/articles/studying-dungeon-generation-in-enter-the-gungeon
- Maxim Gumin, WaveFunctionCollapse (original repo): https://github.com/mxgmn/WaveFunctionCollapse
