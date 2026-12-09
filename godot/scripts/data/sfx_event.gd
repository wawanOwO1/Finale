class_name SfxEvent
extends Resource
## One game sound built from layers (GDD §8): a transient, a body, a tail. Every play
## rolls a shared random pitch and each layer adds its own, so repeats never sound copy-pasted.
## One .tres per event in data/sfx/, listed in Audio.EVENTS. Tune it in the Inspector.
##   Audio.play_event("hit", {intensity = 0.8})
##   Audio.play_event("stack_note", {step = 3})   # 4th card on the Counter: 4th note of `ladder`

@export var layers: Array[SfxLayer] = []
## Level of the whole event, dB.
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0
## Random pitch shared by every layer, ± semitones.
@export_range(0.0, 12.0, 0.1) var pitch_semitones := 0.0
## The same event again within this many ms is skipped (a sweep of signals in one frame).
@export_range(0, 500) var cooldown_ms := 0
@export_group("Intensity")
## dB added at intensity 1 (0 at intensity 0): a 30-damage hit is louder than a 3.
@export_range(0.0, 12.0, 0.5) var intensity_db := 0.0
## Semitones added at intensity 1. Negative = heavier hits sound lower and bigger.
@export_range(-12.0, 12.0, 0.5) var intensity_semitones := 0.0
@export_group("Ladder")
## Musical steps inside one octave, semitones from the base note: `step` n plays ladder[n].
## Past the end it climbs on an octave up (major scale 0,2,4,5,7,9,11: step 7 is the next do).
## Empty = no ladder.
@export var ladder: PackedFloat32Array = []
@export_group("Music duck")
## Music dips by this many dB for `duck_time` seconds so the hit punches through (0 = none).
@export_range(0.0, 24.0, 0.5) var duck_db := 0.0
@export_range(0.0, 1.0, 0.01) var duck_time := 0.0


## Semitones for ladder step `step` (0 = first note).
func ladder_semitones(step: int) -> float:
	if ladder.is_empty() or step < 0:
		return 0.0
	var n := ladder.size()
	@warning_ignore("integer_division")
	return ladder[step % n] + 12.0 * float(step / n)
