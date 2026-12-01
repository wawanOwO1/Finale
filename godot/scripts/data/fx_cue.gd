class_name FxCue
extends Resource
## One game moment's screen feel (FX_MASTERPLAN.md §3–4): how long the game freezes, how hard
## the screen shakes, whether it flashes or loses color. One .tres per moment in data/fx/,
## assigned to FxDirector in main.tscn. Tune it in the Inspector.
##
## Several cues in the same frame (a Serve fires dish_revealed + dish_served + confidence_lost)
## do not add up: FxDirector keeps the strongest value of each field.

## T0 micro, T1 hit, T2 big, T3 finisher. fx_check.gd keeps each tier inside its budget.
@export_enum("T0", "T1", "T2", "T3") var tier := 1
@export_group("Hitstop")
## Freeze, in real seconds (the game runs at HitStop.slow_scale meanwhile).
@export_range(0.0, 0.4, 0.01) var hitstop := 0.0
@export_group("Shake")
## Trauma added to Shake (0..1). Offset grows with trauma², so 0.5 is a quarter of the max.
@export_range(0.0, 1.0, 0.05) var trauma := 0.0
@export_group("Flash")
## Peak alpha of a full-screen flash (0 = none). Halved with Reduce Flashing.
@export_range(0.0, 1.0, 0.05) var flash := 0.0
@export var flash_color := Color.WHITE
## Fade-out of the flash, real seconds.
@export_range(0.02, 1.0, 0.01) var flash_time := 0.15
@export_group("Desaturate")
## Color drained from the whole screen (0 = none, 1 = gray).
@export_range(0.0, 1.0, 0.05) var desat := 0.0
## Seconds it stays drained before fading back over desat_fade.
@export_range(0.0, 5.0, 0.05) var desat_hold := 0.0
@export_range(0.05, 3.0, 0.05) var desat_fade := 0.4
@export_group("Camera")
## FOV punch-in of the stage camera (0.03 = 3% closer), springs back in punch_time.
@export_range(0.0, 0.15, 0.005) var zoom_punch := 0.0
@export_group("Particles")
## Burst kind from %FxHud: "crumbs", "steam", "sparks", "smoke", "shards", or "none".
@export_enum("none", "crumbs", "steam", "sparks", "smoke", "shards") var burst := "none"
## Second burst at the same spot (e.g. steam + sparks on a Perfect).
@export_enum("none", "crumbs", "steam", "sparks", "smoke", "shards") var burst_2 := "none"
## pixelfx sprite effect (assets/fx/pixelfx/) played at the same spot, on top of the particles.
@export_enum("none", "hit_spark", "crit_hit", "collect_burst", "poof", "smite", "firework_burst") var pixel_fx := "none"
## Extra size on the sprite's own pixel scale.
@export_range(0.25, 3.0, 0.05) var pixel_fx_size := 1.0
## Moves the sprite from the cue's spot, in HUD pixels (the rival's bar sits at the screen edge: push down).
@export var pixel_fx_offset := Vector2.ZERO
@export_group("Text")
## Manga sound word slammed near the hit ("BAM!"). Empty = none.
@export var word := ""
@export var word_color := Color("#fbf3e2")
@export_group("Stage")
## Crowd jumps together (0 = no reaction, 1 = big cheer).
@export_range(0.0, 1.0, 0.05) var crowd := 0.0
## Crack the hit side's Confidence bar.
@export var crack := false
@export_group("Sound")
## Audio.SFX key played with the cue ("" = none). When a cutscene holds the cue, the sound waits
## for the impact with it. Cues in the same frame play their own keys, each key once.
@export var sfx := ""
## Volume offset on top of the key's balance in Audio.GAIN_DB.
@export_range(-12.0, 6.0, 0.5) var sfx_db := 0.0
@export_group("Impact frame")
## Frames of two-tone ink/cream silhouette at the start of the hit (FX_MASTERPLAN.md §5.2). The 2nd
## frame is inverted. Each lasts at least 1/60 s and one drawn frame. T3 only. Reduce Flashing turns
## it into a short desaturate instead.
@export_range(0, 3) var impact_frames := 0
@export_group("Speed lines")
## FxLines mode: radial focus lines, horizontal dash lines, or a shockwave ring.
@export_enum("none", "radial", "horizontal", "ring") var lines := "none"
## Seconds on screen (held for 60%, then fading). The ring grows over this time.
@export_range(0.05, 2.0, 0.05) var lines_time := 0.4
@export_range(0.0, 1.0, 0.05) var lines_alpha := 0.7
@export_group("Chromatic split")
## R/B split at the screen edge, in px (0 = none). Fades over chroma_time.
@export_range(0.0, 16.0, 0.5) var chroma := 0.0
@export_range(0.05, 1.0, 0.05) var chroma_time := 0.25
