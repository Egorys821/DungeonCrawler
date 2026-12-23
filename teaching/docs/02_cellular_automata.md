# Lesson 2: Cellular Automata Caves

Code: `lessons/02_cellular_automata.gd`

## The idea in one sentence

Start with random noise, then let every cell "vote" with its neighbours a few times. The noise turns into smooth caves.

## Analogy

A crowd of people, each wearing a black or white shirt. Every minute, each person looks at the 8 people
around them and changes to the majority colour. After a few minutes you see big black and white groups, not salt-and-pepper.

## Step by step

1. **Random fill:** each cell is `WALL` with probability `fill%` (≈45%). Border cells are always `WALL`.
2. **Smoothing pass:** for every cell count wall neighbours `n` (8 neighbours, outside the map counts as wall):
   - if the cell is a wall: it stays a wall when `n >= 4` (else it becomes floor)
   - if the cell is floor: it becomes a wall when `n >= 5`
3. Repeat step 2 four or five times.
4. **Flood fill** every separate floor region and give it an ID (colours in the app).
5. Keep the largest region and fill the others with rock (or connect them with tunnels).

## Pseudocode

```
for each cell: grid[c] = WALL if random() < 0.45 or c on border else FLOOR

repeat PASSES times:
    new_grid = copy(grid)
    for each cell c:
        n = number of WALL among the 8 neighbours of c in grid   # read OLD
        if grid[c] == WALL: new_grid[c] = WALL if n >= 4 else FLOOR
        else:               new_grid[c] = WALL if n >= 5 else FLOOR
    grid = new_grid                                             # swap

regions = flood_fill_all(grid)
keep largest, others → WALL
```

## The key lesson: double buffering

The rule must read the **old** grid and write a **new** grid. If you update in place, cells you already
changed affect cells you haven't processed yet. The result smears towards the bottom-right and depends on
the scan order.

In the app, the yellow scanline shows this: rows above it show the **new** values, but the algorithm
still reads the **old** values for its counting. Only after the pass is the old grid replaced.

**Class experiment:** change `next_cells[i] = ...` to `cells[i] = ...` in the code and compare. The caves smear in one direction.

## Flood fill (paint bucket)

```
flood_fill(start, id):
    queue = [start]; mark start
    while queue not empty:
        c = queue.pop_front()
        for each 4-neighbour nb of c:
            if nb is FLOOR and not marked: mark nb with id; queue.push(nb)
```

This is **BFS (breadth-first search)**. The same code returns in lesson 6 (room growth) and lesson 8 (distance maps).

## Parameters

| Slider | Effect |
|---|---|
| Initial wall chance | < 40%: open caverns. > 52%: tiny isolated pockets |
| Smoothing passes | 0 = raw noise, 1–2 = rough, 4–6 = smooth. More barely changes anything (it converges) |
| Survive / birth numbers | 4/5 is the classic rule. Try 3/5 (more open) or 5/5 (more walls) |
| Remove unreachable caves | Off: see all regions. On: playable single cave |

## Strengths / weaknesses

| + | − |
|---|---|
| Very natural, organic caves | Not guaranteed connected → needs flood fill |
| Fast, simple rule | Hard to control where things are |
| Easy to combine (smooth any other map) | Pure CA has no rooms or corridors |

## Exercises

1. **Paper:** a 6×6 grid with a few walls. Do one smoothing pass by hand using a second sheet (double buffering!).
2. Find settings where the largest region is less than 30% of the map. Why does that happen?
3. **Code:** instead of deleting small regions, connect each one to the largest with a straight tunnel.
4. **Code:** use lesson 2 smoothing on the *output* of lesson 1 (random walk). One pass, birth 5, survive 4.
5. Research: what is Conway's Game of Life rule (B3/S23)? How is it different from our cave rule?
