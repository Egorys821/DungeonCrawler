using Godot;
using Godot.Collections;
using System;

public partial class Room : Node2D
{
	[Export]
	public Array<RoomLayoutResource> RoomLayouts { get; set; } = [];

	public override void _Ready()
	{
	}

	// Called every frame. 'delta' is the elapsed time since the previous frame.
	public override void _Process(double delta)
	{
	}
	public void GenerateRoomWith(RoomLayoutResource roomLayout)
	{
		// Add solid walls.
		
		// Add breakable.

		// Spawn enemy.



	}
}
