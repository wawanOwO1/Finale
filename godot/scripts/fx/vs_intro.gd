class_name VsIntro
extends Control
## VS screen before a duel, the approved canvas key frame (art/canvas/duel_start.html 1): the dimmed
## kitchen, letterbox bars, the diagonal warm/dark band, both chibis at 4x (k 4 on the 640 grid,
## feet below the band so it crops them), their names slammed in, the VS mark with its burst.
## Everything is placed on the 640x360 grid (3 stage px per grid px at 1080p).

signal done

@export var enabled := true
@export var player_id := "apis"
@export var player_name := "APIS"
@export var player_title := "LEVEL 1 · 100 HP"
@export_group("Timing (seconds)")
@export var slide_in := 0.28
@export var hold := 1.25
@export var slide_out := 0.22

const G := 3.0
## Chibi pixels at 4 grid px each: 12 stage px.
const CHIBI_PX := 12
## Widest a name may be, in grid px (the rival's half is narrower at the top of the band).
const NAME_WIDTH := 210

@onready var _left_pic: ChefPortrait = $Clip/LeftPic
@onready var _right_pic: ChefPortrait = $Clip/RightPic
@onready var _left_name: PixelText = $LeftName
@onready var _right_name: PixelText = $RightName
@onready var _left_title: Label = $LeftTitle
@onready var _right_title: Label = $RightTitle
@onready var _vs: TextureRect = $Vs
@onready var _caption: Label = $Caption

var playing := false
## The look for the next play() (a rolled grunt's, set by Main from the Season). Used once; empty =
## the rival's named look (ChefLook.named), and a rival without one shows its name only.
var next_look: Dictionary = {}
## The line in the bottom letterbox ("ROUND 1 · THE FIRST DUEL OF THE SEASON"); set before play().
var caption := ""
var _tw: Tween
var _skip := false


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Show Apis vs `rival` (EnemyDef) and wait until it is gone (or skipped).
func play(rival: EnemyDef) -> void:
	if not enabled or rival == null:
		return
	playing = true
	_skip = false
	var rival_look := next_look if not next_look.is_empty() else ChefLook.named(rival.id)
	next_look = {}
	_chef(_left_pic, ChefLook.vs_pose(ChefLook.named(player_id), false), 130)
	var right := ChefLook.vs_pose(rival_look, true)
	right.flip = true
	_chef(_right_pic, right, 512)
	_name(_left_name, _left_title, player_name, player_title, 150)
	_name(_right_name, _right_title, rival.name.to_upper(), rival.title, 492)
	_caption.text = caption if caption != "" else "ROUND 1 · THE FIRST DUEL OF THE SEASON"
	caption = ""
	# Slide in: chefs and names from the sides, then the VS mark slams.
	var lx := _left_pic.position.x
	var rx := _right_pic.position.x
	_left_pic.position.x = lx - 400 * G
	_right_pic.position.x = rx + 400 * G
	modulate.a = 0.0
	_vs.scale = Vector2.ONE * 3.0
	_vs.modulate.a = 0.0
	show()
	_tw = create_tween()
	_tw.tween_property(self, "modulate:a", 1.0, 0.1)
	_tw.tween_property(_left_pic, "position:x", lx, slide_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(_right_pic, "position:x", rx, slide_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_callback(_sfx.bind("vs_slam"))
	_tw.parallel().tween_property(_vs, "modulate:a", 1.0, 0.06)
	_tw.parallel().tween_property(_vs, "scale", Vector2.ONE * 0.9, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_vs, "scale", Vector2.ONE, 0.08)
	_tw.tween_interval(hold)
	_tw.tween_callback(_out)
	await done


## Click: straight to the slide-out.
func _gui_input(event: InputEvent) -> void:
	if playing and not _skip and event is InputEventMouseButton and event.pressed:
		accept_event()
		_out()


func _out() -> void:
	if _skip:
		return
	_skip = true
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "modulate:a", 0.0, slide_out)
	_tw.tween_callback(func() -> void:
		hide()
		playing = false
		done.emit())


## A chibi standing with its feet at grid (cx, 344), like drawChibi(cx, 344, L, 4); the Clip node
## (the band, grid y 30..330) crops it.
func _chef(pic: ChefPortrait, look: Dictionary, cx: float) -> void:
	pic.visible = not look.is_empty()
	if not pic.visible:
		return
	pic.whole = true
	pic.pixel_size = CHIBI_PX
	pic.show_look(look, "full")
	pic.size = Vector2(ChibiArt.SIZE) * CHIBI_PX
	pic.position = Vector2(cx * G - ChibiArt.FEET.x * CHIBI_PX, (344 - 30) * G - ChibiArt.FEET.y * CHIBI_PX)


## slamText(name, cx, 74, 6, …, -1) and the small line under it, both centred on cx. A long name ("Iron"
## Bruno) takes the next smaller size that fits its half.
func _name(word: PixelText, title_l: Label, n: String, title: String, cx: float) -> void:
	word.text = n
	word.k = 6
	while word.k > 3 and PixelText.text_w(n) * word.k > NAME_WIDTH:
		word.k -= 1
	word.position.x = (cx - floorf(PixelText.text_w(n) * word.k / 2.0) - 2.0) * G
	title_l.text = title.to_upper()
	title_l.position.x = (cx - floorf(PixelText.text_w(title_l.text) / 2.0)) * G


func _sfx(key: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.sfx(key)
