class_name PauseMenu
extends CanvasLayer
## The small menu over every screen (GDD §7): music and sound volume, and the way back to the title. Opens
## with its button or Esc. The game does not stop underneath: on your turn nothing moves anyway, and the
## rival's turn just plays on. Volumes are saved in `save_path`. scenes/ui/pause_menu.tscn.

## The player confirmed "Main menu".
signal quit_pressed

const STEP := 0.1

@export var save_path := "user://settings.cfg"
## Off = keep the volumes for this session only.
@export var persist := true
## Where the button sits in the town and in a duel (stage px).
@export var town_pos := Vector2(42, 978)
@export var duel_pos := Vector2(1779, 36)

## Asked when the menu opens: what leaving costs right now ("" = already on the title, no button).
var quit_note: Callable
## Asked every frame: is a duel on screen?
var in_duel: Callable
var volume := {Music = 1.0, SFX = 1.0}
var _sure := false


func _ready() -> void:
	if OS.get_cmdline_args().has("--script"):
		persist = false
	%Panel.add_theme_stylebox_override("panel", Ui.px_box("frame_tip", 36, 27))
	Ui.px_button(%OpenButton, "tan", 15, 0.0, 0.0)
	for b: Button in [%MusicDown, %MusicUp, %SoundDown, %SoundUp]:
		Ui.px_button(b, "tan", 30, 0.0, 0.0)
	Ui.px_button(%Resume, "big", 30, 36.0, 0.0)
	Ui.px_button(%Quit, "tan", 15, 30.0, 0.0)
	%OpenButton.pressed.connect(open)
	%Resume.pressed.connect(close)
	%Quit.pressed.connect(_on_quit)
	%MusicDown.pressed.connect(_change.bind("Music", -STEP))
	%MusicUp.pressed.connect(_change.bind("Music", STEP))
	%SoundDown.pressed.connect(_change.bind("SFX", -STEP))
	%SoundUp.pressed.connect(_change.bind("SFX", STEP))
	%Screen.hide()
	_load()
	_show_volumes()


func _process(_delta: float) -> void:
	%OpenButton.position = duel_pos if in_duel.is_valid() and in_duel.call() else town_pos
	# The Almanac covers the screen and has its own way out.
	%OpenButton.visible = not get_tree().paused


func is_open() -> bool:
	return %Screen.visible


func open() -> void:
	if is_open():
		return
	_sure = false
	var note: String = quit_note.call() if quit_note.is_valid() else ""
	%Quit.visible = note != ""
	%Quit.text = "Main menu"
	%QuitNote.text = note
	%QuitNote.visible = note != ""
	%Screen.show()
	%Panel.reset_size()
	%Panel.position = ((%Screen.size - %Panel.size) / 2.0).round()
	Pop.open(%Panel, %Dim)


func close() -> void:
	if not is_open():
		return
	await Pop.close(%Panel, %Dim).finished
	%Screen.hide()


## The first press asks, the second one leaves.
func _on_quit() -> void:
	if not _sure:
		_sure = true
		%Quit.text = "Sure? Leave now"
		return
	%Screen.hide()
	quit_pressed.emit()


## Open: every key stays here, so the duel underneath does not hear E or Tab.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not is_open():
		return
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		close()
	if key.keycode != KEY_F11:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open()


func _change(bus: String, by: float) -> void:
	volume[bus] = clampf(snappedf(volume[bus] + by, STEP), 0.0, 1.0)
	_show_volumes()
	if persist:
		var cfg := ConfigFile.new()
		for b: String in volume:
			cfg.set_value("volume", b, volume[b])
		cfg.save(save_path)


func _load() -> void:
	var cfg := ConfigFile.new()
	if not persist or cfg.load(save_path) != OK:
		return
	for b: String in volume:
		volume[b] = clampf(float(cfg.get_value("volume", b, 1.0)), 0.0, 1.0)


func _show_volumes() -> void:
	%MusicValue.text = "%d%%" % roundi(volume.Music * 100.0)
	%SoundValue.text = "%d%%" % roundi(volume.SFX * 100.0)
	%MusicDown.disabled = volume.Music <= 0.0
	%MusicUp.disabled = volume.Music >= 1.0
	%SoundDown.disabled = volume.SFX <= 0.0
	%SoundUp.disabled = volume.SFX >= 1.0
	var audio := get_node_or_null("/root/Audio")
	if audio:
		for b: String in volume:
			audio.set_volume(b, volume[b])
