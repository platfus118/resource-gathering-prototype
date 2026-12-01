## SpikedPotato: a static enemy. It sits on its spot, wobbles, and now and
## then scoots a little to one side and back. Touching it = flinch.
## Hitting it (pick or shot) squishes and stuns it for a moment, and an air
## hit pogos you off it like a vein.
##
## Everything it does is driven by time (sin waves), not physics, so it can
## never wander off a ledge or get stuck.
@tool
class_name SpikedPotato
extends Node2D

@export_group("Wiggle")
## Wobble speed (wobbles per second, roughly).
@export_range(0.0, 10.0, 0.1) var wiggle_speed: float = 2.2
## How far it rocks side to side, in degrees.
@export_range(0.0, 45.0, 1.0) var wiggle_degrees: float = 10.0
## How much it squashes and stretches while wobbling.
@export_range(0.0, 0.4, 0.01) var squish: float = 0.08

@export_group("Wander")
## How far from its spot it scoots (px). 0 = never moves.
@export_range(0.0, 200.0, 1.0) var wander_radius: float = 24.0
## Seconds between scoots.
@export_range(0.2, 10.0, 0.1) var wander_interval: float = 1.8
## How long a scoot takes.
@export_range(0.05, 3.0, 0.05) var wander_time: float = 0.5

@export_group("Hit")
## Seconds it freezes after being hit.
@export_range(0.0, 5.0, 0.05) var stun_time: float = 1.6

@export_group("Look")
@export var radius: float = 18.0:
	set(v):
		radius = v
		queue_redraw()
@export var body_color: Color = Color(0.72, 0.55, 0.32)
@export var spike_color: Color = Color(0.92, 0.9, 0.85)

var _t := 0.0
var _t_real := 0.0      # keeps running while stunned (for the stars)
var _offset := 0.0        # current sideways scoot
var _stun := 0.0
var _flash := 0.0
var _tween: Tween
@onready var _body: Node2D = get_node_or_null("Body")


func _ready() -> void:
	_t = randf() * 10.0   # so a row of potatoes doesn't wobble in sync
	if Engine.is_editor_hint():
		return
	_fit_shapes()
	_schedule_scoot()


## The collision circles follow `radius`, so resizing the art resizes the danger.
func _fit_shapes() -> void:
	if _body == null:
		return
	for cs in _body.find_children("*", "CollisionShape2D", true, false):
		var c := CircleShape2D.new()
		c.radius = radius + (6.0 if cs.get_parent() is HazardArea else 10.0)
		cs.shape = c


func _schedule_scoot() -> void:
	await get_tree().create_timer(wander_interval * randf_range(0.7, 1.3), false).timeout
	if not is_inside_tree():
		return
	if _stun <= 0.0 and wander_radius > 0.0:
		var target := randf_range(-wander_radius, wander_radius)
		_tween = create_tween()
		_tween.tween_property(self, "_offset", target, wander_time).set_trans(Tween.TRANS_SINE)
	_schedule_scoot()


func _process(delta: float) -> void:
	_t_real += delta
	_stun -= delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	if _stun <= 0.0:
		_t += delta
	# (only in the game: moving it in the editor would save the change)
	if _body and not Engine.is_editor_hint():
		_body.position = Vector2(_offset, -radius)
	queue_redraw()


func is_stunned() -> bool:
	return _stun > 0.0


## Pick hit: just a flash. It doesn't stop (only the shot stuns).
func on_pick_hit(_dir: float) -> void:
	_flash = 1.0


## Called by EnemyBody when the SHOT hits it: stunned (and pogo-able).
func on_hit(dir: float) -> void:
	_stun = stun_time
	_flash = 1.0
	if _tween:
		_tween.kill()
	_offset = clampf(_offset + dir * 8.0, -wander_radius - 8.0, wander_radius + 8.0)


func _draw() -> void:
	var stunned := _stun > 0.0 and not Engine.is_editor_hint()
	var wob := sin(_t * wiggle_speed * TAU * 0.5)
	var rot := deg_to_rad(wiggle_degrees) * wob
	var sq := 1.0 + squish * absf(wob)
	if stunned:
		sq = 0.75
	var center := Vector2(_offset, -radius * (2.0 - sq) * 0.5 - radius * 0.5)
	draw_set_transform(center, rot, Vector2(sq, 2.0 - sq))
	# spikes first (behind the body)
	for i in 10:
		var a := TAU * i / 10.0
		var d := Vector2.from_angle(a)
		var side := d.orthogonal() * 4.0
		draw_colored_polygon(PackedVector2Array([d * radius * 0.85 + side, d * (radius + 9.0), d * radius * 0.85 - side]), spike_color)
	var col := body_color.lerp(Color.WHITE, _flash)
	draw_circle(Vector2.ZERO, radius, col)
	# lumpy potato spots
	draw_circle(Vector2(-6, -5), 2.5, col.darkened(0.3))
	draw_circle(Vector2(7, 4), 2.0, col.darkened(0.3))
	# eyes: angry, or squeezed shut when stunned
	if stunned:
		draw_line(Vector2(-7, -2), Vector2(-2, -2), Color.BLACK, 2.0)
		draw_line(Vector2(2, -2), Vector2(7, -2), Color.BLACK, 2.0)
	else:
		draw_circle(Vector2(-5, -2), 2.5, Color.BLACK)
		draw_circle(Vector2(5, -2), 2.5, Color.BLACK)
		draw_line(Vector2(-9, -8), Vector2(-2, -5), Color.BLACK, 2.0)
		draw_line(Vector2(9, -8), Vector2(2, -5), Color.BLACK, 2.0)
	draw_set_transform(Vector2.ZERO)
	if stunned:
		StunStars.draw_on(self, center + Vector2(0, -radius - 12), _t_real)
