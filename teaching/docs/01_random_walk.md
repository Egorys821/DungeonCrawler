# Lesson 1: Random Walk (Drunkard's Walk)

Code: `lessons/01_random_walk.gd`

## The idea in one sentence

A digger starts in solid rock and stumbles randomly. Every cell it touches becomes floor.

## Analogy for students

A person walks through fresh snow without looking where they go. After a while their footprints form a
messy, connected blob. Everywhere they stepped is reachable, because they walked there!

## Step by step

1. Fill the whole map with `WALL`.
2. Put the walker in the centre. Make that cell `FLOOR`.
3. Repeat:
   1. Pick a random direction: up, right, down or left.
   2. Move one cell. If that would leave the map (or touch the outer border), don't move.
   3. If the new cell is `WALL`, make it `FLOOR` and count it.
4. Stop when `floor_count >= width * height * fill%`.

## Pseudocode

```
grid = all WALL
pos = centre
grid[pos] = FLOOR
carved = 1
while carved < target:
    dir = random_choice(UP, RIGHT, DOWN, LEFT)
    next = pos + dir
    if next is inside the border:
        pos = next
        if grid[pos] == WALL:
            grid[pos] = FLOOR
            carved += 1
```

## Why it is always connected

The walker never teleports. Each new floor cell is next to the previous one. So all floor
is one connected region. **No flood fill or repair is needed.** That's a big advantage over lesson 2.

## Parameters to explore (in the app)

| Slider | Try | What happens |
|---|---|---|
| Target floor % | 10 → 70 | Small cave vs. almost open field |
| Number of walkers | 1 → 6 | Several walkers from the centre give a wider, rounder cave |
| Keep-direction chance % | 0 → 80 | High = long straight tunnels (a "corridor walker") |
| Map size | big + low fill | Long time to finish, see below |

## Discussion: it gets slow

Watch the counter: "Move 4644, floor 960". About 80% of moves walk over floor that's already dug. The
walker wastes time in its own cave. Ideas students can suggest:
- Several walkers (spread the work).
- Make the walker prefer directions it hasn't been to.
- Teleport the walker to a random *floor* cell sometimes (still connected!).

## Variations used in real games

- **Corridor walker**: keep direction with high probability, place a room when it turns.
- **Multiple walkers that spawn and die**: e.g. each step a walker has a 5% chance to split in two.
- **Walk + cellular automata smoothing**: walk for the shape, then 1–2 passes of lesson 2 to round the edges.

## Strengths / weaknesses

| + | − |
|---|---|
| ~10 lines of code | Little control over the final shape |
| Always connected | Blobby, no real "rooms" |
| Easy to explain | Slows down as fill % grows |

## Exercises

1. **Paper + dice:** 1 = up, 2 = right, 3 = down, 4 = left, 5–6 = roll again. 30 rolls on a 10×10 grid.
2. Find a seed where the cave looks like an animal. Share the seed with the class.
3. **Code:** make the walker carve a 3×3 brush instead of 1 cell. (Hint: loop dx, dy in -1..1.)
4. **Code:** stop after N *moves* instead of a floor %. Which version gives more consistent maps?
5. **Code:** when a walker turns, with 10% chance carve a 5×5 room there.
