class_name EnemyDef
extends Resource
## A rival chef. One .tres per rival in res://data/enemies/.

@export var id := ""
@export var name := ""
@export var title := ""
## Shown in the Almanac once a duel with this rival ended (GRAND_DESIGN §6).
@export_multiline var gimmick := ""
@export var confidence := 30
## Grand final / boss duel: Boss appearance sting, and no battle theme (boss theme comes later).
@export var boss := false

@export_group("Run (LEVEL_DESIGN.md §3)")
## Tips the player earns for beating this rival.
@export_range(0, 200) var tips := 0
## "Learn their kitchen" (LEVEL_DESIGN.md §4.2): one card slot of the reward after beating
## this rival always comes from here, ingredients of their home cuisine.
@export var kitchen_pool: Array[CardDef] = []
## Run balance (LEVEL_DESIGN.md §5/§7): this rival's Pressure, the Spicy they apply and the
## Composure they gain × this.
## A run is 5 fights on one Confidence bar, so rivals hit softer than a one-off duel would.
@export_range(0.3, 1.5, 0.05) var pressure_scale := 1.0
## The Composure this rival gains × this, on top of pressure_scale. Lower it for a rival that
## walls (Élodie): their duels drag because Apis's Pressure keeps hitting Composure.
@export_range(0.2, 1.5, 0.05) var composure_scale := 1.0

@export_group("Cuisine (GDD §4.11)")
## Home cuisine: your dishes of it hit for less ("Seen it before"). Always public.
@export_enum("HOME", "BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS") var specialty := "HOME"
## The cuisine they never learned: your dishes of it hit harder and Stump them. "???" in the
## Almanac until you hit it once. HOME = no weakness.
@export_enum("HOME", "BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS") var weakness := "HOME"
## Pre-duel hint at the weakness (shown on the rival's HUD badge while it is still unknown).
@export_multiline var weakness_hint := ""
## Boss: below `phase2_at` of their Confidence the weakness switches to this. HOME = never.
@export_enum("HOME", "BREAKFAST", "HANDHELD", "COMFORT", "GRILL", "SWEETS") var weakness_phase2 := "HOME"
@export_range(0.0, 1.0, 0.05) var phase2_at := 0.5
## Élodie: after this many weakness hits she has "studied" it and it stops working. 0 = never.
@export_range(0, 10) var studies_weakness_after := 0
## Elites and the Boss come prepared: your run Reputation counts as an extra Specialty.
@export var knows_reputation := false

@export_group("Gimmicks (LEVEL_DESIGN.md §3)")
## Marco "Showtime": a Station whose stack survived this many of the rival's turn starts glows,
## and Serving it deals `showtime_bonus` extra Pressure. 0 = no Showtime.
@export_range(0, 5) var showtime_held := 0
@export_range(0, 30) var showtime_bonus := 6
## Élodie: at the start of her turn, if one of your Stations holds at least this many cards,
## you get Rattled `crowded_rattled`. 0 = off.
@export_range(0, 7) var crowded_station := 0
## The same check against Apis's Combo Stack Counter (GDD §4.9): this many cards or more held into
## her turn. Overcook caps a Counter at about 8, so keep it below that. 0 = off.
@export_range(0, 12) var crowded_counter := 0
@export_range(1, 5) var crowded_rattled := 1
## Bruno "Grill flare": every this many rival turns (phase 1 only) you get Burnt 1. 0 = off.
@export_range(0, 5) var flare_every := 0
## Phase 2 (below `phase2_at`, see Cuisine): extra Heat every rival turn, and Focus gained at
## the start of every rival turn. Either one (or `weakness_phase2`) makes the rival two-phased.
@export_range(0, 3) var phase2_heat := 0
@export_range(0, 3) var phase2_focus := 0

@export_group("Drafting AI (GRAND_DESIGN §3)")
## The rival's own deck. With a deck and an AI profile the rival drafts by the player's rules;
## without, it falls back to the intent pattern below.
@export var deck: DeckDef
## Recipe Books the rival has mastered (BookDef ids).
@export var books: PackedStringArray = ["basics"]
## Heat per turn (early rivals get less).
@export_range(1, 5) var max_heat := 3
## Cards drawn per turn.
@export_range(1, 8) var hand_size := 5
@export var ai: AiProfile
## Chef's Flow: Perfect Serves needed for each modifier (GRAND_DESIGN §5.4); the last repeats.
@export var flow_thresholds: PackedInt32Array = [3, 4, 5]

@export_group("Intent pattern (old)")
## Intents cycle in order. Used only when the rival has no deck/AI (tests, fallback).
@export var pattern: Array[IntentDef] = []


## True when the rival drafts with its own Kitchen (GRAND_DESIGN §3).
func drafts() -> bool:
	return deck != null and ai != null
