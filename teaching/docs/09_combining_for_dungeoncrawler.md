# Lesson 9: Putting It Together (and a plan for DungeonCrawler)

## Real generators are hybrids

Almost no shipped game uses one algorithm alone. Typical combinations:

| Combination | Result |
|---|---|
| Random walk (1) + 1–2 CA passes (2) | Organic caves without "noise specks" |
| BSP (3) or Room scatter (4) for rooms + random walk corridors (1) | Structured rooms, natural tunnels |
| Noise (5) as a mask over a BSP map | Collapsed areas, water, lava pools |
| Room grid (6) + hand-made room layouts | Roguelite floors (the DungeonCrawler design) |
| Any layout + distance maps (8) | Start, exit, enemies, loot placed with rules |
| WFC (7) inside each room | Decorations / walls that always match |
| Generate → **validate** → retry | Quality guarantee for any of the above |

A good mental model is a **pipeline**:

```
1. MACRO   which rooms exist and how they connect     (lesson 6, 3, 4: a graph)
2. MICRO   what is inside each room                     (hand-made layouts, CA, WFC, noise)
3. CONTENT where enemies, items, keys, boss go          (lesson 8: distance maps)
4. CHECK   is it connected, fair, not too long/short?   (flood fill, BFS, retry)
```

## A plan for DungeonCrawler

README: *"Floor with rooms. Rooms are random generated. Enemies spawn on entering the room. Doors are closed."*

The existing code already has the right data types:

- `RoomType` (Fight, Treasure, Shop, Boss, Lore, Starting)
- `RoomLayoutResource` (SolidObjects, BreakableObjects, Doors, enemy & item spawn positions)
- `DoorResource` (Position, Orientation) and `DoorOrientation` (Left, Right, Top, Bottom)

### Step 1: floor plan (lesson 6)

Port `lessons/06_room_grid_floor.gd` to C#. Output: for each grid cell, a `RoomType` and the list of door orientations.

```csharp
// Sketch only: not part of the game yet.
using Godot;
using System.Collections.Generic;
using DangenCrawler.Scene;
using DangenCrawler.Resources.RoomLayout;

public class FloorPlan
{
    public Dictionary<Vector2I, RoomType> Rooms = new();
    public Dictionary<Vector2I, Vector2I> Parent = new();
    public Dictionary<Vector2I, int> Distance = new();

    public List<DoorOrientation> DoorsOf(Vector2I c)
    {
        var doors = new List<DoorOrientation>();
        if (Connected(c, c + Vector2I.Up))    doors.Add(DoorOrientation.Top);
        if (Connected(c, c + Vector2I.Down))  doors.Add(DoorOrientation.Bottom);
        if (Connected(c, c + Vector2I.Left))  doors.Add(DoorOrientation.Left);
        if (Connected(c, c + Vector2I.Right)) doors.Add(DoorOrientation.Right);
        return doors;
    }

    bool Connected(Vector2I a, Vector2I b) =>
        (Parent.TryGetValue(a, out var pa) && pa == b) || (Parent.TryGetValue(b, out var pb) && pb == a);
}

public static class FloorGenerator
{
    static readonly Vector2I[] Dirs = { Vector2I.Up, Vector2I.Right, Vector2I.Down, Vector2I.Left };

    public static FloorPlan Generate(ulong seed, int width = 9, int height = 8, int target = 13)
    {
        var rng = new RandomNumberGenerator { Seed = seed };
        while (true)
        {
            var plan = new FloorPlan();
            var start = new Vector2I(width / 2, height / 2);
            plan.Rooms[start] = RoomType.Starting;
            plan.Distance[start] = 0;
            var queue = new Queue<Vector2I>();
            queue.Enqueue(start);
            var deadEnds = new List<Vector2I>();

            while (queue.Count > 0)
            {
                var cur = queue.Dequeue();
                int added = 0;
                foreach (var d in Dirs)          // (shuffle with rng for more variety)
                {
                    var nb = cur + d;
                    if (nb.X < 0 || nb.Y < 0 || nb.X >= width || nb.Y >= height) continue;
                    if (plan.Rooms.ContainsKey(nb) || plan.Rooms.Count >= target) continue;
                    if (CountNeighbours(plan, nb) > 1 || rng.Randf() < 0.5f) continue;
                    plan.Rooms[nb] = RoomType.Fight;
                    plan.Parent[nb] = cur;
                    plan.Distance[nb] = plan.Distance[cur] + 1;
                    queue.Enqueue(nb);
                    added++;
                }
                if (added == 0 && cur != start) deadEnds.Add(cur);
            }

            if (plan.Rooms.Count < target || deadEnds.Count < 3) continue;   // retry
            deadEnds.Sort((a, b) => plan.Distance[b].CompareTo(plan.Distance[a]));
            plan.Rooms[deadEnds[0]] = RoomType.Boss;
            plan.Rooms[deadEnds[1]] = RoomType.Treasure;
            plan.Rooms[deadEnds[2]] = RoomType.Shop;
            return plan;
        }
    }

    static int CountNeighbours(FloorPlan p, Vector2I c)
    {
        int n = 0;
        foreach (var d in Dirs) if (p.Rooms.ContainsKey(c + d)) n++;
        return n;
    }
}
```

### Step 2: pick a layout per room

For each room in the plan, pick a `RoomLayoutResource` from `Room.RoomLayouts` whose `RoomType` matches.
Doors: either keep all 4 door spots in every layout and only **open** the ones listed by `DoorsOf()`, or
filter layouts whose `Doors` match exactly. (The first is much less work for the designer.)

Then call `Room.GenerateRoomWith(layout)`.

### Step 3: content per room (lesson 8 ideas)

- Enemy count / difficulty from `plan.Distance[cell]` (further = harder).
- Spawn enemies from `enemySpawnPosition`, but only use some of them, chosen with the floor's seeded `rng`.
- Breakables: optionally add extra ones with a noise threshold (lesson 5) so the same layout looks different.

### Step 4: validate

- Boss distance ≥ 3 from start.
- Treasure and Shop not adjacent to each other (optional).
- Same seed → same floor (store the seed for bug reports and "daily runs").

## Final project ideas for students

1. **Hybrid cave**: random walk + CA smoothing + distance-map exit. Present the seed they like most.
2. **Dungeon with keys**: BSP dungeon; put a locked door on the critical path and the key in the room farthest from the path.
3. **WFC rooms**: make tiles that are whole rooms with door sockets and generate a floor with WFC. Compare with lesson 6.
4. **Port one lesson to C#** inside a fresh Godot project and render it with a `TileMapLayer`.
5. **Fairness study**: generate 100 floors with different seeds, record path length, and make a histogram. Which parameters make floors more consistent?
