## Boomerang: a thrown tool. Flies out, slows at the far point, then homes
## back to the player wherever they are. Hits each thing once on the way
## out and once more on the way back.
##
## WHY its own node (not part of the player)? Once thrown it has its own
## life: its own position, timer and list of what it already hit. The player
## just creates it, and it reports back with catch_boomerang().
class_name Boomerang
extends Node2D

var item: ItemData
var thrower: Node2D
var power: float = 0.0          # 0..1 charge it was thrown with
var perfect: bool = false
var direction: float = 1.0

## Radius of the spinning hit circle.
var hit_radius: float = 22.0
## Spins per second.
var spin_speed: float = 4.0
## Small upward arc on the way out (pixels).
var arc_height: float = 18.0
## How close to the player counts as caught.
var catch_distance: float = 24.0
## Safety: if it somehow can't get back, it teleports home after this long.
var max_lifetime: float = 6.0

enum Phase { OUT, BACK }
var _phase: Phase = Phase.OUT
var _t := 0.0
var _life := 0.0
var _start := Vector2.ZERO
var _distance := 0.0
var _out_time := 0.3
var _vel := Vector2.ZERO
var _speed := 0.0
var _hit_out := {}
var _hit_back := {}
var _shape := CircleShape2D.new()


## The double-bladed head, shared with the player's in-hand drawing.
static func double_head_polygon(L: float, hs: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-2, L - hs.y * 0.8), Vector2(-hs.x, L - hs.y), Vector2(-hs.x - 2, L - hs.y * 0.5),
		Vector2(-hs.x, L), Vector2(-2, L - hs.y * 0.2),
		Vector2(2, L - hs.y * 0.2), Vector2(hs.x, L), Vector2(hs.x + 2, L - hs.y * 0.5),
		Vector2(hs.x, L - hs.y), Vector2(2, L - hs.y * 0.8)])


func _ready() -> void:
	_start = global_position
	_distance = lerpf(item.throw_min_distance, item.throw_max_distance, power)
	_out_time = lerpf(item.throw_out_time_min, item.throw_out_time_max, power)
	_shape.radius = hit_radius
	z_index = 5


func _physics_process(delta: float) -> void:
	_life += delta
	rotation += TAU * spin_speed * direction * delta
	queue_redraw()

	if _phase == Phase.OUT:
		_t += delta
		var k := clampf(_t / _out_time, 0.0, 1.0)
		# ease-out: leaves the hand fast, slows to a hang at the far point.
		var along := 1.0 - pow(1.0 - k, 2.0)
		global_position = _start + Vector2(direction * _distance * along, -sin(k * PI) * arc_height)
		_check_hits(_hit_out, direction)
		if k >= 1.0:
			_phase = Phase.BACK
	else:
		if not is_instance_valid(thrower):
			queue_free()
			return
		var goal := thrower.global_position + Vector2(0, -26)
		_speed = minf(_speed + item.return_accel * delta, item.return_speed)
		# Steer toward the player. The steering is strong, so it "magnetically"
		# follows you even when you run or jump around.
		var desired := (goal - global_position).normalized() * _speed
		_vel = _vel.lerp(desired, 1.0 - exp(-10.0 * delta))
		global_position += _vel * delta
		_check_hits(_hit_back, signf(_vel.x) if _vel.x != 0.0 else -direction)
		if global_position.distance_to(goal) < catch_distance or _life > max_lifetime:
			_caught()


func _check_hits(already: Dictionary, dir: float) -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 8   # layer 4 "resources"
	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var body: Object = result.collider
		if already.has(body) or not body.has_method("take_hit"):
			continue
		if body.has_method("is_hittable") and not body.is_hittable():
			continue
		already[body] = true
		var hit: HitInfo = thrower.roll_hit(item.tool_damage, power, perfect, dir)
		body.take_hit(hit)
		FX.shake(0.15 if not hit.is_crit else 0.3)
		FX.hitstop(0.025 if not hit.is_crit else 0.05)


func _caught() -> void:
	if is_instance_valid(thrower) and thrower.has_method("catch_boomerang"):
		thrower.catch_boomerang()
	queue_free()


func _draw() -> void:
	# Drawn centered on the handle so it spins around its middle.
	var L := item.handle_length
	var hs := item.head_size
	var off := Vector2(0, -L * 0.6)
	draw_rect(Rect2(Vector2(-2, 0) + off, Vector2(4, L)), item.handle_color)
	var head := double_head_polygon(L, hs)
	for i in head.size():
		head[i] += off
	draw_colored_polygon(head, item.color)
