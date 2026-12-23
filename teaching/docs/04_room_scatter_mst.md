# Lesson 4: Room Scatter + Minimum Spanning Tree

Code: `lessons/04_room_scatter_mst.gd`

## The idea in one sentence

Throw random rooms on the map, keep the ones that don't overlap, then connect them with the shortest set of corridors that reaches every room, plus a few extras for loops.

## Part A: Scatter (rejection sampling)

1. Pick a random width, height and position.
2. Grow it by `spacing` and check if it intersects any accepted room.
3. Overlap → **reject** (red). Otherwise → **accept** (green), carve it.
4. Repeat `attempts` times.

"Generate randomly, throw away what breaks the rules" is called **rejection sampling**. It's one of the
most useful tricks in PCG (lesson 8 uses it again for enemies).

Watch the reject rate climb as the map fills: the first attempts almost always succeed, the last ones almost never.

## Part B: Graphs

- Each room = **node**. A possible corridor = **edge** with **weight** = distance between room centres.
- **Complete graph:** every room connected to every room = `n(n−1)/2` edges (19 rooms → 171 edges!). Way too many corridors.
- **Spanning tree:** a subset of edges that connects **all** nodes with **no loops**. It always has `n − 1` edges.
- **Minimum spanning tree (MST):** the spanning tree with the smallest total length. Shortest corridors, everything connected.

## Prim's algorithm (what the app animates)

```
in_tree = {room 0}
while in_tree has fewer than n rooms:
    best = shortest edge (a, b) with a in in_tree and b NOT in in_tree
    add edge best
    in_tree.add(b)
```

It's a **greedy** algorithm: always take the cheapest option that's allowed right now, and it still
finds the optimal tree. (Alternative: Kruskal's algorithm, which sorts all edges and adds them unless they make a loop.)

## Part C: Loops

A tree has exactly one path between any two rooms. For a player that means backtracking through dead ends.
Most good levels have some **loops** (cycles). So we look at the shortest edges that are not in the MST
and add each one with `loop chance %`.

## Part D: Carve

For each chosen edge, carve an L-shaped corridor between room centres (same as lesson 3).

## The "pro" version

Some games generate many rooms, push them apart with a little physics, pick the biggest as "main rooms",
build a **Delaunay triangulation** (a graph that connects only natural neighbours), take its MST, add back
~10–15% of the Delaunay edges, and carve corridors. Our version replaces Delaunay with the complete graph,
which works fine for under ~100 rooms and is much easier to teach.

## Parameters

| Slider | Effect |
|---|---|
| Placement attempts | More attempts → denser map (diminishing returns) |
| Min/max room size | Big rooms fill the map quickly → more rejections |
| Min gap | 0 = rooms can touch; larger = more wall between rooms |
| Extra loop chance | 0 = pure tree; 100 = many loops |

## Strengths / weaknesses

| + | − |
|---|---|
| Natural, irregular room layout | Can leave big empty areas |
| Teaches graphs, MST, greedy algorithms | Number of rooms isn't exact |
| Easy control of loops | Corridors may cut through other rooms |

## Exercises

1. **Paper:** draw 6 dots, measure distances with a ruler, run Prim by hand. Then run Kruskal. Same total?
2. In the app, set loops to 0 and count dead-end rooms. Then 50%. What changes for the player?
3. **Code:** make the first attempt always a big "hub" room in the centre.
4. **Code:** replace Prim with Kruskal (sort all edges by length, use a union-find or a simple "which group" array).
5. **Thinking:** why does Prim's greedy choice never produce a loop?
