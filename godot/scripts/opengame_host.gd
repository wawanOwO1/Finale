class_name OpenGameHost
extends Node
## Talks to the OpenGame page (RELEASE.md §2): `og.ready` on the first playable frame, and the
## achievements declared in tools/opengame_sdk/opengame.json (GDD §9).
## Only the Web build has the SDK (`window.OpenGame`, from opengame-global.js); anywhere else this does nothing,
## and the game never waits for it: an unlock is sent and its answer ignored.

## Frames drawn before the signal: the title is up and takes clicks by then.
@export var frames := 2
## "Combo Stack": damage of one Serve.
@export var big_combo_damage := 300
## "Chef's Kiss": dishes in one Serve.
@export var kiss_dishes := 2
## "Collector": recipes in the Almanac.
@export var almanac_recipes := 10

## Sent once per page: the menu's "Main menu" starts the scene again.
static var _sent := false
## Achievement ids already sent this page (one request per achievement).
static var _unlocked := {}

var _og: JavaScriptObject


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	var sdk := JavaScriptBridge.get_interface("OpenGame")
	if sdk == null:
		push_warning("OpenGame SDK not on the page: no ready signal, no achievements")
		return
	_og = sdk.og
	if _sent:
		return
	_sent = true
	sdk.init()
	for i in frames:
		await RenderingServer.frame_post_draw
	sdk.ready()


## Unlocks one achievement on OpenGame, once per page. Does nothing off the Web.
func unlock(id: String) -> void:
	if _unlocked.has(id):
		return
	_unlocked[id] = true
	if _og == null:
		return
	_og.achievements.unlock(id)


## The duel's achievements: a win, the Signature, a big Serve, Chef's Flow.
func watch(d: Duel) -> void:
	d.duel_ended.connect(func(winner: String) -> void:
		if winner == "player":
			unlock("first_win"))
	d.signature_served.connect(func(side: String, _dish: String) -> void:
		if side == "player":
			unlock("signature"))
	d.combo_scored.connect(func(side: String, sc: Dictionary) -> void:
		if side != "player":
			return
		if int(sc.damage) >= big_combo_damage:
			unlock("big_combo")
		if (sc.dishes as Array).size() >= kiss_dishes:
			unlock("perfect_dish"))
	d.modifier_gained.connect(func(side: String, _m: ModifierDef, _stacks: int) -> void:
		if side == "player":
			unlock("flow_pick"))


## "Collector": checked now (the Almanac persists across runs) and on each discovery.
func watch_almanac(a: Almanac) -> void:
	var check := func(_kind := "", _id := "") -> void:
		if a.recipes.size() >= almanac_recipes:
			unlock("almanac_10")
	check.call()
	a.discovered.connect(check)
