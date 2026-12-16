class_name StarterKitchenDef
extends Resource
## A starting kitchen (GDD §5.12): the deck and the Recipe Books a run begins with, picked before the
## first duel so two runs do not cook the same dishes. One .tres per kitchen in res://data/kitchens/.

@export var id := ""
@export var name := ""
## Place on the pick screen, left to right.
@export var order := 0
## How hard it is to win with: "easy", "even" or "hard" (the band on its card).
@export_enum("easy", "even", "hard") var tier := "even"
## Cuisine whose emblem stands for it (RecipeDef.CUISINES).
@export var emblem := "HOME"
## One line for the pick screen.
@export var text := ""
@export var deck: DeckDef
@export var books: PackedStringArray = ["basics"]
## Recipe ids shown on the pick screen: what this kitchen cooks from the first duel.
## Extra max Confidence for the whole run (a weaker deck gets more room for mistakes).
@export_range(0, 100) var bonus_confidence := 0
@export var dishes: PackedStringArray = []
## Cards drawn first in the first duel (a short dish). Empty = the SeasonDirector's tutorial_opening.
@export var opening: PackedStringArray = []
