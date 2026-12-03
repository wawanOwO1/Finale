class_name PixelFxSprite
extends AnimatedSprite2D
## One pixel-art effect from a pixelfx sprite sheet (assets/fx/pixelfx/README.md). A node in
## duel_ui.tscn under %FxHud, pooled like the particle bursts: FxHud.pixel() calls play_at().
## The sheet is a grid of equal frames, read row by row. The frames become a SpriteFrames
## when the node enters the tree, so there is nothing to keep in sync by hand.

## The sprite sheet PNG.
@export var sheet: Texture2D
## Size of one frame in the sheet, in sheet pixels.
@export var frame_size := Vector2i(64, 64)
## How many frames the sheet holds (the last row may be partly empty).
@export var frame_count := 1
@export_range(1.0, 60.0, 1.0) var fps := 30.0
## The point of the frame that sits on the play position (the effect's origin, in frame pixels).
@export var pivot := Vector2(32, 32)
## Size of one sheet pixel on screen (art grid 640x360 drawn x3: 3.0 at 1920x1080).
@export_range(0.5, 8.0, 0.25) var pixel_scale := 3.0

const ANIM := &"fx"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	hide()
	if sheet == null or frame_count < 1:
		return
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(ANIM)
	frames.set_animation_loop(ANIM, false)
	frames.set_animation_speed(ANIM, fps)
	var cols := maxi(1, sheet.get_width() / frame_size.x)
	for i in frame_count:
		var a := AtlasTexture.new()
		a.atlas = sheet
		a.region = Rect2(Vector2(i % cols, i / cols) * Vector2(frame_size), Vector2(frame_size))
		frames.add_frame(ANIM, a)
	sprite_frames = frames
	animation = ANIM
	animation_finished.connect(hide)


## Seconds one play lasts.
func duration() -> float:
	return frame_count / fps


## Play once with the effect's origin on `at` (HUD pixels). size: extra scale on pixel_scale.
func play_at(at: Vector2, size := 1.0, tint := Color.WHITE) -> void:
	if sprite_frames == null:
		return
	var s := pixel_scale * size
	scale = Vector2(s, s)
	offset = -pivot
	position = at
	modulate = tint
	frame = 0
	show()
	play(ANIM)
