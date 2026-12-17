class_name OpenGameHost
extends Node
## Tells the OpenGame page that the first playable frame is on screen (`og.ready`, RELEASE.md §2).
## Only the Web build has the SDK (`window.OpenGame`, from opengame-global.js); anywhere else this does nothing,
## and the game never waits for it.

## Frames drawn before the signal: the title is up and takes clicks by then.
@export var frames := 2

## Sent once per page: the menu's "Main menu" starts the scene again.
static var _sent := false


func _ready() -> void:
	if _sent or not OS.has_feature("web"):
		return
	var sdk := JavaScriptBridge.get_interface("OpenGame")
	if sdk == null:
		push_warning("OpenGame SDK not on the page: no ready signal")
		return
	_sent = true
	sdk.init()
	for i in frames:
		await RenderingServer.frame_post_draw
	sdk.ready()
