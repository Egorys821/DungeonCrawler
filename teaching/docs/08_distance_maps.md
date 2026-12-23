# Lesson 8: Distance Maps & Gameplay Placement

Code: `lessons/08_distance_maps.gd`

## The idea in one sentence

Flood a "distance from start" number into every floor cell, then use those numbers to place the exit, the main path, enemies and treasure fairly.

## Why this lesson matters

Lessons 1–7 produce **shapes**. A shape becomes a **level** when you decide where the player starts,
where they must go, and what they meet on the way. Distance maps (also called *Dijkstra maps* in roguelike
communities) are the most useful tool for that.

## Step by step

1. Make a layout (here: random walk with 3 walkers, built instantly).
2. **Start** = a random floor cell. `dist[start] = 0`.
3. **BFS wave**: the frontier = cells at distance `d`. Their unvisited floor neighbours get `d + 1` and form the next frontier.
   Each step in the app = one ring of the wave.
4. **Exit** = the cell with the highest distance → the player must cross the level.
5. **Critical path**: from the exit, repeatedly step to any neighbour with `dist − 1`. You arrive at the start along a shortest path.
6. **Enemies** (rejection sampling / simple Poisson-disk):
   - shuffle all floor cells
   - reject cells closer than `safe radius` (walking distance) to the start
   - reject cells within `spacing` of an already placed enemy
   - accept until the enemy count is reached
7. **Treasure**: a second BFS started from **all path cells at once** (multi-source BFS) gives "distance from
   the main route". Put treasure where that value is highest. Players are rewarded for exploring side areas.

## Pseudocode: BFS distance map

```
dist[all] = -1
dist[start] = 0
frontier = [start]
while frontier:
    next = []
    for c in frontier:
        for nb in neighbours4(c):
            if nb is FLOOR and dist[nb] == -1:
                dist[nb] = dist[c] + 1
                next.append(nb)
    frontier = next
```

If all moves cost 1, BFS is the same as Dijkstra's algorithm. With different costs (mud = 3, road = 1),
use Dijkstra with a priority queue.

## What else distance maps can do

- **Connectivity check**: any floor cell with `dist == -1` is unreachable.
- **Difficulty curve**: enemy strength = `lerp(easy, hard, dist / max_dist)`.
- **Simple enemy AI**: an enemy moves to the neighbour with the lower distance-to-player → it chases the player around walls.
- **Fleeing AI**: multiply the map by −1.2 and walk downhill → it runs away smartly.
- **Key & lock**: put the key on a cell with big distance-from-path, the locked door on the path.

## Room-level version (for DungeonCrawler)

The same BFS works on the room graph from lesson 6. `dist` in that lesson is exactly this distance map,
counted in rooms. Use it to pick enemy count per room: `enemies = 2 + dist`.

## Parameters

| Slider | Effect |
|---|---|
| Cave floor % | Bigger cave → longer path |
| Safe radius | No enemies within N steps of the start |
| Enemy spacing | Larger → fewer enemies fit |
| Treasure count | Placed far from the main path, at least 8 cells apart |

## Exercises

1. **Paper:** draw a small maze, write distances in each square starting from 0. Mark the farthest square.
2. In the app, hover cells next to a wall: why can two neighbouring cells have very different distances?
3. **Code:** colour cells by `dist % 10` to see "contour lines".
4. **Code:** make enemy strength grow with distance (draw bigger triangles further away).
5. **Code:** implement the chase AI: a red dot that moves each step to the neighbour with the lowest distance to the start.
