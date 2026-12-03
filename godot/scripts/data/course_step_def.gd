class_name CourseStepDef
extends Resource
## One step of a Course Path (LEVEL_DESIGN.md §2): the encounter cards the player picks from.
##
## Option syntax (one string per card):
##   "duel:<enemy id>"   a regular duel           "elite:<enemy id>"  an Elite duel
##   "boss:<enemy id>"   the boss (ends the run)   "duel:leftover"     the duels an earlier step
##                                                                     offered and you did not pick
##   "shop"  "event"  "practice"                    non-fight stops

## Shown above the cards ("Choose your next rival").
@export var title := ""
## The encounter cards of this step.
@export var options: PackedStringArray = []
## 0 = offer every option. N > 0 = draw N of them at random (seeded), following the course's
## non-fight rules (Course._draw).
@export_range(0, 5) var draw := 0
