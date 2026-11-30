## SwitchOre: a vein that only exists while it's switched ON by a Lever.
## Off = a faint ghost outline you can't hit. On = a normal copper vein.
##
## It doesn't know about levers at all: a lever just calls toggle() /
## set_active() on it. So anything (a button, a timer, a boss) could switch
## it later without changing this script.
class_name SwitchOre
extends OreNode

## Is it on when the level starts?
@export var starts_active: bool = false
@export var ghost_color: Color = Color(0.5, 0.85, 1.0, 0.5)

var active := false


func _ready() -> void:
	super()
	active = starts_active
	_apply(false)


func is_hittable() -> bool:
	return active and super()


func toggle() -> void:
	set_active(not active)


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	_apply(true)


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
