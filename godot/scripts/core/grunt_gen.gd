class_name GruntGen
## Grunts (GDD §5.3): every regular rival after the tutorial is rolled fresh, Swords & Sandals style.
## A seed picks a cuisine (their Specialty), a Weakness, a fighting style (the archetype: Tony's,
## Rosa's or Marco's deck and AI), a first name from that cuisine's pool and a look (ChefLook).
## Level gives a rank title, a nickname from Lv 4, more gear, and the Season's scaling.
## Pure logic: the rolled identity is a small Dictionary stored in the fight (and the save).

const PREFIX := "grunt_"
## Fighting style → the named rival whose deck, AI and gimmick it borrows.
const ARCHETYPES := {greedy = "tony", trickster = "rosa", showman = "marco"}
const STYLE_NAMES := {greedy = "Greedy", trickster = "Trickster", showman = "Showman"}
## Cuisine → the ingredients their kitchen holds (card reward pool, extra cards per level).
const KITCHENS := {
	BREAKFAST = ["egg", "butter", "bread", "milk"],
	HANDHELD = ["tortilla", "chili", "onion", "cheese"],
	COMFORT = ["noodles", "rice", "soySauce"],
	GRILL = ["beef", "chicken", "chili"],
	SWEETS = ["butter", "egg", "flour", "sugar", "fruit"],
}
const CUISINES: PackedStringArray = ["BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS"]
## First names per cuisine (50 in all), mixed from everywhere. A run never sends the same name twice in a row of days.
const NAMES := {
	BREAKFAST = ["Ken", "Lupe", "Gino", "Amélie", "Hank", "Lin", "Rafa", "Fina", "Hugo", "Peggy"],
	HANDHELD = ["Mei", "Diego", "Paola", "Jacques", "Darla", "Taro", "Marisol", "Enzo", "Odette", "Earl"],
	COMFORT = ["Jin", "Carmen", "Luca", "Margaux", "Buck", "Suki", "Chuy", "Carla", "Gaspard", "Tammy"],
	GRILL = ["Hana", "Paco", "Bianca", "Bastien", "Duke", "Wen", "Toño", "Nico", "Lise", "Lou"],
	SWEETS = ["Bao", "Inés", "Sal", "Coline", "Wade", "Aiko", "Yesenia", "Rita", "Luc", "Jolene"],
}
## Nickname from their tool, from `NICK_LEVEL` on ("Cleaver" Bao).
const NICK := {spoon = "Spoons", ladle = "Ladle", spatula = "Flip", whisk = "Whisk", cleaver = "Cleaver", knife = "Knives",
	rollingpin = "Pin", wok = "Wok", pan = "Skillet", peel = "Peel", tongs = "Tongs", fork = "Forks", piping = "Frosting",
	sauce = "Hot Sauce", skewers = "Skewer", dough = "Spin"}
const NICK_LEVEL := 4
const RANKS: PackedStringArray = ["Dishwasher", "Prep Cook", "Line Cook", "Sous Chef", "Chef de Partie", "Head Chef",
		"Kitchen Legend"]


static func is_grunt(id: String) -> bool:
	return id.begins_with(PREFIX)


## Roll a grunt from `seed` at `level`. `taken` first names are avoided while the cuisine has others.
## Returns {id, seed, cuisine, weakness, style, base, first, name}.
static func roll(seed: int, level: int, taken: PackedStringArray = PackedStringArray()) -> Dictionary:
	var rng := SeededRng.stream(seed, "grunt")
	var cuisine := CUISINES[rng.index(CUISINES.size())]
	var others := Array(CUISINES).filter(func(c: String) -> bool: return c != cuisine)
	var weakness: String = others[rng.index(others.size())]
	var styles := ARCHETYPES.keys()
	var style: String = styles[rng.index(styles.size())]
	var names: Array = NAMES[cuisine].filter(func(n: String) -> bool: return not taken.has(n))
	if names.is_empty():
		names = NAMES[cuisine]
	var first: String = names[rng.index(names.size())]
	var g := {id = PREFIX + str(seed), seed = seed, cuisine = cuisine, weakness = weakness, style = style,
			base = ARCHETYPES[style], first = first}
	g.name = display_name(g, level)
	return g


## "Bao" below NICK_LEVEL, then '"Cleaver" Bao' after the tool in their look.
static func display_name(g: Dictionary, level: int) -> String:
	if level < NICK_LEVEL:
		return g.first
	return "\"%s\" %s" % [NICK.get(String(look(g, level).tool), "Chef"), g.first]


static func rank(level: int) -> String:
	return RANKS[clampi(level, 1, RANKS.size()) - 1]


## The look for the 2D rig (ChefLook): their parts plus the gear their level adds.
static func look(g: Dictionary, level: int, gear: Array = []) -> Dictionary:
	return ChefLook.grunt(int(g.seed), level, g.cuisine, gear)


## The rival as an EnemyDef: the style's deck, AI and gimmick, with the grunt's name, cuisine and
## kitchen. Unscaled: Season.rival() scales Confidence and the deck to the level.
static func enemy(g: Dictionary, level: int) -> EnemyDef:
	var base := GameDB.enemy(g.base)
	var e: EnemyDef = base.duplicate()
	e.id = g.id
	e.name = g.get("name", g.first)
	e.title = "%s · %s · %s" % [rank(level), STYLE_NAMES[g.style], RecipeDef.cuisine_name(g.cuisine)]
	e.gimmick = base.gimmick.replace(base.name, g.first)
	e.specialty = g.cuisine
	e.weakness = g.weakness
	e.weakness_phase2 = "HOME"
	e.weakness_hint = ""
	e.boss = false
	e.knows_reputation = false
	var pool: Array[CardDef] = []
	pool.assign(KITCHENS[g.cuisine].map(func(id: String) -> CardDef: return GameDB.card(id)))
	e.kitchen_pool = pool
	# A Sweets cook knows how to bake, whatever their style's own books are.
	if g.cuisine == "SWEETS" and not e.books.has("bakery"):
		e.books = e.books + PackedStringArray(["bakery"])
	return e
