## SwitchOre: a vein that only exists while it's switched ON by a Lever.
## Off = a faint ghost outline you can't hit. On = a normal copper vein.
##
## TIMED (the default): shooting the lever switches it on for `on_time`
## seconds, then it switches itself off again. It flickers for the last
## `warn_time` seconds (same warning as the timed vein). Shooting the lever
## again while it's on restarts the clock, and after it's off you can just
## shoot the lever again, so falling never locks you out.
##
## Set on_time to 0 for the old behaviour: the lever flips it on/off and it
## stays that way. (The permanent lever GATES planned for later will be
## their own element, so they won't change this one.)
##
## It doesn't know about levers at all: a lever just calls trigger() or
## toggle() on it. So anything (a button, a timer, a boss) could switch it
## later without changing this script.
class_name SwitchOre
extends OreNode

## Seconds it stays on after the lever is shot. 0 = stays on until the
## lever is shot again (a plain on/off switch).
@export_range(0.0, 30.0, 0.1) var on_time: float = 4.0
## Starts flickering this many seconds before switching off.
@export_range(0.0, 3.0, 0.05) var warn_time: float = 0.8
## Is it on when the level starts? (A timed one still runs out.)
@export var starts_active: bool = false
@export var ghost_color: Color = Color(0.5, 0.85, 1.0, 0.5)

var active := false
var _time_left := 0.0


func _ready() -> void:
	super()
	active = starts_active
	_time_left = on_time if active else 0.0
	_apply(false)


func is_hittable() -> bool:
	return active and super()


## What the lever calls. Timed: switch on (or restart the clock).
## Untimed: flip on/off.
func trigger() -> void:
	if is_timed():
		_time_left = on_time
		visual.modulate.a = 1.0
		set_active(true)
	else:
		toggle()


func is_timed() -> bool:
	return on_time > 0.0


## Seconds until it switches off (0 = off, or untimed). The lever reads
## this to spring back at the same moment.
func get_time_left() -> float:
	return _time_left if active and is_timed() else 0.0


func toggle() -> void:
	set_active(not active)


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	_apply(true)


func _physics_process(delta: float) -> void:
	if not active or not is_timed():
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		set_active(false)
	elif _time_left < warn_time:
		# same flicker as the timed vein: "about to go!"
		visual.modulate.a = 0.45 if fmod(_time_left, 0.1) < 0.05 else 1.0


func _apply(animate: bool) -> void:
	var target_mod := Color.WHITE if active else Color(1, 1, 1, 0.0)
	if animate:
		var t := create_tween()
		if active:
			visual.scale = Vector2.ONE * 0.5
			visual.modulate = Color(2, 2, 2, 1)
			t.tween_property(visual, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(visual, "modulate", target_mod, 0.15)
		if active:
			sparks.restart()
	else:
		visual.modulate = target_mod
	queue_redraw()


func _draw() -> void:
	if not active:
		# dashed ghost circle where the vein will appear
		var pts := 20
		for i in pts:
			if i % 2 == 0:
				var a0 := TAU * i / pts
				var a1 := TAU * (i + 1) / pts
				draw_arc(Vector2.ZERO, radius, a0, a1, 4, ghost_color, 2.0)
