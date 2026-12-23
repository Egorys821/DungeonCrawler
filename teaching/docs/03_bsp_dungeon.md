# Lesson 3: BSP Dungeon (Binary Space Partitioning)

Code: `lessons/03_bsp_dungeon.gd`

## The idea in one sentence

Cut the map in two, cut the pieces in two, and so on. Put one room in each final piece, then connect the pieces back together.

## Analogy

Cutting a sheet of paper: cut it in half, cut each half again... You get rectangles that never overlap.
Then you draw one room inside each rectangle.

## Step by step

1. The **root** is a rectangle covering the whole map.
2. **Split** (we use a queue, so the tree grows level by level):
   - If the rectangle is too small (both sides `< 2 × min_leaf`), it's a **leaf**. Stop.
   - Choose the direction: much wider than tall → vertical cut; much taller → horizontal; else random.
   - Cut at a random position, leaving at least `min_leaf` on each side.
   - The two pieces are the **children**. Put them in the queue.
3. **Rooms:** in each leaf, make a random rectangle that fits inside with `padding`.
4. **Connect, bottom-up:** for every node that was cut, take the rooms in its left subtree and its right
   subtree, pick the closest pair, and join them with an L-shaped corridor.

## Pseudocode

```
root = Node(rect = whole map)
queue = [root]
while queue:
    n = queue.pop_front()
    if n.rect too small: continue          # leaf
    (a, b) = split(n.rect)                 # random cut
    n.left, n.right = Node(a), Node(b)
    queue += [n.left, n.right]

for leaf in leaves: leaf.room = random_rect_inside(leaf.rect); carve(leaf.room)

for n in internal nodes, deepest first:
    ra, rb = closest_pair(rooms_in(n.left), rooms_in(n.right))
    carve_L_corridor(center(ra), center(rb))
```

## Why it works

- **No overlaps for free**: leaves never overlap, and each room is inside its leaf.
- **Always connected**: every cut is bridged by a corridor, so you can go from any leaf up the tree and
  back down to any other leaf. Students can prove this by induction: each subtree is connected, and the bridge joins two connected halves.
- **Even spread**: rooms fill the whole map. No big empty areas.

## Why "deepest first" works with a simple loop

Children are always added to the node list **after** their parent. So walking the list backwards visits
children before parents. That's a bottom-up (post-order-like) walk without recursion.

## L-shaped corridor

From A go horizontally to B's column, then vertically to B (or the other way round, chosen randomly).
Easy, and corridors never go diagonal.

## Parameters

| Slider | Effect |
|---|---|
| Min leaf size | Small → many small rooms; big → few large rooms |
| Min room size | Raises the lower bound of room size inside a leaf |
| Gap (padding) | Space between room and leaf border → thicker walls between rooms |
| Show partitions | Turn off to see the dungeon as a player would |

## Strengths / weaknesses

| + | − |
|---|---|
| Guaranteed connected, no overlap | Looks "grid-like", rooms aligned in rows |
| Easy to control room count/size | It's a tree → no loops (add extra corridors to fix) |
| Classic roguelike look | Corridors can overlap other rooms |

## Exercises

1. **Paper:** draw a 16×12 rectangle and do 3 levels of cuts by hand with a dice for the position. Draw the tree next to it.
2. In the app, set min leaf 6 and then 20. Count the rooms. What's the relation?
3. **Code:** add a `max_depth` parameter: stop splitting at that depth even if the rectangle is big.
4. **Code:** after connecting, add 2 random extra corridors between random rooms → loops.
5. **Code:** instead of an L corridor, use a "drunk" corridor (random walk from lesson 1 that is biased towards the target).
