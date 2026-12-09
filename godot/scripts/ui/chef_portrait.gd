@tool
class_name ChefPortrait
extends Control
## A chef as the approved canvas chibi (ChibiArt, art/canvas/characters.html), drawn at a whole
## number of screen pixels per chibi pixel with nearest filtering, feet on the bottom edge, centred.
## Instance scenes/ui/chef_portrait.tscn and call show_look().

## Largest screen pixels per chibi pixel; the portrait picks the biggest whole scale up to this
## that fits its box (12 = the canvas VS screens: k 4 on the 640 grid at 1080p).
@export_range(1, 16) var pixel_size := 12:
	set(v):
		pixel_size = v
		queue_redraw()

## Draw the whole chibi texture at exactly pixel_size from the top-left (ChibiArt.FEET marks the
## feet), for scenes that place the chef by its feet like the canvas drawChibi().
@export var whole := false:
	set(v):
		whole = v
		queue_redraw()

var look: Dictionary
var framing := "full"
var _tex: Texture2D
var _region := Rect2()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)


## Draw this look: "full" body or "bust" (head and shoulders). `_mirror` is kept for the old
## API: the chibis face the front, their flip only moves the tool hand (as on the canvas).
func show_look(look_: Dictionary, framing_ := "full", _mirror := false) -> void:
	look = look_
	framing = framing_
	_tex = ChibiArt.texture(look) if not look.is_empty() else null
	_region = ChibiArt.frame(look, framing) if _tex else Rect2()
	queue_redraw()


func _draw() -> void:
	if _tex == null or _region.size.x <= 0:
		return
	if whole:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, _tex.get_size() * pixel_size), false)
		return
	var s := clampi(floori(minf(size.x / _region.size.x, size.y / _region.size.y)), 1, pixel_size)
	var w := _region.size * s
	var pos := Vector2(floorf((size.x - w.x) / 2.0), size.y - w.y)
	draw_texture_rect_region(_tex, Rect2(pos, w), _region)
