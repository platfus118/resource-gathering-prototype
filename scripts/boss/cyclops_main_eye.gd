## CyclopsMainEye: the giant's own big eye, up on his face.
##
## Closed, it's just background: no collision at all, so shots and swings
## pass straight through. Open, it switches on physics layers 4 + 5:
##   * layer 5 ("shootables") = your secondary shot (C) finds it
##     -> take_shot(). This is the INTENDED way to hurt it: shoot upward
##        (hold W) while you keep bouncing on the small eyes below.
##   * layer 4 ("resources") = if you DO get up there, the pick hits it
##     and you pogo off it like a vein -> take_hit().
##
## It doesn't decide WHEN to open or shoot: the boss (cyclops_boss.gd) is
## the conductor and this is one of the musicians. That keeps all the
## phase/timing rules in one script you can read top to bottom.
class_name CyclopsMainEye
extends StaticBody2D

signal damaged(amount: float)

@export var tuning: CyclopsTuning

@export_group("Look")
@export var iris_color: Color = Color(0.25, 0.55, 1.0)
@export var charge_color: Color = Color(1.0, 0.2, 0.15)
@export var look_distance: float = 16.0
@export var look_speed: float = 6.0
## Where shots come out, relative to the eye's centre.
@export var muzzle_offset: Vector2 = Vector2(0, 10)

var is_open := false
var is_charging := false
var _player: Node2D
var _lid_tween: Tween
var _knock_tween: Tween

@onready var visual: Node2D = $Visual
@onready var iris: Node2D = $Visual/Iris
@onready var glow: Node2D = $Visual/ChargeGlow
@onready var upper_lid: Node2D = $Visual/UpperLid
@onready var lower_lid: Node2D = $Visual/LowerLid


func _ready() -> void:
	if tuning == null:
		tuning = load("res://tuning/cyclops_default.tres")
	collision_layer = 0
	collision_mask = 0
	if iris is Polygon2D:
		(iris as Polygon2D).color = iris_color
	glow.modulate.a = 0.0
	_set_lids(0.0)


func is_hittable() -> bool:
	return is_open


func get_bounce_factor(_tool_type: StringName) -> float:
	return 1.0


func open() -> void:
	if is_open:
		return
	is_open = true
	collision_layer = 8 | 16
	_animate_lids(1.0, tuning.main_eye_open_anim_time)
	FX.shake(0.2)


func close() -> void:
	is_charging = false
	glow.modulate.a = 0.0
	iris.modulate = Color.WHITE
	if not is_open:
		return
	is_open = false
	collision_layer = 0
	_animate_lids(0.0, tuning.main_eye_open_anim_time * 0.6)


## The telegraph + the shot: the iris tints red and a red glow swells for
## shot_charge_time, THEN the homing projectile comes out.
## `await main_eye.charge_and_fire(parent)` waits until it has fired.
## If the eye gets closed during the charge, the shot is cancelled.
func charge_and_fire(projectile_parent: Node) -> void:
	if not is_open:
		return
	is_charging = true
	var t := create_tween().set_parallel(true)
	var ct := maxf(tuning.shot_charge_time, 0.01)
	t.tween_property(glow, "modulate:a", 0.75, ct).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(glow, "scale", Vector2.ONE * 1.15, ct).from(Vector2.ONE * 0.6)
	t.tween_property(iris, "modulate", charge_color * 1.5, ct)
	await t.finished
	if not is_open or not is_charging or not is_inside_tree():
		return
	is_charging = false
	var p := CyclopsProjectile.new()
	p.tuning = tuning
	# position BEFORE add_child: the projectile aims at you in its _ready()
	p.position = projectile_parent.to_local(global_position + muzzle_offset)
	projectile_parent.add_child(p)
	# recoil: the glow flashes out and the eye kicks
	glow.modulate.a = 0.0
	iris.modulate = Color.WHITE
	visual.scale = Vector2(1.12, 0.9)
	create_tween().tween_property(visual, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	FX.shake(0.15)


## Your secondary shot (C) hit it.
func take_shot(shot: Node) -> void:
	if not is_open:
		return
	var dmg := tuning.main_eye_shot_damage
	FX.damage_number(global_position + Vector2(0, -60), int(round(dmg)))
	_knock(signf(shot.direction.x) if "direction" in shot else 0.0)
	damaged.emit(dmg)


## The pick hit it (you bounced all the way up here).
func take_hit(hit: HitInfo) -> void:
	if not is_open:
		return
	var dmg := hit.damage * tuning.main_eye_pick_damage_multiplier
	FX.damage_number(global_position + Vector2(-hit.direction * 8, -60), int(round(dmg)), hit.is_crit, hit.is_perfect)
	_knock(hit.direction)
	if tuning.count_every_hit_in_combo:
		Combo.register_hit()
	damaged.emit(dmg)


func _physics_process(delta: float) -> void:
	if not is_open:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	# While charging it stares straight out (centre), otherwise it tracks you.
	var want := Vector2.ZERO
	if not is_charging:
		want = (_player.global_position + Vector2(0, -24) - global_position).limit_length(look_distance)
	iris.position = iris.position.lerp(want, 1.0 - exp(-look_speed * delta))


func _knock(dir: float) -> void:
	if _knock_tween:
		_knock_tween.kill()
	visual.position = Vector2(-dir * 4, -6)
	visual.modulate = Color(2, 2, 2)
	_knock_tween = create_tween()
	_knock_tween.tween_property(visual, "position", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_knock_tween.parallel().tween_property(visual, "modulate", Color.WHITE, 0.15)


func _set_lids(open_amount: float) -> void:
	var s := lerpf(1.0, 0.08, open_amount)
	upper_lid.scale.y = s
	lower_lid.scale.y = s


func _animate_lids(open_amount: float, time: float) -> void:
	if _lid_tween:
		_lid_tween.kill()
	var s := lerpf(1.0, 0.08, open_amount)
	_lid_tween = create_tween().set_parallel(true)
	_lid_tween.tween_property(upper_lid, "scale:y", s, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_lid_tween.tween_property(lower_lid, "scale:y", s, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
