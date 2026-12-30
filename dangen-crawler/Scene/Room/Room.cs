using Godot;
using Godot.Collections;
using System;

namespace DangenCrawler.Scene;
public partial class Room : Node2D
{
	[Export] public Array<RoomLayoutResource> RoomLayouts { get; set; } = [];

	[Export] RoomLayoutResource RoomLayout { get; set; }

	#region Neighboring rooms
	[Export] Room LeftRoom;
	[Export] Room RightRoom;
	[Export] Room TopRoom;
	[Export] Room BottomRoom;
	#endregion
	[Export] public Node Enemies{get; set;}


	public RoomType Type{ get; init; }
	
	//Decides when to stop enemy spawn and open doors
	public bool IsCleared { get; private set; }

	//Id for ex. identifying a room on map
	public int RoomId{get; init;}
	//Used when generating a room(objects within1)
	private int RoomGenSeed{get; init;}


	public override void _Ready()
	{
		// Add solid walls.
		
		// Add breakable.

		// Spawn enemy.
	}

	// Called every frame. 'delta' is the elapsed time since the previous frame.
	public override void _Process(double delta)
	{
	}
}
