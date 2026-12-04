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
@export var iris_color: Color = Color(0.32, 0.45, 0.62)
## He's blind: the pupil is a dim, milky grey instead of black...
@export var pupil_color: Color = Color(0.5, 0.53, 0.6)
## ...with a cloudy film over the iris (alpha = how cloudy; 0 = none).
@export var film_color: Color = Color(0.85, 0.88, 0.92, 0.3)
@export var charge_color: Color = Color(1.0, 0.2, 0.15)
@export var look_distance: float = 16.0
@export var look_speed: float = 6.0
## Where shots come out, relative to the eye's centre.
@export var muzzle_offset: Vector2 = Vector2(0, 10)

var is_open := false
## The boss sets this to where the giant GUESSES you are (he's blind), and
## the pupil looks there. Unset (use_guess false) = look at the player.
var guess_point := Vector2.ZERO
var use_guess := false
var is_charging := false
var _player: Node2D
var _lid_tween: Tween
var _knock_tween: Tween
var _flash: Polygon2D
var _flash_tween: Tween

@onready var visual: Node2D = $Visual
@onready var iris: Node2D = $Visual/Iris
@onready var glow: Node2D = $Visual/ChargeGlow
@onready var upper_lid: Node2D = $Visual/UpperLid
@onready var lower_lid: Node2D = $Visual/LowerLid


func _ready() -> void:
	if tuning == null:
		tuning = load("res://tuning/cyclops/cyclops_default.tres")
	collision_layer = 0
	collision_mask = 0
	if iris is Polygon2D:
		(iris as Polygon2D).color = iris_color
	var pupil := iris.get_node_or_null("Pupil") as Polygon2D
	if pupil:
		pupil.color = pupil_color
	_add_film()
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
		var at := guess_point if use_guess else _player.global_position + Vector2(0, -24)
		# to_local: the head turns and tilts, so "toward you" is measured in
		# the eye's own space
		want = to_local(at).limit_length(look_distance)
	iris.position = iris.position.lerp(want, 1.0 - exp(-look_speed * delta))


## Same hit feedback as the small eyes (and the same tuning values): a
## positional wiggle, a red silhouette, then white blinks.
func _knock(dir: float) -> void:
	if dir == 0.0:
		dir = 1.0 if randf() < 0.5 else -1.0
	if _knock_tween:
		_knock_tween.kill()
	var amp := tuning.hit_wiggle_strength
	var swings := maxi(tuning.hit_wiggle_swings, 1)
	var step := maxf(tuning.hit_wiggle_time, 0.05) / swings
	visual.position = Vector2(dir * amp, 0)
	_knock_tween = create_tween()
	for i in swings:
		var k := 1.0 - float(i + 1) / swings
		var side := -dir if i % 2 == 0 else dir
		_knock_tween.tween_property(visual, "position", Vector2(side * amp * k, 0), step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_knock_tween.tween_property(visual, "position", Vector2.ZERO, 0.03)
	_blink()


func _blink() -> void:
	if _flash == null:
		_flash = Polygon2D.new()
		_flash.name = "HitFlash"
		var pts := PackedVector2Array()
		for i in 32:
			pts.append(Vector2.from_angle(TAU * i / 32.0) * 48.0)
		_flash.polygon = pts
		visual.add_child(_flash)   # last child = on top
	if _flash_tween:
		_flash_tween.kill()
	var white := Color(1, 1, 1, tuning.hit_flash_alpha)
	var on := maxf(tuning.hit_flash_on_time, 0.01)
	_flash_tween = create_tween()
	if tuning.hit_red_flash_time > 0.0:
		_flash.color = Color(tuning.hit_red_color, tuning.hit_flash_alpha)
		_flash.visible = true
		_flash_tween.tween_interval(tuning.hit_red_flash_time)
	for i in maxi(tuning.hit_flash_blinks, 1):
		_flash_tween.tween_callback(func():
			_flash.color = white
			_flash.visible = true)
		_flash_tween.tween_interval(on)
		_flash_tween.tween_callback(func(): _flash.visible = false)
		_flash_tween.tween_interval(on)


## The milky film: a soft disc over the iris (made in code; it moves with
## the iris because it's the iris's child, drawn on top of the pupil).
func _add_film() -> void:
	if film_color.a <= 0.0 or iris.get_node_or_null("Film"):
		return
	var film := Polygon2D.new()
	film.name = "Film"
	film.color = film_color
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(Vector2.from_angle(TAU * i / 24.0) * 15.0)
	film.polygon = pts
	iris.add_child(film)
	# keep the shine on top of the film
	var shine := iris.get_node_or_null("Shine")
	if shine:
		iris.move_child(shine, -1)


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
