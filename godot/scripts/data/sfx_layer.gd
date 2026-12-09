class_name SfxLayer
extends Resource
## One layer of an SfxEvent: a pool of takes, its level, when it starts and how much it drifts.
## Each play picks a take from `streams` (never the same one twice in a row when there are more)
## and rolls its own pitch and volume, so no two plays sound identical.

## Takes of the same sound. One is picked per play.
@export var streams: Array[AudioStream] = []
## Level of this layer, dB on top of the event's volume.
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0
## Start this many real seconds after the event (layers that land a moment later: a tail, a second chop).
@export_range(0.0, 1.0, 0.005) var delay := 0.0
@export_group("Randomize")
## Random pitch for this layer, ± semitones, on top of the event's shared roll.
@export_range(0.0, 12.0, 0.1) var pitch_semitones := 0.0
## Random level, ± dB.
@export_range(0.0, 12.0, 0.5) var volume_jitter_db := 0.0
## Chance this layer plays at all (1 = every time).
@export_range(0.0, 1.0, 0.05) var chance := 1.0
## Random extra delay, 0..this many seconds (a hand that does not chop like a metronome).
@export_range(0.0, 0.2, 0.005) var delay_jitter := 0.0
@export_group("Scaling")
## Plays only when the event's intensity is at least this (0..1): a big hit adds the sub layer.
@export_range(0.0, 1.0, 0.05) var min_intensity := 0.0
## Follows the event's musical pitch (the combo ladder). Off = keeps its own pitch, e.g. a card
## slap under a rising note.
@export var follow_pitch := true
