## CyclopsProjectile: the main eye's homing shot.
##
## HOW the homing works: it always flies forward at the same speed, but
## each frame it may turn its direction toward you by at most
## projectile_turn_rate degrees per second. A low turn rate = it swings
## wide and you can dodge by changing direction late; high = it sticks to
## you. (Steering the DIRECTION instead of pulling the position is what
## makes it curve nicely instead of snapping onto you.)
##
## Touching you = Player.take_damage (the stagger), like the red ring.
## Your shot (C) pops it (layer 5), and the pick pops it too (layer 4),
## which means in the air you pogo off it like a vein.
## It's built entirely in code (no .tscn), so it's one file to read.
class_name CyclopsProjectile
extends StaticBody2D

var tuning: CyclopsTuning
var direction := Vector2.DOWN

var _age := 0.0
var _player: Node2D
var _orb: Polygon2D
var _glow: Polygon2D
var _dead := false


func _ready() -> void:
	if tuning == null:
		tuning = load("res://tuning/cyclops/cyclops_default.tres")
	collision_mask = 0
	collision_layer = (16 if tuning.projectile_shootable else 0) | (8 if tuning.projectile_pogoable else 0)
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = tuning.projectile_radius
	cs.shape = shape
	add_child(cs)
	# placeholder art: a red glow with a hot core
	_glow = _disc(tuning.projectile_radius * 1.8, Color(1.0, 0.15, 0.1, 0.3))
	_orb = _disc(tuning.projectile_radius, Color(1.0, 0.35, 0.25))
	_disc(tuning.projectile_radius * 0.45, Color(1.0, 0.9, 0.8))
	z_index = 6
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player:
		direction = global_position.direction_to(_target())
	scale = Vector2.ONE * 0.2
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _disc(r: float, c: Color) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		pts.append(Vector2.from_angle(TAU * i / 16.0) * r)
	p.polygon = pts
	p.color = c
	add_child(p)
	return p


func _target() -> Vector2:
	return _player.global_position + Vector2(0, -20)   # the middle of the body


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	if _player and is_instance_valid(_player) and not (_player.has_method("is_dead") and _player.is_dead()):
		var want := global_position.direction_to(_target())
		var max_turn := deg_to_rad(tuning.projectile_turn_rate) * delta
		var ang := clampf(direction.angle_to(want), -max_turn, max_turn)
		direction = direction.rotated(ang)
		# touching the player? (body capsule ~11 px wide, so a simple
		# distance check is plenty)
		if global_position.distance_to(_target()) < tuning.projectile_radius + 14.0:
			if _player.has_method("take_damage"):
				_player.take_damage(global_position)
			pop()
			return
	global_position += direction * tuning.projectile_speed * delta
	_glow.scale = Vector2.ONE * (1.0 + 0.15 * sin(_age * 20.0))
	# out of time: fade away
	if _age > tuning.projectile_lifetime:
		_dead = true
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.2)
		t.tween_callback(queue_free)


func is_hittable() -> bool:
	return not _dead


func get_bounce_factor(_tool_type: StringName) -> float:
	return 1.0


func take_hit(_hit: HitInfo) -> void:
	pop()


func take_shot(_shot: Node) -> void:
	pop()


## Burst and disappear.
func pop() -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	FX.shake(0.06)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * 1.8, 0.07)
	t.parallel().tween_property(self, "modulate", Color(2, 1, 1, 0), 0.12)
	t.tween_callback(queue_free)
