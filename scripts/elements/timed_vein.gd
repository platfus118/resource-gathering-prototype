## TimedVein: a copper vein that switches ON and OFF on a timer.
## While it's off it shrinks to a dark socket and can't be hit (no bounce),
## so you have to time your swing.
##
## The ring around it shows how long is left in the current phase. In the
## last `warn_time` seconds before switching off it flickers.
##
## It's an OreNode (same drops, same "once per set" rule); this script only
## adds the timer on top. That's what `extends OreNode` means: "everything
## OreNode does, plus this".
class_name TimedVein
extends OreNode

## Seconds it stays hittable.
@export_range(0.1, 20.0, 0.05) var on_time: float = 1.5
## Seconds it stays gone.
@export_range(0.1, 20.0, 0.05) var off_time: float = 1.5
## Shifts this vein's cycle (seconds). Two veins with on/off 1.5 and
## offsets 0 and 1.5 take turns.
@export_range(0.0, 20.0, 0.05) var time_offset: float = 0.0
## Starts flickering this many seconds before switching off.
@export_range(0.0, 2.0, 0.05) var warn_time: float = 0.35
## The countdown ring around the vein (off = only the flicker warns you).
@export var show_timer_ring: bool = false
@export var ring_color: Color = Color(1.0, 0.85, 0.4, 0.8)

var _clock := 0.0
var _on := true
var _phase_left := 0.0
var _phase_len := 1.0


func _ready() -> void:
	super()
	_clock = time_offset
	_update_phase(0.0)


func is_hittable() -> bool:
	return _on and super()


func _physics_process(delta: float) -> void:
	_update_phase(delta)


func _update_phase(delta: float) -> void:
	_clock += delta
	var cycle := on_time + off_time
	var c := fmod(_clock, cycle)
	var on := c < on_time
	_phase_len = on_time if on else off_time
	_phase_left = (on_time - c) if on else (cycle - c)
	if on != _on:
		_on = on
		_switch_look(on)
	if _on and _phase_left < warn_time:
		visual.modulate.a = 0.45 if fmod(_phase_left, 0.1) < 0.05 else 1.0
	elif _on:
		visual.modulate.a = 1.0
	queue_redraw()


func _switch_look(on: bool) -> void:
	var t := create_tween()
	if on:
		visual.modulate = Color(2, 2, 2)
		t.tween_property(visual, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(visual, "modulate", Color.WHITE, 0.15)
	else:
		t.tween_property(visual, "scale", Vector2.ONE * 0.4, 0.1)
		t.parallel().tween_property(visual, "modulate", Color(0.35, 0.35, 0.4, 0.6), 0.1)


func _draw() -> void:
	if not show_timer_ring:
		return
	# a ring that empties as the phase runs out (bright = on, dim = off)
	var r := radius + 9.0
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(0, 0, 0, 0.35), 3.0)
	var frac := clampf(_phase_left / _phase_len, 0.0, 1.0)
	var col := ring_color if _on else Color(ring_color, 0.3)
	draw_arc(Vector2.ZERO, r, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, col, 3.0)
