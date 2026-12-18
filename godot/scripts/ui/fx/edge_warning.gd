class_name EdgeWarning
extends ColorRect
## Red glow that pulses around the screen's edges while `active` (DuelUI: the Counter is On Fire).
## Fades in and out; the pulse loops until it is switched off.

## Strongest and weakest glow of one pulse.
@export_range(0.0, 1.0) var peak := 0.75
@export_range(0.0, 1.0) var low := 0.2
## Seconds per pulse (in and out).
@export var pulse_time := 0.9
## Seconds to fade in or out when switched.
@export var fade := 0.25

var active := false

var _env := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	_env = move_toward(_env, 1.0 if active else 0.0, delta / maxf(fade, 0.01))
	visible = _env > 0.0
	if not visible:
		_t = 0.0
		return
	_t += delta
	# Starts at the peak, so the warning lands at full strength.
	var pulse := lerpf(low, peak, 0.5 + 0.5 * cos(_t * TAU / maxf(pulse_time, 0.05)))
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("alpha", pulse * _env)
	mat.set_shader_parameter("size", size)
