class_name RecipeDef
extends Resource
## A recipe. One .tres per recipe in res://data/recipes/.

@export var id := ""
@export var name := ""
## Id of the BookDef it belongs to.
@export var book := ""
## Slots in Recipe Book order (placing them in this order = Perfect Order ×1.5).
## Each entry is a tag ("FAT") or a key ingredient by card id ("card:beef").
@export var requires: PackedStringArray = []
## The first effect also gets + total Plate Quality.
@export var effects: Array[EffectDef] = []
## Hype gained when served (GDD §4.4).
@export var hype := 25
## Cuisine (GDD §4.11) = the kind of meal, never a country: rivals shrug off their Specialty and are
## weak to one other cuisine. HOME (side dishes) is neutral (never a weakness, specialty or reputation).
@export_enum("HOME", "BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS") var cuisine := "HOME"
@export_multiline var text := ""

## Every cuisine (GDD §4.11). HOME first: the neutral one.
const HOME := "HOME"
const CUISINES: PackedStringArray = ["HOME", "BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS"]


## "Breakfast", "Sweets", "Side dish", … for HUD text.
static func cuisine_name(c: String) -> String:
	if c == HOME:
		return "Side dish"
	return c.capitalize() if c != "" else "None"


func power() -> int:
	var sum := 0
	for e in effects:
		sum += e.amount
	return sum


## Combo Stack (GDD §4.5): the dish's Base, its first Pressure effect (0 when it has none).
func combo_base() -> int:
	for e in effects:
		if e.kind == EffectDef.Kind.PRESSURE:
			return e.amount
	return 0


## Combo Stack (GDD §4.5): Mult the dish adds, recipe steps − 1 (2-card +1 … 5-card +4).
func combo_mult() -> int:
	return maxi(0, requires.size() - 1)
