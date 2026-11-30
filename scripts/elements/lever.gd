## Lever: hit it with the SHOT (C) to flip it. It switches every node in
## `targets` (anything with a trigger() or toggle() function, like a
## SwitchOre).
##
## With TIMED switch ores (their on_time above 0, the default) the lever is
## a "kick": each shot switches them on and restarts their clock, and the
## handle springs back when they switch off, so you can see it's ready to
## be shot again. The timing lives on each ore (its on_time), not here.
##
## HOW TO CONNECT: select the Lever, and in the Inspector add entries to
## Targets, then pick the SwitchOre(s) in the node picker. In the editor a
## dotted line shows each connection, so you can see what a lever controls.
## (The Level Elements dock's "Lever + Switch Ore" button places a pair that
## is already connected.)
##
## It's on physics layer 5 ("shootables"): the shot finds it, the pick and
## the player's body ignore it.
@tool
class_name Lever
extends StaticBody2D

## The things this lever switches.
@export var targets: Array[NodePath] = []:
	set(v):
		targets = v
		queue_redraw()
## 0 = stays flipped until hit again. Above 0 = flips back by itself after
## this many seconds (a timed challenge: shoot, then hurry).
@export_range(0.0, 30.0, 0.1) var active_time: float = 0.0
## On at the start?
@export var starts_on: bool = false
@export var link_color: Color = Color(0.5, 0.85, 1.0, 0.8)

var is_on := false
var _back_timer := 0.0
var _handle_angle := -35.0
var _kick_time := 0.0   # > 0 = we're holding for timed targets


func _ready() -> void:
	collision_layer = 16   # layer 5: shootables
	collision_mask = 0
	if get_child_count() == 0 or not has_node("CollisionShape2D"):
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var r := RectangleShape2D.new()
		r.size = Vector2(26, 34)
		cs.shape = r
		cs.position = Vector2(0, -17)
		add_child(cs)
	is_on = starts_on
	_handle_angle = 35.0 if is_on else -35.0
	if not Engine.is_editor_hint() and is_on:
		# make sure the targets match a lever that starts on
		call_deferred("_start_on")


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()   # keeps the link lines following moved targets
		return
	var goal := 35.0 if is_on else -35.0
	_handle_angle = lerpf(_handle_angle, goal, 1.0 - exp(-20.0 * delta))
	if is_on and _kick_time > 0.0:
		# timed targets switch themselves off; just spring the handle back
		_back_timer -= delta
		if _back_timer <= 0.0:
			is_on = false
			_kick_time = 0.0
	elif is_on and active_time > 0.0:
		_back_timer -= delta
		if _back_timer <= 0.0:
			flip()
	queue_redraw()


func take_shot(_shot: Node) -> void:
	if _has_timed_targets():
		_kick()
	else:
		flip()


## Timed targets: switch them on (or restart them), and hold the handle
## down for as long as the longest one stays on.
func _kick() -> void:
	var longest := 0.0
	for path in targets:
		var n := get_node_or_null(path)
		if n and n.has_method("trigger"):
			n.trigger()
			if n.has_method("get_time_left"):
				longest = maxf(longest, n.get_time_left())
	var was_on := is_on
	is_on = true
	_kick_time = longest
	_back_timer = longest
	FX.shake(0.06)
	FX.popup_text(global_position + Vector2(0, -50), "ON" if not was_on else "RESET", link_color, 14)


func _has_timed_targets() -> bool:
	for path in targets:
		var n := get_node_or_null(path)
		if n and n.has_method("is_timed") and n.is_timed():
			return true
	return false


func flip() -> void:
	is_on = not is_on
	_back_timer = active_time
	_switch_targets()
	FX.shake(0.06)
	FX.popup_text(global_position + Vector2(0, -50), "ON" if is_on else "OFF", link_color, 14)


func _start_on() -> void:
	if _has_timed_targets():
		_kick()
	else:
		_switch_targets()


func _switch_targets() -> void:
	for path in targets:
		var n := get_node_or_null(path)
		if n and n.has_method("toggle"):
			n.toggle()


func _draw() -> void:
	# base
	draw_rect(Rect2(-12, -8, 24, 8), Color(0.35, 0.33, 0.38))
	# handle
	var tip := Vector2.from_angle(deg_to_rad(_handle_angle - 90.0)) * 26.0 + Vector2(0, -6)
	draw_line(Vector2(0, -6), tip, Color(0.55, 0.4, 0.25), 4.0)
	draw_circle(tip, 5.0, Color(0.4, 0.9, 0.5) if is_on else Color(0.9, 0.35, 0.3))
	# timer ring for timed levers
	var ring_len := _kick_time if _kick_time > 0.0 else active_time
	if is_on and ring_len > 0.0 and not Engine.is_editor_hint():
		draw_arc(Vector2(0, -20), 20, -PI * 0.5, -PI * 0.5 + TAU * clampf(_back_timer / ring_len, 0, 1), 24, link_color, 2.0)
	# link lines (editor only)
	if Engine.is_editor_hint():
		for path in targets:
			var n := get_node_or_null(path) as Node2D
			if n:
				draw_dashed_line(Vector2(0, -16), to_local(n.global_position), link_color, 1.5, 6.0)
