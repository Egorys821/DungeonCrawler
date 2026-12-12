using Godot;
using System;
using Godot.Collections;
using DangenCrawler.Scene;
using DangenCrawler.Resources.RoomLayout;

[GlobalClass]
public partial class RoomLayoutResource : Resource
{
    [Export] public RoomType RoomType { get; set; } = RoomType.Fight;

    [ExportGroup("Blocks")]
    [Export] public Array<Vector2I> SolidObjects = [];
    [Export] public Array<Vector2I> BreakableObjects = [];
    [Export] public Array<DoorResource> Doors = [];
    [ExportGroup("")]

    [Export] public Array<Vector2I> enemySpawnPosition = [];

    [Export] public Array<Vector2I> ItemSpawnPosition = [];


    public RoomLayoutResource() { }
}
