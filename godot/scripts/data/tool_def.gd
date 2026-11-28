class_name ToolDef
extends Resource
## A Kitchen Tool (GDD §6.4, LEVEL_DESIGN.md §4/§5): a run reward that stays for the whole run,
## unlike the per-duel Chef's Flow modifiers. One .tres per tool in res://data/tools/. What it
## does is coded by `id` in Duel (search "tool_" there); the number lives here for the Inspector.
## Only Apis holds Kitchen Tools; rivals never do.

@export var id := ""
@export var name := ""
## Icon name from res://assets/icons (tinted).
@export var icon := "buff"
## Pick card / tooltip text. "X" is replaced by `amount`.
@export_multiline var text := ""
## The tool's number (extra Restore, Pressure, Hype…).
@export var amount := 1.0


func describe() -> String:
	return text.replace("X", str(int(amount)) if is_equal_approx(amount, roundf(amount)) else str(amount))
