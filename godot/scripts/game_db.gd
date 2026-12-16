class_name GameDB
## Loads every content .tres under res://data/ once and looks it up by id.
## Adding content = adding a .tres file (right-click the folder → New Resource…), no code.

const DATA_DIRS := {
	cards = "res://data/cards",
	recipes = "res://data/recipes",
	enemies = "res://data/enemies",
	books = "res://data/books",
	decks = "res://data/decks",
	kitchens = "res://data/kitchens",
	modifiers = "res://data/modifiers",
	courses = "res://data/courses",
	tools = "res://data/tools",
}
## Book order used for "all books" (dev deck).
const ALL_BOOKS: PackedStringArray = ["basics", "grill", "comfort", "bakery"]

static var _tables := {}


static func card(id: String) -> CardDef:
	return _lookup("cards", id)


static func recipe(id: String) -> RecipeDef:
	return _lookup("recipes", id)


static func enemy(id: String) -> EnemyDef:
	return _lookup("enemies", id)


static func book(id: String) -> BookDef:
	return _lookup("books", id)


static func deck(id: String) -> Array[CardDef]:
	var d: DeckDef = _lookup("decks", id)
	return d.cards.duplicate() if d else ([] as Array[CardDef])


## A starting kitchen (GDD §5.12), and all of them in menu order.
static func starter_kitchen(id: String) -> StarterKitchenDef:
	return _lookup("kitchens", id)


static func starter_kitchens() -> Array[StarterKitchenDef]:
	var out: Array[StarterKitchenDef] = []
	out.assign(all("kitchens"))
	out.sort_custom(func(a: StarterKitchenDef, b: StarterKitchenDef) -> bool: return a.order < b.order)
	return out


static func all(table: String) -> Array:
	_ensure_loaded()
	return _tables[table].values()


## Recipes of several books, in book order.
static func book_recipes(book_ids: PackedStringArray) -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for id in book_ids:
		var b := book(id)
		if b:
			out.append_array(b.recipes)
	return out


static func _lookup(table: String, id: String) -> Resource:
	_ensure_loaded()
	var res: Resource = _tables[table].get(id)
	if res == null:
		push_error("GameDB: no %s with id '%s'" % [table, id])
	return res


static func _ensure_loaded() -> void:
	if not _tables.is_empty():
		return
	for table: String in DATA_DIRS:
		var into := {}
		var dir: String = DATA_DIRS[table]
		for file in DirAccess.get_files_at(dir):
			# Exported builds list "x.tres.remap"; load() still takes the original path.
			file = file.trim_suffix(".remap")
			if not (file.ends_with(".tres") or file.ends_with(".res")):
				continue
			var res := load(dir.path_join(file))
			if res and "id" in res and res.id != "":
				into[res.id] = res
			else:
				push_warning("GameDB: %s has no id, skipped" % dir.path_join(file))
		_tables[table] = into


static func modifier(id: String) -> ModifierDef:
	return _lookup("modifiers", id)


## Every Chef's Flow modifier, sorted by id so offers are reproducible from a seed.
static func modifiers() -> Array[ModifierDef]:
	var out: Array[ModifierDef] = []
	out.assign(all("modifiers"))
	out.sort_custom(func(a: ModifierDef, b: ModifierDef) -> bool: return a.id < b.id)
	return out


static func course(id: String) -> CourseDef:
	return _lookup("courses", id)


static func tool(id: String) -> ToolDef:
	return _lookup("tools", id)


## Every Kitchen Tool, sorted by id so offers are reproducible from a seed.
static func tools() -> Array[ToolDef]:
	var out: Array[ToolDef] = []
	out.assign(all("tools"))
	out.sort_custom(func(a: ToolDef, b: ToolDef) -> bool: return a.id < b.id)
	return out
