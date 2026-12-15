class_name ChefLook
## How a chef looks, as plain data for ChefRig2D (ART_DIRECTION §2.4): one part-based rig for every
## chef. Named chefs are fixed specs; grunts roll their parts from a seed and a cuisine theme, and
## their level adds gear. Pure data, no nodes (mirrors art/character_mockup/index.html).

const SKINS: PackedStringArray = ["#f6d3b3", "#eec29b", "#d9a477", "#b97d52", "#8d5a3b", "#6b4129"]
const HAIR_COLORS: PackedStringArray = ["#2a1a10", "#3b2414", "#5a3722", "#8a5a2b", "#c98a3d", "#e8c46a", "#9a9a9a",
		"#d8342c", "#f2efe6"]
const HAIR_A: PackedStringArray = ["short", "spiky", "slick", "buzz", "curly", "mohawk", "bald", "topknot", "afro"]
const HAIR_B: PackedStringArray = ["long", "bob", "ponytail", "bun", "bangs", "curly", "afro", "short"]
const CUISINE_COLORS := {COMFORT = "#d8342c", HANDHELD = "#e07b28", BREAKFAST = "#4d9a4a", SWEETS = "#3f7fae", GRILL = "#7a4e30"}

## Part pools per cuisine (GDD §4.11): what that kind of cook wears and holds.
const THEMES := {
	COMFORT = {hats = ["headband", "bandana", "paper", "hairnet", "toque"], tops = ["wrap", "tank", "coat", "tee"],
			colors = ["#d8342c", "#1e1410", "#fbf3e2", "#2f6f7a"], tools = ["wok", "cleaver", "knife", "ladle"],
			apron = "waist", stache = ["pencil", "chevron"], aprons = ["#1e1410", "#d8342c", "#2f6f7a"]},
	HANDHELD = {hats = ["bandana", "cap", "none"], tops = ["tee", "vest", "flannel"],
			colors = ["#4d9a4a", "#e07b28", "#e0508a", "#f2b632", "#3f7fae"], tools = ["sauce", "tongs", "skewers", "pan"],
			apron = "serape", stache = ["chevron", "walrus", "handlebar"], aprons = ["#d8342c", "#4d9a4a"]},
	BREAKFAST = {hats = ["toque", "beret", "none", "paper"], tops = ["coat", "vest", "stripe"],
			colors = ["#fbf3e2", "#4d9a4a", "#d8342c"], tools = ["peel", "rollingpin", "dough", "ladle"],
			apron = "full", stache = ["handlebar", "walrus", "chevron"], aprons = ["#4d9a4a", "#d8342c", "#fbf3e2"]},
	SWEETS = {hats = ["toque", "beret", "toque"], tops = ["stripe", "coat", "vest"],
			colors = ["#3f7fae", "#fbf3e2", "#1e1410"], tools = ["whisk", "piping", "knife", "pan"],
			apron = "waist", stache = ["pencil", "handlebar"], aprons = ["#1e1410", "#3f7fae", "#fbf3e2"]},
	GRILL = {hats = ["cap", "cowboy", "paper", "beanie"], tops = ["flannel", "tee", "tank"],
			colors = ["#d8342c", "#3f7fae", "#f2b632", "#7a4e30"], tools = ["spatula", "tongs", "fork", "pan"],
			apron = "denim", stache = ["walrus", "chevron"], aprons = ["#3f6a9a", "#7a4e30"]},
}

const DEFAULT := {
	body = "normal", jaw = "round", skin = "#f6d3b3", flip = false, tilt = 0.0, scale_tool = 1.0,
	hair = {style = "short", color = "#3b2414"},
	hat = {type = "none", color = "#fbf3e2", band = "#fbf3e2", h = 0.25, knot = false},
	face = {eyes = "dot", brow = 4.0, angry = 0.0, raise = 0.0, mouth = "smile", nose = "dot", blush = true,
			lashes = false, mustache = "none", beard = "none", scar = false, glasses = "none", mole = false,
			freckles = false, facial = ""},
	top = {type = "coat", color = "#fbf3e2", trim = ""},
	apron = {type = "none", color = "#9c6a42"},
	neck = {type = "none", color = "#d8342c", color2 = ""},
	tool = "none", raise = false, pants = "#3b2414", shoes = "#1e1410",
	extras = [], aura = "", pad_color = "#c98a3d",
}


## DEFAULT (or `base`) with `over` merged in, one level deep for the part dictionaries.
static func make(over: Dictionary = {}, base: Dictionary = DEFAULT) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	for k in over:
		if over[k] is Dictionary and d.get(k) is Dictionary:
			(d[k] as Dictionary).merge(over[k], true)
		elif over[k] is Array:
			d[k] = (over[k] as Array).duplicate()
		else:
			d[k] = over[k]
	return d


## The fixed look of a named chef ("" when there is none).
static func named(id: String) -> Dictionary:
	match id:
		"apis":
			return make({skin = "#f6d3b3", hair = {style = "spiky", color = "#5a3722"},
				hat = {type = "toque", color = "#fbf3e2", band = "#e07b28", h = 0.18, knot = true},
				face = {brow = 4.5}, apron = {type = "full", color = "#c8742f"}, neck = {type = "kerchief", color = "#2f6f7a"},
				tool = "spoon", pants = "#5a3722", shoes = "#3b2414", extras = ["pens"]})
		"tony":
			return make({skin = "#eec29b", hair = {style = "topknot", color = "#1e1410"},
				hat = {type = "headband", color = "#d8342c", band = "#d8342c"}, face = {mouth = "grin", brow = 7.0, angry = 0.6},
				top = {type = "tank", color = "#fbf3e2"}, apron = {type = "waist", color = "#3b2414"},
				tool = "wok", pants = "#d8342c", extras = ["towel"], flip = true})
		"rosa":
			return make({skin = "#b97d52", hair = {style = "long", color = "#2a1a10"},
				hat = {type = "bandana", color = "#e0508a", band = "#fbf3e2"},
				face = {eyes = "sleepy", mouth = "smirk", raise = 1.0, lashes = true, mole = true},
				top = {type = "tee", color = "#2f6f7a"}, apron = {type = "serape", color = "#d8342c"}, neck = {type = "chain"},
				tool = "sauce", pants = "#2e5e2c", shoes = "#7a4e30", extras = ["hoops", "crown"], flip = true})
		"marco":
			return make({body = "round", skin = "#eec29b", hair = {style = "slick", color = "#2a1a10"},
				hat = {type = "toque", color = "#fbf3e2", band = "#4d9a4a", h = 0.0},
				face = {eyes = "wink", mouth = "grin", brow = 6.0, mustache = "handlebar", nose = "big"},
				apron = {type = "waist", color = "#4d9a4a"}, neck = {type = "scarf", color = "#d8342c", color2 = "#fbf3e2"},
				tool = "dough", raise = true, flip = true})
		"elodie":
			return make({body = "tall", jaw = "long", skin = "#f6d3b3", hair = {style = "bob", color = "#e8c46a"},
				hat = {type = "toque", color = "#ffffff", band = "#3f7fae", h = 0.75},
				face = {eyes = "sleepy", mouth = "smirk", brow = 3.5, raise = 1.0, lashes = true, mole = true, blush = false},
				top = {type = "coat", color = "#ffffff", trim = "#f2b632"}, neck = {type = "kerchief", color = "#3f7fae"},
				tool = "piping", pants = "#1e1410", extras = ["medal"], aura = "#8a3fb0", flip = true})
		"bruno":
			return make({body = "huge", jaw = "square", skin = "#d9a477", hair = {style = "bald", color = "#3b2414"},
				face = {mouth = "frown", brow = 9.0, angry = 1.0, beard = "full", scar = true, blush = false, nose = "big",
						facial = "#3b2414"},
				top = {type = "tank", color = "#5c5f66"}, apron = {type = "leather", color = "#5a3722"},
				tool = "cleaver", scale_tool = 1.55, pants = "#2a1a10", extras = ["guards", "belt", "pads"],
				pad_color = "#5c5f66", flip = true})
		"bruno_rage":
			return make({face = {eyes = "glow", mouth = "snarl", angry = 1.4}, aura = "#d8342c",
				extras = ["guards", "belt", "pads", "steam", "flames", "fire_tool"]}, named("bruno"))
	return {}


## A random grunt look: `cuisine` theme parts from `seed`; `level` adds gear (Swords & Sandals style).
## `gear` (optional) is filled with what each level added, for the UI.
static func grunt(seed: int, level: int, cuisine: String, gear: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pick := func(a: Variant) -> Variant: return a[rng.randi() % a.size()]
	var chance := func(p: float) -> bool: return rng.randf() < p
	var t: Dictionary = THEMES.get(cuisine, THEMES.COMFORT)
	var lashes: bool = chance.call(0.45)
	var old: bool = chance.call(0.15)
	var colors: Array = t.colors
	var s := make({
		body = pick.call(["normal", "normal", "thin", "round", "buff", "short", "tall"]),
		jaw = pick.call(["round", "round", "square", "long"]),
		skin = pick.call(SKINS),
		hair = {style = pick.call(HAIR_B if lashes else HAIR_A),
				color = pick.call(["#9a9a9a", "#f2efe6"]) if old else pick.call(HAIR_COLORS)},
		hat = {type = pick.call(t.hats) if chance.call(0.85) else "none", color = pick.call(colors + ["#fbf3e2"]),
				band = pick.call(colors), h = rng.randf() * 0.4},
		face = {eyes = pick.call(["dot", "dot", "dot", "sleepy", "wide"]),
				mouth = pick.call(["smile", "grin", "flat", "smirk", "frown", "o"]),
				brow = 3.0 + rng.randi() % 5, lashes = lashes, blush = chance.call(0.6),
				nose = "big" if chance.call(0.25) else "dot", freckles = chance.call(0.15),
				mustache = pick.call(t.stache) if not lashes and chance.call(0.4) else "none",
				beard = pick.call(["full", "goatee", "stubble", "chinstrap"]) if not lashes and chance.call(0.25) else "none",
				glasses = "round" if chance.call(0.12) else "none", mole = chance.call(0.1)},
		top = {type = pick.call(t.tops), color = pick.call(colors)},
		apron = {type = pick.call([t.apron, t.apron, "none", "full", "waist"]), color = pick.call(t.aprons)},
		tool = pick.call(["spoon", "ladle", "spatula", "whisk"]) if level <= 2 else pick.call(t.tools),
		pants = pick.call(["#3b2414", "#1e1410", "#2b4a78", "#5a3722", "#2e5e2c"]),
		shoes = pick.call(["#1e1410", "#3b2414", "#fbf3e2", "#7a4e30"]),
		flip = chance.call(0.5),
	})
	if s.top.type == "coat" and s.top.color != "#fbf3e2" and chance.call(0.6):
		s.top.color = "#fbf3e2"
	if s.hat.color == s.top.color and s.hat.type != "toque":
		s.hat.color = pick.call(colors)
	if s.hat.type == "toque":
		s.hat.color = pick.call(["#fbf3e2", "#ffffff"])
	if s.tool == "dough":
		s.raise = true
	if s.apron.type == "denim":
		s.apron.color = "#3f6a9a"
	var extras: Array = s.extras
	if level >= 2:
		s.neck = {type = pick.call(["kerchief", "bowtie", "scarf"]), color = pick.call(colors + ["#2f6f7a", "#e07b28"]), color2 = ""}
		gear.append("neckwear")
	if level >= 3:
		var x: String = pick.call(["towel", "mitt", "pens"])
		extras.append(x)
		gear.append_array([{towel = "shoulder towel", mitt = "oven mitt", pens = "thermometer"}[x], "real tool"])
	if level >= 4:
		extras.append("belt")
		s.face.angry = 0.7
		gear.append("knife belt")
		if chance.call(0.5):
			s.face.scar = true
			gear.append("scar")
	if level >= 5:
		var x: String = pick.call(["pads", "medal"])
		extras.append(x)
		s.top.trim = "#f2b632"
		gear.append_array(["brass pads" if x == "pads" else "medal", "gold trim"])
	if level >= 6:
		s.aura = CUISINE_COLORS.get(cuisine, "#d8342c")
		extras.append("guards")
		gear.append_array(["aura", "forearm guards"])
	if level >= 7:
		extras.append("steam")
		s.face.mouth = "snarl"
		if s.face.glasses == "none":
			s.face.glasses = "shades" if chance.call(0.5) else "patch"
		gear.append_array(["steam", "shades"])
	return s


## A look in its VS pose (head to head): tool and free fist raised, Apis grinning, a rival scowling.
static func vs_pose(look: Dictionary, rival: bool) -> Dictionary:
	var l := look.duplicate(true)
	l.raise = true
	l.fist = true
	var face: Dictionary = l.get("face", {})
	if rival:
		face.angry = maxf(float(face.get("angry", 0.0)), 0.6)
		face.brow = maxf(float(face.get("brow", 4.0)), 6.0)
	else:
		face.mouth = "grin"
	l.face = face
	return l
