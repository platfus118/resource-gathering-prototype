## CyclopsSpikeFloor: the arena floor turning into spikes in phase 2.
##
## Put it so its origin sits on the floor's top surface, in the middle;
## `width` is how wide the arena floor is. In the editor it shows a dashed
## red outline so you can see where it will be (it's invisible at the
## start of the fight).
##
## The boss drives it with two values:
##   warning (0..1)  the floor glows red and spike tips poke up (transition)
##   raised (0..1)   how far the spikes are up. Only at full height do
##                   they hurt.
## Tick points_down to use it as CEILING spikes: put its origin on the
## ceiling's bottom surface and the spikes hang down.
## @tool = the outline also draws inside the editor.
@tool
class_name CyclopsSpikeFloor
extends Node2D

## On = ceiling spikes (they hang down from the origin).
@export var points_down: bool = false:
	set(v):
		points_down = v
		_fit_area()
		queue_redraw()
@export var label: String = "SPIKE FLOOR (phase 2)":
	set(v):
		label = v
		queue_redraw()
@export var width: float = 1408.0:
	set(v):
		width = v
		_fit_area()
		queue_redraw()
## The boss overrides this with its tuning's spike_height.
@export_range(6, 128) var spike_height: float = 22.0:
	set(v):
		spike_height = v
		_fit_area()
		queue_redraw()
## Spike width (px). Smaller = more, thinner spikes.
@export_range(8, 64) var spike_width: float = 24.0:
	set(v):
		spike_width = v
		queue_redraw()
@export var color: Color = Color(0.85, 0.82, 0.9)
@export var warning_color: Color = Color(1.0, 0.15, 0.1)

## Set by the boss from its tuning.
var kills := true
var pop_velocity := 750.0

var warning := 0.0:
	set(v):
		warning = v
		queue_redraw()
var raised := 0.0:
	set(v):
		raised = v
		queue_redraw()

var _area: Area2D
var _shape := RectangleShape2D.new()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2   # player
	_area.monitorable = false
	var cs := CollisionShape2D.new()
	cs.shape = _shape
	_area.add_child(cs)
	add_child(_area)
	_fit_area()


func _fit_area() -> void:
	if _area == null:
		return
	_shape.size = Vector2(width, spike_height)
	(_area.get_child(0) as CollisionShape2D).position = Vector2(0, _d() * spike_height * 0.5)


## Which way the spikes grow: -1 = up (floor), +1 = down (ceiling).
func _d() -> float:
	return 1.0 if points_down else -1.0


func is_dangerous() -> bool:
	return raised >= 0.95


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _area == null:
		return
	if warning > 0.0:
		queue_redraw()   # the warning flickers
	if not is_dangerous():
		return
	for body in _area.get_overlapping_bodies():
		if body.has_method("is_dead") and body.is_dead():
			continue
		# The overlap list is updated once per physics step, so right after
		# a respawn (teleport) it can still list you. Double-check that the
		# feet really are down in the spikes.
		if not points_down and body.global_position.y < global_position.y - spike_height - 6.0:
			continue
		if points_down and body.global_position.y - 40.0 > global_position.y + spike_height + 6.0:
			continue   # (the player's head is ~40 px above its feet)
		if kills and body.has_method("die"):
			body.die()
		elif body.has_method("take_damage"):
			# Not lethal: hurt + pop back up into the fight. The pop happens
			# even while you're invincible, so you can't stand on spikes.
			body.take_damage(body.global_position + Vector2(0, 30 * -_d()))
			# floor: popped up; ceiling: knocked down, away from the spikes
			body.velocity.y = 300.0 if points_down else -pop_velocity


func _draw() -> void:
	var half := width * 0.5
	var d := _d()
	if Engine.is_editor_hint():
		# dashed outline: "the spikes will come out here"
		var c := Color(1, 0.3, 0.25, 0.8)
		var x := -half
		while x < half:
			draw_line(Vector2(x, d * spike_height), Vector2(minf(x + 10, half), d * spike_height), c, 2.0)
			x += 20
		draw_line(Vector2(-half, 0), Vector2(half, 0), c, 2.0)
		var ly := d * spike_height + (14.0 if points_down else -6.0)
		draw_string(ThemeDB.fallback_font, Vector2(-half + 6, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
		return
	if warning > 0.0:
		# a red glowing strip that flickers faster as the warning grows
		var flick := 0.6 + 0.4 * sin(Time.get_ticks_msec() * (0.01 + 0.03 * warning))
		var y6 := 0.0 if points_down else -6.0
		var y2 := 0.0 if points_down else -2.0
		draw_rect(Rect2(-half, y6, width, 6), Color(warning_color, 0.6 * warning * flick))
		draw_rect(Rect2(-half, y2, width, 2), Color(1, 0.8, 0.6, warning * flick))
	var h := spike_height * maxf(raised, warning * 0.25 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)))
	if h < 0.5:
		return
	var n := int(width / spike_width)
	var step := width / n
	for i in n:
		var a := Vector2(-half + i * step, 0)
		var b := a + Vector2(step, 0)
		var tip := Vector2(a.x + step * 0.5, d * h)
		var col := color.lerp(warning_color, 0.35 * warning)
		draw_colored_polygon(PackedVector2Array([a, tip, b]), col)
		draw_polyline(PackedVector2Array([a, tip, b]), col.darkened(0.45), 1.0)
