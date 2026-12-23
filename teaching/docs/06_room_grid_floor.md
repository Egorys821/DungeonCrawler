# Lesson 6: Room-Grid Floor (Roguelite Floor Plan)

Code: `lessons/06_room_grid_floor.gd`. This is the lesson closest to **DungeonCrawler**.

## The idea in one sentence

A floor is a small grid of same-size room slots. Grow rooms outward from the start with a queue, then turn the farthest dead ends into the Boss, Treasure and Shop rooms.

This floor-plan style became popular through roguelites with single-screen rooms. Boris the Brave has a
detailed write-up of one well-known implementation (link at the end).

## Two levels of generation

1. **Floor plan** (this lesson): which grid slots have rooms, their types, their doors.
2. **Room content** (DungeonCrawler's `RoomLayoutResource`): walls, breakables, enemy spawns inside each room.

Keeping these separate is a strong design: designers hand-make room layouts, the generator makes the floor.

## Step by step

1. Empty grid (9×8). Put the **Starting** room in the middle and in a **queue**.
2. While the queue isn't empty: take the first room `cur`. For each of its 4 neighbours `nb`, **skip** if:
   - outside the grid, or already a room
   - we already have enough rooms
   - `nb` would touch **more than one** existing room (prevents 2×2 clumps and loops)
   - a random 50% check fails
   
   Otherwise create the room, remember `parent[nb] = cur`, `dist[nb] = dist[cur] + 1`, push `nb` to the queue.
3. If `cur` added no neighbours, it's a **dead end**.
4. **Validate**: enough rooms? enough dead ends for the special rooms? If not, **start again**.
5. Sort dead ends by distance. Farthest → **Boss**; next → **Treasure**, **Shop**, **Lore**.
6. **Doors**: each room has a door towards its parent (and the parent towards it).

## Pseudocode

```
loop:
    grid = empty; grid[start] = STARTING; queue = [start]; dist[start] = 0
    while queue:
        cur = queue.pop_front(); added = 0
        for nb in shuffled(neighbours(cur)):
            if invalid(nb) or count >= target or neighbours_count(nb) > 1 or random() < 0.5: continue
            grid[nb] = FIGHT; parent[nb] = cur; dist[nb] = dist[cur] + 1
            queue.push(nb); count += 1; added += 1
        if added == 0 and cur != start: dead_ends.append(cur)
    if count == target and dead_ends.size() >= 3: break   # valid
sort dead_ends by dist descending
boss, treasure, shop = dead_ends[0], dead_ends[1], dead_ends[2]
```

## Why the "only one neighbour" rule matters

Without it, rooms clump into blobs where every room touches 3–4 others. The floor feels like an open
field, not a dungeon. With the rule, the floor is a **tree** of corridors-of-rooms with clear branches and dead ends.

## Why use a queue (BFS) and not a random walk?

BFS grows **evenly in all directions**, like rings in water. So distance from the start increases as you go
outward, and the last dead ends found are the farthest ones, perfect for the boss.

## Mapping to DungeonCrawler

| This lesson | DungeonCrawler |
|---|---|
| `FIGHT, STARTING, BOSS, TREASURE, SHOP, LORE` | `RoomType` enum (`Scene/Room/RoomType.cs`) |
| `doors_of(cell)` → "Top", "Right", ... | `DoorOrientation` enum + `DoorResource` |
| one grid slot | one `Room` scene instance |
| room type + door set | choose a `RoomLayoutResource` with matching type and doors |

At the end of a run the lesson **prints the floor** to Godot's Output panel, e.g.
`Boss (5, 5) doors=Top`. A C# version would return something like
`Dictionary<Vector2I, (RoomType type, List<DoorOrientation> doors)>`. See
[09_combining_for_dungeoncrawler.md](09_combining_for_dungeoncrawler.md) for a full plan.

## Parameters

| Slider | Effect |
|---|---|
| Target room count | More rooms → more retries on small grids |
| Grow chance | Low → long thin branches, many retries; high → bushy, compact |
| Grid size | Small grids force compact floors |

## Exercises

1. **Paper:** a 7×7 grid, start in the middle, a coin for the 50% check. Grow 8 rooms by hand with a queue (write the queue down!).
2. Hover the Boss room. Is it always the farthest room? Why might the farthest *dead end* not be the farthest *room*?
3. **Code:** reject floors where the Boss is next to the start (distance < 3).
4. **Code:** add a **Secret** room: an empty slot that touches 3+ rooms (the rule we normally forbid!).
5. **Code:** make the number of rooms depend on the floor number: `target = 3 * floor + rng.randi_range(5, 6)`.

## Reference

- Boris the Brave, *Dungeon Generation in Binding of Isaac*: https://boristhebrave.com/2020/09/12/dungeon-generation-in-binding-of-isaac
