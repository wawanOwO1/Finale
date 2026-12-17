class_name Pop
## Windows that open over a screen (Almanac, menu, result box, tips) pop in and shrink away (GDD §7).

const IN := 0.2
const OUT := 0.12


## Grows `box` from 85% with a small bounce while it (and `dim`) fades in.
static func open(box: Control, dim: CanvasItem = null) -> Tween:
	var tw := _tween(box)
	box.show()
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2.ONE * 0.85
	box.modulate.a = 0.0
	tw.tween_property(box, "scale", Vector2.ONE, IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, IN * 0.6)
	if dim:
		dim.show()
		dim.modulate.a = 0.0
		tw.tween_property(dim, "modulate:a", 1.0, IN)
	return tw


## Shrinks and hides them. Await the tween's `finished` for what comes after.
static func close(box: Control, dim: CanvasItem = null) -> Tween:
	var tw := _tween(box)
	box.pivot_offset = box.size / 2.0
	tw.tween_property(box, "scale", Vector2.ONE * 0.85, OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(box, "modulate:a", 0.0, OUT)
	if dim:
		tw.tween_property(dim, "modulate:a", 0.0, OUT)
	tw.chain().tween_callback(func() -> void:
		box.hide()
		box.scale = Vector2.ONE
		if dim:
			dim.hide())
	return tw


## One tween per window: opening stops a close that is still running.
static func _tween(box: Control) -> Tween:
	var old: Tween = box.get_meta("pop_tween") if box.has_meta("pop_tween") else null
	if old and old.is_valid():
		old.kill()
	var tw := box.create_tween().set_parallel().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	box.set_meta("pop_tween", tw)
	return tw
