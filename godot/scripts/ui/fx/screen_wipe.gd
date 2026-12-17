class_name ScreenWipe
extends CanvasLayer
## The change between two screens (GDD §7): the next screen's tablecloth is laid over the old one square by
## square, the screens swap under it, then the squares shrink away. A node in main.tscn, above the town and
## the duel, below the tips. `cross()` is fire and forget; clicks are blocked only until the swap.

signal covered
signal finished

## Seconds to lay the cloth and to take it away.
@export_range(0.05, 1.0, 0.01) var close_time := 0.2
@export_range(0.05, 1.0, 0.01) var open_time := 0.28

enum { IDLE, CLOSING, OPENING }

var _phase := IDLE
var _next: Callable
var _tw: Tween


func _ready() -> void:
	hide()


## Screens are about to swap (or the squares are still there).
func busy() -> bool:
	return _phase != IDLE


func closing() -> bool:
	return _phase == CLOSING


## Fully covered at once (the game's first frame); the next cross() only opens.
func cover_now(color: Color) -> void:
	_color(color)
	_set_cover(1.0)
	_set_reveal(0.0)
	_phase = CLOSING
	show()


## Cover the screen in `color`, call `swap`, uncover. `back` runs the squares the other way. A second call
## while the first is still closing takes its place.
func cross(swap: Callable, color: Color, back := false) -> void:
	_next = swap
	var mat := _mat()
	if _phase == CLOSING:
		_color(color)
		if _tw == null or not _tw.is_valid():
			_swap()  # already covered (cover_now)
		return
	_kill()
	_tw = create_tween().set_ignore_time_scale()
	if _phase == OPENING:
		# Still opening: the squares grow back over the screen.
		_tw.tween_method(_set_reveal, mat.get_shader_parameter("reveal"), 0.0, close_time)
		_color(color)
	else:
		_color(color)
		mat.set_shader_parameter("from_right", 1.0 if back else 0.0)
		_set_reveal(0.0)
		_set_cover(0.0)
		_tw.tween_method(_set_cover, 0.0, 1.0, close_time)
	_phase = CLOSING
	%Cloth.mouse_filter = Control.MOUSE_FILTER_STOP
	show()
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.sfx("card_draw", -5.0, 0.7)
	_tw.tween_callback(_swap)


func _swap() -> void:
	_kill()
	_set_cover(1.0)
	_set_reveal(0.0)
	_phase = OPENING
	var swap := _next
	_next = Callable()
	if swap.is_valid():
		swap.call()
	covered.emit()
	if not is_inside_tree():
		return  # the swap was a fresh start (main menu)
	# The first frames of a new screen can be long: the squares start to go once it is drawn.
	for i in 2:
		await get_tree().process_frame
	if _phase != OPENING:
		return
	%Cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tw = create_tween().set_ignore_time_scale()
	_tw.tween_method(_set_reveal, 0.0, 1.0, open_time)
	_tw.tween_callback(_done)


func _done() -> void:
	_phase = IDLE
	hide()
	finished.emit()


func _kill() -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = null


func _mat() -> ShaderMaterial:
	return %Cloth.material


func _color(c: Color) -> void:
	_mat().set_shader_parameter("base", c)


func _set_cover(v: float) -> void:
	_mat().set_shader_parameter("cover", v)


func _set_reveal(v: float) -> void:
	_mat().set_shader_parameter("reveal", v)
