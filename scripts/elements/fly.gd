## Fly: a moving enemy that travels between Point A and Point B.
##
## HOW TO SET IT UP: the Fly has two child markers, PointA and PointB.
## Select one in the Scene dock and drag it in the 2D view; the dotted line
## shows the route. The numbers in the Inspector set the rhythm:
##   hold at A -> travel -> hold at B -> travel back -> ...
##
## WHY markers instead of typing coordinates: you place the route with the
## mouse, it's visible, and it moves along when you move the whole Fly.
@tool
class_name Fly
extends Node2D

## Seconds it waits at each point.
@export_range(0.0, 10.0, 0.05) var hold_time: float = 0.6
## Travel speed between the points (px/s).
@export_range(10.0, 1500.0, 5.0) var speed: float = 140.0
## Smooth = slows down near each point. Off = constant speed, sharp turns.
@export var smooth: bool = true
## Seconds to wait before it starts moving (use it to put several flies
## out of step with each other).
@export_range(0.0, 10.0, 0.05) var start_delay: float = 0.0
## Seconds it freezes after being hit.
@export_range(0.0, 5.0, 0.05) var stun_time: float = 1.6

@export_group("Look")
@export var body_color: Color = Color(0.35, 0.3, 0.45)
@export var wing_color: Color = Color(0.8, 0.9, 1.0, 0.7)
@export var radius: float = 12.0

@onready var _a: Node2D = get_node_or_null("PointA")
@onready var _b: Node2D = get_node_or_null("PointB")
@onready var _body: Node2D = get_node_or_null("Body")

var _time := 0.0
var _stun := 0.0
var _flash := 0.0
var _facing := 1.0


func _ready() -> void:
	# In a level, open up this Fly's PointA/PointB ("Editable Children") so
	# you can drag THIS fly's route without changing every other fly.
	if Engine.is_editor_hint() and owner and owner == get_tree().edited_scene_root \
			and not owner.is_editable_instance(self):
		owner.set_editable_instance(self, true)
	if not Engine.is_editor_hint() and _a and _body:
		_body.position = _a.position


func _process(delta: float) -> void:
	queue_redraw()
	if _a == null or _b == null or _body == null:
		return
	if Engine.is_editor_hint():
		return   # in the editor it's just drawn at Point A
	_flash = maxf(0.0, _flash - delta * 5.0)
	_stun -= delta
	if _stun > 0.0:
		return
	_time += delta
	var prev := _body.position
	_body.position = _position_at(_time - start_delay)
	if absf(_body.position.x - prev.x) > 0.01:
		_facing = signf(_body.position.x - prev.x)


## Where the fly is at time t. The cycle is: hold A, go to B, hold B, go back.
## Working it out from the clock (instead of moving a bit every frame) means
## it can never drift: after N cycles it's exactly where it should be.
func _position_at(t: float) -> Vector2:
	var a := _a.position
	var b := _b.position
	if t <= 0.0:
		return a
	var travel := maxf(0.01, a.distance_to(b) / speed)
	var cycle := hold_time * 2.0 + travel * 2.0
	var c := fmod(t, cycle)
	if c < hold_time:
		return a
	c -= hold_time
	if c < travel:
		return a.lerp(b, _ease(c / travel))
	c -= travel
	if c < hold_time:
		return b
	c -= hold_time
	return b.lerp(a, _ease(c / travel))


func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x) if smooth else x


func is_stunned() -> bool:
	return _stun > 0.0


## Pick hit: just a flash. It doesn't stop (only the shot stuns).
func on_pick_hit(_dir: float) -> void:
	_flash = 1.0


func on_hit(dir: float) -> void:
	_stun = stun_time
	_flash = 1.0
	if _body:
		_body.position.x += dir * 6.0


func _draw() -> void:
	if _a == null or _b == null or _body == null:
		return
	if Engine.is_editor_hint():
		# the route, so you can see it while placing
		draw_dashed_line(_a.position, _b.position, Color(1, 0.8, 0.3, 0.8), 2.0, 8.0)
		draw_circle(_a.position, 4, Color(1, 0.8, 0.3))
		draw_circle(_b.position, 4, Color(1, 0.8, 0.3))
		draw_string(ThemeDB.fallback_font, _a.position + Vector2(6, -8), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.8, 0.3))
		draw_string(ThemeDB.fallback_font, _b.position + Vector2(6, -8), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.8, 0.3))
	var p := _a.position if Engine.is_editor_hint() else _body.position
	var t := Time.get_ticks_msec() / 1000.0
	var stunned := _stun > 0.0 and not Engine.is_editor_hint()
	# wings flap fast (they stop when stunned)
	var flap := 0.4 if stunned else absf(sin(t * 30.0))
	draw_set_transform(p + Vector2(0, sin(t * 4.0) * 2.0), 0.0, Vector2(_facing, 1))
	draw_colored_polygon(PackedVector2Array([Vector2(-2, -6), Vector2(-14, -6 - 12 * flap), Vector2(-4, -2)]), wing_color)
	draw_colored_polygon(PackedVector2Array([Vector2(2, -6), Vector2(10, -6 - 13 * flap), Vector2(4, -2)]), wing_color)
	draw_circle(Vector2.ZERO, radius, body_color.lerp(Color.WHITE, _flash))
	# little stinger + eye
	draw_colored_polygon(PackedVector2Array([Vector2(-radius + 2, -3), Vector2(-radius - 8, 0), Vector2(-radius + 2, 3)]), Color(0.95, 0.85, 0.4))
	draw_circle(Vector2(5, -3), 3.0, Color(1, 0.3, 0.25) if not stunned else Color(0.5, 0.5, 0.5))
	draw_set_transform(Vector2.ZERO)
	if stunned:
		StunStars.draw_on(self, p + Vector2(0, -radius - 8), t)
