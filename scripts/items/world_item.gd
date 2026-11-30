## WorldItem: an item lying on the ground (a physics object).
##
## It knows WHICH item it is (`item`, an ItemData) and HOW MANY (`amount`).
## When the player presses Z nearby, it stops being physical and gets
## "vacuumed" toward the player, then hands itself to the inventory.
class_name WorldItem
extends RigidBody2D

const SCENE_PATH := "res://scenes/world_item.tscn"

@export var item: ItemData
@export var amount: int = 1
## Give hand-placed unique items (the greataxe, the pickaxe) an id here.
## Once picked up they won't reappear when you re-enter the scene.
@export var persistent_id: String = ""

@export_group("Vacuum")
## Starting speed toward the player.
@export var vacuum_start_speed: float = 120.0
## Speed gained per second (accelerating = feels like suction).
@export var vacuum_accel: float = 2600.0
## How close counts as "arrived".
@export var arrive_distance: float = 12.0
## The item flies around for AT LEAST this long before it's collected,
## even if you're standing right on it. Gives the suck animation time to read.
@export var min_vacuum_time: float = 0.32
## The first pop when the vacuum grabs the item (up and a bit sideways).
@export var pop_velocity: Vector2 = Vector2(110, -300)
## How hard it steers toward you: starts loose (swoopy arc), ends tight.
@export var homing_start: float = 2.0
@export var homing_end: float = 22.0

var _target: Node2D = null
var _speed := 0.0
var _vel := Vector2.ZERO
var _vac_time := 0.0
var _visual: Node2D


## Helper to create an item anywhere: WorldItem.spawn(log, 1, pos, level, vel)
## WHY a static function? Trees, the player (dropping) and later chests/
## enemies all spawn items. One function = one place to change how.
static func spawn(p_item: ItemData, p_amount: int, pos: Vector2, parent: Node, vel: Vector2 = Vector2.ZERO) -> WorldItem:
	var wi: WorldItem = load(SCENE_PATH).instantiate()
	wi.item = p_item
	wi.amount = p_amount
	wi.position = pos
	wi.linear_velocity = vel
	wi.angular_velocity = randf_range(-6, 6)
	# call_deferred: adding physics bodies while physics is running
	# (e.g. inside a hit) can error, so we add it at the end of the frame.
	parent.add_child.call_deferred(wi)
	return wi


func _ready() -> void:
	if persistent_id != "" and GameState.collected_pickups.has(persistent_id):
		queue_free()
		return
	add_to_group("world_item")
	_build_placeholder()


## Builds the collision shape + colored rectangle from the ItemData,
## so one world_item.tscn works for every item type.
func _build_placeholder() -> void:
	var size := item.world_size if item else Vector2(12, 12)
	var shape := RectangleShape2D.new()
	shape.size = size
	$CollisionShape2D.shape = shape

	if item and item.icon:
		var spr := Sprite2D.new()
		spr.texture = item.icon
		_visual = spr
	else:
		var poly := Polygon2D.new()
		var h := size * 0.5
		poly.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
		poly.color = item.color if item else Color.MAGENTA
		# darker outline-ish border
		var border := Polygon2D.new()
		var b := h + Vector2(1.5, 1.5)
		border.polygon = PackedVector2Array([Vector2(-b.x, -b.y), Vector2(b.x, -b.y), Vector2(b.x, b.y), Vector2(-b.x, b.y)])
		border.color = poly.color.darkened(0.55)
		border.show_behind_parent = true
		poly.add_child(border)
		_visual = poly
	add_child(_visual)


func set_highlight(on: bool) -> void:
	# brighten when the player is close enough to pick it up
	modulate = Color(1.35, 1.35, 1.2) if on else Color.WHITE


func is_vacuuming() -> bool:
	return _target != null


func vacuum_to(target: Node2D) -> void:
	_target = target
	_speed = vacuum_start_speed
	_vac_time = 0.0
	# Pop up and AWAY from the player first (anticipation), then get pulled in.
	var away := signf(global_position.x - target.global_position.x)
	if away == 0.0:
		away = 1.0 if randf() < 0.5 else -1.0
	_vel = Vector2(pop_velocity.x * away * randf_range(0.6, 1.2), pop_velocity.y * randf_range(0.8, 1.1))
	# Stop being physical: no collisions, we move it by hand now.
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0


func _physics_process(delta: float) -> void:
	if _target == null:
		return
	if not is_instance_valid(_target):
		queue_free()
		return
	_vac_time += delta
	var goal := _target.global_position + Vector2(0, -22)
	_speed += vacuum_accel * delta
	# Steering: blend current velocity toward "straight at the player".
	# Early on the blend is weak (the item keeps its pop and arcs), later it
	# is strong (it snaps in). That's what draws the swoopy curve.
	var t := clampf(_vac_time / min_vacuum_time, 0.0, 1.0)
	var homing := lerpf(homing_start, homing_end, t * t)
	var desired := (goal - global_position).normalized() * _speed
	_vel = _vel.lerp(desired, 1.0 - exp(-homing * delta))
	global_position += _vel * delta
	rotation += delta * 14.0
	var d := global_position.distance_to(goal)
	# shrink near the end of the flight
	_visual.scale = Vector2.ONE * lerpf(1.0, 0.4, t) * clampf(d / 40.0, 0.6, 1.0)
	if _vac_time >= min_vacuum_time and (d <= arrive_distance + _speed * delta or _vac_time > 1.5):
		_arrive()


func _arrive() -> void:
	var ok: bool = _target.collect(self)
	if ok:
		if persistent_id != "":
			GameState.collected_pickups[persistent_id] = true
		var label := item.display_name
		if amount > 1:
			label = "%d %s" % [amount, label]
		FX.popup_text(_target.global_position + Vector2(0, -60), "+" + label, Color(0.85, 1.0, 0.7), 16)
		queue_free()
	else:
		# didn't fit after all: become physical again and drop
		_target = null
		freeze = false
		collision_layer = 4
		collision_mask = 65   # world + painted platforms (layer 7)
		_visual.scale = Vector2.ONE
		linear_velocity = Vector2(randf_range(-60, 60), -150)
