class_name IdleBob
extends Node
## Makes its parent Control bob gently up and down while it is shown (pick cards waiting to be
## chosen, Vampire Survivors style). The offset is snapped to the grid so the card stays on the pixel
## grid. Anything else that moves the parent (a container sorting, a hover tween) is taken as the new
## rest position, so it can sit on top of those. `hold` parks the card at rest (e.g. while hovered).

## Grid pixel size on the 1920x1080 stage.
@export var grid := 3.0
## Peak offset in grid pixels, and seconds per bob.
@export var amplitude := 2.0
@export var period := 2.4
## Phase step per sibling (radians), so neighbouring cards do not bob in step.
@export var phase_step := 1.9
## Park the parent at its rest position.
@export var hold := false

var _target: Control
var _base := 0.0
var _last := INF
var _t := 0.0


func _ready() -> void:
	_target = get_parent() as Control
	set_process(_target != null)


func _process(delta: float) -> void:
	if not _target.is_visible_in_tree():
		return
	_t += delta
	var y := _target.position.y
	if absf(y - _last) > 0.01:
		_base = y  # moved by someone else: that is the new rest position
	var off := 0.0
	if not hold:
		var ph := _target.get_index() * phase_step
		off = snappedf(sin(_t * TAU / period + ph) * amplitude * grid, grid)
	_target.position.y = _base + off
	_last = _target.position.y
