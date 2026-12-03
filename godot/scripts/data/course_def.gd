class_name CourseDef
extends Resource
## A district's run (LEVEL_DESIGN.md §2): a hand-authored spine of steps, each a small choice of
## encounter cards. One .tres per district in res://data/courses/. Walked by Course (pure logic),
## owned by the RunDirector node in main.tscn.

@export var id := ""
## District name shown on the Course Path ("Market Street").
@export var name := ""
@export var steps: Array[CourseStepDef] = []
