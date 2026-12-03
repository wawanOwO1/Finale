class_name ChefPortrait
extends SubViewportContainer
## A ChefRig2D seen through a low-res SubViewport: the smooth 2D chef comes out pixelated like the
## rest of the game (ART_DIRECTION §2.4). Instance scenes/ui/chef_portrait.tscn and set `look`.

## Screen pixels per art pixel. 1 = smooth.
@export_range(1, 8) var pixel_size := 3:
	set(v):
		pixel_size = v
		stretch_shrink = v

@onready var rig: ChefRig2D = %Rig


func _ready() -> void:
	stretch_shrink = pixel_size


## Draw this look ("full" body or "bust"); `mirror` turns the chef to face left.
func show_look(look: Dictionary, framing := "full", mirror := false) -> void:
	if not is_node_ready():
		await ready
	rig.look = look
	rig.framing = framing
	rig.mirror = mirror
