@tool
class_name Chef
extends Node3D
## A chef on the stage. Character models are child nodes named by character id ("apis", "tony"):
## GLB instances with an AnimationPlayer holding the clips from ANIMATION_DESIGN.md
## (idle, chop, busy, victory, lose). `character` picks the one that shows; with no matching
## model the Placeholder (capsule body + oversized head + hat, GDD §7.1) shows instead.

## Id of the child model to show (EnemyDef.id for rivals). Unknown id → Placeholder.
@export var character := "":
	set(value):
		character = value
		_apply_character()

## Placeholder body color (only used while no model is shown).
@export var body_color := Color("#2f6f8f"):
	set(value):
		body_color = value
		_apply_color()

@export_group("Outline")
## Ink outline around the character model (inverted hull), so the chef separates from the stage.
@export var outline_enabled := true:
	set(value):
		outline_enabled = value
		_apply_outline()
@export var outline_color := Color("#3b2414"):
	set(value):
		outline_color = value
		_apply_outline()
## Outline width in pixels of the rendered viewport.
@export_range(0.0, 8.0, 0.1) var outline_thickness := 1.5:
	set(value):
		outline_thickness = value
		_apply_outline()

const OUTLINE_SHADER := preload("res://assets/shaders/outline_hull.gdshader")
var _outline_mat: ShaderMaterial

@export_group("Recolor")
## Swap one color of the model's texture (the player's apron brown → teal), see chef_recolor.gdshader.
@export var recolor_enabled := false:
	set(value):
		recolor_enabled = value
		_apply_recolor()
## Texture color to replace (sampled from the base color map).
@export var recolor_from := Color("#a05d30"):
	set(value):
		recolor_from = value
		_apply_recolor()
@export var recolor_to := Color("#2f6f7a"):
	set(value):
		recolor_to = value
		_apply_recolor()
## RGB distance swapped fully, then faded out over `recolor_softness`.
@export_range(0.0, 1.0, 0.005) var recolor_tolerance := 0.12:
	set(value):
		recolor_tolerance = value
		_apply_recolor()
@export_range(0.001, 0.5, 0.005) var recolor_softness := 0.08:
	set(value):
		recolor_softness = value
		_apply_recolor()

const RECOLOR_SHADER := preload("res://assets/shaders/chef_recolor.gdshader")

@export_group("Animation")
## Cross-fade between clips, in seconds.
@export_range(0.0, 1.0, 0.01) var blend_time := 0.15
## Looping clip the chef returns to after a one-shot.
@export var idle_clip := "idle"

var _anim: AnimationPlayer
## Bumped by every play request, so an older one-shot does not send the chef back to idle.
var _token := 0
## victory / lose: the duel is over, nothing else may play until reset().
var _final := false


func _ready() -> void:
	_apply_color()
	_apply_character()
	_apply_outline()
	_apply_recolor()


func has_model() -> bool:
	return _anim != null


## Animation speed multiplier. A cutscene sets 1 / Engine.time_scale so this chef keeps moving at
## real speed while the rest of the world is frozen.
func set_anim_speed(k: float) -> void:
	if _anim:
		_anim.speed_scale = k


## Clip playing now ("" without a model).
func current_clip() -> String:
	return _anim.current_animation if _anim else ""


## Back to idle (new duel).
func reset() -> void:
	_final = false
	_token += 1
	_play(idle_clip)


## Play `clip` once (one full cycle, or `seconds` if given), then return to idle.
func perform(clip: String, seconds := -1.0) -> void:
	if _anim == null or _final or not _anim.has_animation(clip):
		return
	_token += 1
	var token := _token
	_play(clip)
	var length := seconds if seconds > 0.0 else _anim.get_animation(clip).length
	await get_tree().create_timer(length).timeout
	if token == _token and not _final:
		_play(idle_clip)


## End-of-duel clip (victory / lose). It holds its last frame until reset().
func finish(clip: String) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_final = true
	_token += 1
	_play(clip)


func _play(clip: String) -> void:
	if _anim and _anim.has_animation(clip):
		_anim.play(clip, blend_time)


func _apply_character() -> void:
	if not is_node_ready():
		return
	_anim = null
	for child in get_children():
		var players := child.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty():
			continue
		var on := String(child.name) == character
		child.visible = on
		if on:
			_anim = players[0]
	var placeholder := get_node_or_null("Placeholder") as Node3D
	if placeholder:
		placeholder.visible = _anim == null
	if _anim and not Engine.is_editor_hint():
		reset()


## Overlay the hull outline on every mesh of the character models (not the Placeholder).
func _apply_outline() -> void:
	if not is_node_ready():
		return
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.set_shader_parameter("color", outline_color)
	_outline_mat.set_shader_parameter("thickness_px", outline_thickness)
	for child in get_children():
		if child.name == "Placeholder":
			continue
		for mi in child.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = _outline_mat if outline_enabled else null


## Swap the textured materials of the character models for the recolor shader (or back).
func _apply_recolor() -> void:
	if not is_node_ready():
		return
	for child in get_children():
		if child.name == "Placeholder":
			continue
		for node in child.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
				if base == null or base.albedo_texture == null or not recolor_enabled:
					mi.set_surface_override_material(i, null)
					continue
				var mat := mi.get_surface_override_material(i) as ShaderMaterial
				if mat == null:
					mat = ShaderMaterial.new()
					mat.shader = RECOLOR_SHADER
					mi.set_surface_override_material(i, mat)
				mat.set_shader_parameter("albedo_tex", base.albedo_texture)
				mat.set_shader_parameter("albedo_tint", base.albedo_color)
				mat.set_shader_parameter("from_color", recolor_from)
				mat.set_shader_parameter("to_color", recolor_to)
				mat.set_shader_parameter("tolerance", recolor_tolerance)
				mat.set_shader_parameter("softness", recolor_softness)


func _apply_color() -> void:
	var body := get_node_or_null("Placeholder/Body") as MeshInstance3D
	if body == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color
	body.material_override = mat
