## Shot: the secondary attack (C). A small spinning blade that flies in a
## straight line, flips levers and stuns enemies, and breaks on walls.
##
## WHY it checks with a physics query each frame (instead of an Area2D and
## signals): it moves fast (900 px/s = 7.5 px per physics tick at 120 Hz),
## and a query lets us test the whole stretch it travelled this frame, so
## it can never skip through a thin lever between two frames.
##
## What it reacts to:
##   * anything with a `take_shot(shot)` function (levers, enemies)
##   * the world layer (walls, floors): the blade breaks
## It flies through ore veins and trees on purpose: those are for the pick.
class_name Shot
extends Node2D

## Set by the Player when it spawns the shot.
var direction := Vector2.RIGHT
var speed := 900.0
var max_distance := 420.0
var shooter: Node = null

## Physics layers it looks at: 1 world + 5 shootables (+ 4 resources so it
## can stun enemies, which sit on layer 4 to be pogo-able).
const MASK_WORLD := 1
const MASK_TARGETS := 16 | 8

var _travelled := 0.0
var _hit := {}          # things already hit, so one shot hits each once
var _shape := CircleShape2D.new()
var _blade: Polygon2D


func _ready() -> void:
	_shape.radius = 7.0
	# Placeholder art: a little 4-point blade. Swap for a sprite any time.
	_blade = Polygon2D.new()
	_blade.color = Color(0.85, 0.95, 1.0)
	_blade.polygon = PackedVector2Array([Vector2(0, -9), Vector2(2.5, -2.5), Vector2(9, 0), Vector2(2.5, 2.5),
		Vector2(0, 9), Vector2(-2.5, 2.5), Vector2(-9, 0), Vector2(-2.5, -2.5)])
	add_child(_blade)
	z_index = 5


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	var space := get_world_2d().direct_space_state

	# 1) did we hit a wall on the way? (a ray covers the whole step)
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + step, MASK_WORLD)
	var wall := space.intersect_ray(ray)
	var end := global_position + step
	if not wall.is_empty():
		end = wall.position

	# 2) anything shootable along the way? (a fat "swept" circle test)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = Transform2D(0.0, global_position)
	query.motion = end - global_position
	query.collision_mask = MASK_TARGETS
	query.collide_with_areas = true
	for r in space.intersect_shape(query, 16):
		var c: Object = r.collider
		if c in _hit or not c.has_method("take_shot"):
			continue
		_hit[c] = true
		c.take_shot(self)

	global_position = end
	_travelled += step.length()
	_blade.rotation += delta * 30.0

	if not wall.is_empty():
		_break()
	elif _travelled >= max_distance:
		_fizzle()


func _break() -> void:
	FX.shake(0.03)
	set_physics_process(false)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.6, 1.6), 0.05)
	t.tween_property(self, "scale", Vector2.ZERO, 0.08)
	t.tween_callback(queue_free)


func _fizzle() -> void:
	set_physics_process(false)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.tween_callback(queue_free)
