class_name PatternDrift
extends TextureRect
## A tiled background pattern that drifts slowly, one whole drawn pixel at a time. The node must be
## bigger than what it covers by one tile on every side (it moves by at most one tile, then wraps).

## Stage pixels per second.
@export var drift := Vector2(-9, -6)
@export var grid := 3.0

var _rest := Vector2.ZERO
var _off := Vector2.ZERO


func _ready() -> void:
	_rest = position


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_off = (_off + drift * delta).posmodv(texture.get_size())
	position = _rest + (_off / grid).floor() * grid - texture.get_size()
