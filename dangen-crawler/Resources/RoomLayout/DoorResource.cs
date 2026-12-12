using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace DangenCrawler.Resources.RoomLayout
{
    [GlobalClass]
    public partial class DoorResource : Resource
    {
        [Export] public Vector2I Position { get; set; }
        [Export] public DoorOrientation Orientation { get; set; }

        DoorResource() { }
    }
}
