# Lesson 7: Wave Function Collapse (Tiled Model)

Code: `lessons/07_wave_function_collapse.gd`

## The idea in one sentence

Every cell starts as "could be any tile". Repeatedly fix the most constrained cell to one tile, and remove impossible options from its neighbours, until everything fits together.

The name comes from quantum physics (a "superposition" that "collapses" when observed), but the algorithm
is really **constraint solving**, like Sudoku. It was made popular by Maxim Gumin in 2016.

## The tiles

We use 16 path tiles. For each side (N, E, S, W) a tile says **path** (1) or **grass** (0). We store this as
bits: `N = 1, E = 2, S = 4, W = 8`. Tile `5` = N + S = a vertical straight; tile `15` = a crossing; tile `0` = grass.

**Adjacency rule:** tile A can be to the left of tile B if `A.east == B.west`. Same for every direction.
We precompute `compat[tile][dir]` = the set (bitmask) of tiles allowed on that side.

## Step by step

1. **Initialise:** every cell's *domain* = all allowed tiles. (Border rule: on the top row, remove tiles with a path going N, etc.)
2. **Observe:** find the uncollapsed cell with the **fewest options** (lowest entropy). Break ties randomly.
3. **Collapse:** choose one of its tiles at random, **weighted** (grass is common, crossings rare).
4. **Propagate:** put the cell on a stack. While the stack isn't empty:
   - pop cell `c`; for each neighbour `n` in direction `d`:
   - `allowed` = union of `compat[t][d]` for every tile `t` still possible in `c`
   - `n.domain &= allowed`. If it changed, push `n` (its neighbours may need updating too: the ripple).
   - If `n.domain` becomes empty → **contradiction**.
5. Repeat from 2 until every cell has exactly 1 tile. On contradiction, restart (or backtrack).

## Pseudocode

```
domain[all] = ALL_TILES
while some cell has > 1 option:
    c = argmin(count(domain[c]) for uncollapsed c)       # observe
    domain[c] = { weighted_random(domain[c]) }           # collapse
    stack = [c]
    while stack:                                         # propagate
        a = stack.pop()
        for (b, dir) in neighbours(a):
            allowed = OR of compat[t][dir] for t in domain[a]
            new = domain[b] AND allowed
            if new != domain[b]:
                if new is empty: CONTRADICTION → restart
                domain[b] = new; stack.push(b)
```

## Why "lowest entropy first"?

Like Sudoku: fill the square with only one or two candidates first. Choosing a cell with many options
early is a "free" choice. Choosing a constrained cell late makes contradictions less likely.
(Full WFC uses *Shannon entropy* with the tile weights. Counting options is the simple version.)

## Contradictions

Turn **off** "Allow dead-end tiles" and keep **Closed border** on. Now a cell can end up needing exactly
one path side (a dead end), which no tile has → 0 options → contradiction (red). Our fix: restart.
Better fixes: **backtracking** (undo the last choices) or generating in small chunks.

## How is this different from lessons 1–6?

Those are *constructive*: they build directly. WFC *searches* for a solution that satisfies local rules.
You get **strong control over local patterns** (every edge matches), and less control over the big
structure (no guarantee of connectivity!).

## Using WFC for dungeons

- Tiles = wall pieces (corner, straight, T) → automatic wall art that always matches.
- Tiles = whole rooms with **door sockets** on each side → a room-grid floor where doors line up (compare lesson 6).
- The *overlapping model* (the original WFC) learns the rules from an example image instead of hand-written sockets.

## Exercises

1. **Paper:** a 3×3 grid with 4 tile cards (grass, horizontal, vertical, crossing). Run WFC by hand.
2. In the app, set the grass weight to 0.2 and to 10. What happens to path density?
3. Why can a fully solved map still have path pieces that aren't connected to each other?
4. **Code:** add a third edge type: water. Tiles: water, grass, shore pieces.
5. **Code:** pre-collapse one cell (e.g. force a crossing in the centre) before the loop. That's how you "author" a fixed spot.

## Reference

- Original WFC repository by Maxim Gumin: https://github.com/mxgmn/WaveFunctionCollapse
