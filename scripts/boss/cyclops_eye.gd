## CyclopsEye: one of the small eyes hanging under the Blind Cyclops.
##
## To the PLAYER it's a vein: it sits on physics layer 4 ("resources"),
## so the pick's swing finds it, and any air hit on a layer-4 thing pogos
## you up. That bounce lives in Player._perform_hit, so the eye gets the
## exact same bounce as an ore vein without copying any of that code, and
## the bounce is identical in every state (closed, open, charging...).
##
## WHY not `extends OreNode` (like the timed vein does)? OreNode is mostly
## about ORE: drops, pick tiers, the lock number, "spent" text. The eye
## would have had to switch all of that off again. It only needs three
## small promises the player already understands:
##   is_hittable()        -> can I be pogoed right now?
##   get_bounce_factor()  -> how hard (1 = normal)
##   take_hit(hit)        -> what happens when I'm hit
##
## THE CYCLE (the boss decides WHICH eye opens; the eye runs its own clock):
##   IDLE        lid closed (purple). Bounce only, no damage.
##   OPENING     lid opens (eye_open_anim_time).
##   OPEN        blue pupil follows you. Damageable. Closes after
##               open_time, or early after hits_to_close hits.
##   AGGRESSIVE  pupil snaps to the centre and charges (the telegraph).
##   ATTACKING   red ring for attack_time. Touching it staggers you.
##   -> back to IDLE, and tells the boss "my turn is over".
##   DYING       HP ran out: shakes and flashes for death_telegraph_time.
##   DEAD        the eyeball falls; only the stem is left (not hittable).
##
## Art: everything you see is a plain node under Visual (Ball, Iris, lids,
## Damage...). Swap any Polygon2D for a Sprite2D with the SAME NAME and the
## script keeps working, because it only moves/scales/tints those nodes.
class_name CyclopsEye
extends StaticBody2D

signal turn_finished(eye: CyclopsEye)
signal damaged(eye: CyclopsEye, amount: float)
signal died(eye: CyclopsEye)

enum State { IDLE, OPENING, OPEN, AGGRESSIVE, ATTACKING, DYING, DEAD }
const STATE_NAMES := ["closed", "opening", "OPEN", "CHARGING", "ATTACK", "dying", "dead"]

## Usually left empty: the boss hands every eye its own tuning file.
## An eye placed on its own (no boss) uses the default file.
@export var tuning: CyclopsTuning

@export_group("Look")
## The eyeball's white. A dim yellowish white, so the pure white hit
## flash stands out against it. (Set here, not on the Ball node, so every
## eye matches.)
@export var sclera_color: Color = Color(0.82, 0.77, 0.56)
@export var iris_color: Color = Color(0.25, 0.55, 1.0)
## The iris fades to this while charging.
@export var charge_color: Color = Color(1.0, 0.25, 0.2)
## How far the pupil can slide to look at you (px).
@export var look_distance: float = 9.0
## How quickly it follows you (higher = snappier).
@export var look_speed: float = 10.0
## How far the eyeball drops when it dies.
@export var fall_distance: float = 700.0
## Stem length (it grows straight DOWN from the eye). The boss sets it
## so it always reaches the floor, wherever you move the eye.
@export var stem_length: float = 150.0:
	set(v):
		stem_length = v
		if is_node_ready():
			_fit_stem()

var state: State = State.IDLE
var hp := 1.0

var _time_left := 0.0       # seconds left in the current state
var _hits_this_turn := 0
var _player: Node2D
var _knock_tween: Tween
var _flash: Polygon2D           # the white hit silhouette (made on first hit)
var _flash_tween: Tween
var _lid_tween: Tween
var _hazard: HazardArea
var _glow: Node2D              # the red charge glow (Visual/ChargeGlow)
var _shockwave: Line2D          # the thin ring that flies out on the burst
var _hazard_shape := CircleShape2D.new()

@onready var visual: Node2D = $Visual
@onready var iris: Node2D = $Visual/Iris
@onready var upper_lid: Node2D = $Visual/UpperLid
@onready var lower_lid: Node2D = $Visual/LowerLid
@onready var damage_look: Node2D = $Visual/Damage
@onready var lid_veins: Node2D = $Visual/LidVeins
@onready var ring: Node2D = $Ring
## Made in code if the scene has no "Stem" node (see _fit_stem).
var stem: Line2D
## The eyeball's size (tuning.eye_size). Every animation that changes the
## eyeball's scale returns to THIS instead of 1, so the size sticks.
var _base_scale := Vector2.ONE
var _own_shape := false


func _ready() -> void:
	add_to_group("cyclops_eyes")
	collision_layer = 8    # layer 4: resources = the pick finds it, pogo-able
	collision_mask = 0
	if tuning == null:
		tuning = load("res://tuning/cyclops/cyclops_default.tres")
	hp = tuning.eye_max_hp
	stem = get_node_or_null("Stem") as Line2D
	apply_size()
	# The red ring's hurt box. A HazardArea is the same "touching this
	# hurts" node the spikes and enemies use; kills = false means it only
	# staggers you. Made in code so every eye gets its OWN circle shape
	# (a shape saved in the scene would be shared by all four eyes).
	_hazard = HazardArea.new()
	_hazard.kills = false
	_hazard.active = false
	var cs := CollisionShape2D.new()
	cs.shape = _hazard_shape
	_hazard.add_child(cs)
	add_child(_hazard)
	ring.visible = false
	_build_telegraph_fx()
	if iris is Polygon2D:
		(iris as Polygon2D).color = iris_color
	var ball := get_node_or_null("Visual/Ball") as Polygon2D
	if ball:
		ball.color = sclera_color
	_set_lids(0.0)
	_refresh_damage_look()


## Eye size: the eyeball art (Visual) and the hit circle both scale by
## tuning.eye_size. The attack ring is NOT scaled (its size is its own
## value, attack_ring_radius).
func apply_size() -> void:
	_base_scale = Vector2.ONE * tuning.eye_size
	visual.scale = _base_scale
	var cs := $CollisionShape2D as CollisionShape2D
	if not _own_shape:
		# instances of one scene SHARE its shapes: take our own copy first,
		# or resizing one eye would resize all of them
		cs.shape = cs.shape.duplicate()
		_own_shape = true
	(cs.shape as CircleShape2D).radius = 28.0 * tuning.eye_size
	_fit_stem()


## The stalk the eye sits on. It grows from just under the eyeball DOWN
## to stem_length (into the floor). If the scene has no Stem node, one is
## made here; add your own Line2D or Sprite named "Stem" to replace it.
func _fit_stem() -> void:
	if not is_node_ready():
		return
	if stem == null:
		stem = Line2D.new()
		stem.name = "Stem"
		stem.width = 16.0
		var wc := Curve.new()
		wc.add_point(Vector2(0, 0.7))   # thinner at the eye...
		wc.add_point(Vector2(1, 1.0))   # ...thicker at the root
		stem.width_curve = wc
		stem.default_color = Color(0.42, 0.3, 0.42)
		stem.begin_cap_mode = Line2D.LINE_CAP_ROUND
		stem.end_cap_mode = Line2D.LINE_CAP_ROUND
		stem.z_index = -1
		add_child(stem)
		move_child(stem, 0)
	stem.visible = tuning.eye_stems
	stem.width = 16.0 * tuning.eye_size
	stem.points = PackedVector2Array([Vector2(0, 20.0 * tuning.eye_size), Vector2(0, stem_length)])


# ------------------------------------------------------------------ queries
func is_alive() -> bool:
	return state != State.DYING and state != State.DEAD


func is_idle() -> bool:
	return state == State.IDLE


## The player's pick checks this before hitting. Still bounceable while
## dying (the warning second), so the floor never vanishes without notice.
func is_hittable() -> bool:
	return state != State.DEAD


func get_bounce_factor(_tool_type: StringName) -> float:
	return 1.0


func can_be_damaged() -> bool:
	return state == State.OPEN or (state == State.AGGRESSIVE and tuning.damageable_while_charging)


func state_name() -> String:
	return STATE_NAMES[state]


## Seconds left in the current state (for the debug text).
func time_left() -> float:
	return maxf(_time_left, 0.0)


# ------------------------------------------------------------------ commands (the boss calls these)
## Start a turn: open, look at the player, and so on.
func open() -> void:
	if state != State.IDLE:
		return
	state = State.OPENING
	_hits_this_turn = 0
	_time_left = tuning.eye_open_anim_time
	_animate_lids(1.0, tuning.eye_open_anim_time)


## Shut right now, wherever it is in its turn (the main eye opening, a
## phase change). Doesn't count as finishing a turn.
func force_close() -> void:
	if not is_alive() or state == State.IDLE:
		return
	_end_attack()
	state = State.IDLE
	_animate_lids(0.0, 0.15)
	_reset_iris()


## Boss died: every eye still alive dies too (after a short warning).
func kill(telegraph: float = 0.4) -> void:
	if not is_alive():
		return
	_start_dying(telegraph)


# ------------------------------------------------------------------ the clock
func _physics_process(delta: float) -> void:
	_time_left -= delta
	match state:
		State.OPENING:
			if _time_left <= 0.0:
				state = State.OPEN
				_time_left = tuning.open_time
		State.OPEN:
			_look_at_player(delta)
			if _time_left <= 0.0:
				_go_aggressive()
		State.AGGRESSIVE:
			_update_charge(delta)
			if _time_left <= 0.0:
				_go_attack()
		State.ATTACKING:
			if _time_left <= 0.0:
				_finish_turn()
		State.DYING:
			# shake harder and flash faster as the end gets closer
			var k := 1.0 - clampf(_time_left / maxf(tuning.death_telegraph_time, 0.01), 0.0, 1.0)
			visual.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1.5 + 4.0 * k)
			var flash := fmod(_time_left, 0.16 - 0.1 * k) < 0.05
			visual.modulate = Color(2.0, 0.7, 0.7) if flash else Color.WHITE
			if _time_left <= 0.0:
				_fall()


func _go_aggressive() -> void:
	state = State.AGGRESSIVE
	_time_left = tuning.aggressive_time
	# A faint preview of the ring = "this is where it will hurt".
	ring.visible = true
	ring.scale = Vector2.ONE * tuning.attack_ring_radius
	ring.modulate = Color(1, 1, 1, 0.0)
	_pulse_phase = 0.0
	_glow.visible = true


var _pulse_phase := 0.0


## THE TELEGRAPH, built to be impossible to miss:
##   * the pupil snaps to the centre and swells (staring at you)
##   * a red glow grows behind the eye and throbs, slowly at first, then
##     faster and faster (k goes 0 -> 1 over aggressive_time)
##   * the eyeball itself turns red and trembles harder
##   * a faint ring shows WHERE the hit will land
## Then _go_attack() releases it all in one burst.
func _update_charge(delta: float) -> void:
	var k := 1.0 - clampf(_time_left / maxf(tuning.aggressive_time, 0.01), 0.0, 1.0)  # 0 -> 1
	iris.position = iris.position.lerp(Vector2.ZERO, 1.0 - exp(-25.0 * delta))
	iris.scale = Vector2.ONE * lerpf(1.0, 1.4, k)
	iris.modulate = Color.WHITE.lerp(charge_color * 1.6, k)
	visual.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0 * k * k
	# the heartbeat: pulse speed ramps up from 1/4 to full speed
	_pulse_phase += delta * TAU * tuning.charge_pulse_speed * lerpf(0.25, 1.0, k)
	var pulse := 0.5 + 0.5 * sin(_pulse_phase)        # 0..1
	# glow: fades in fast (sqrt), grows, and throbs
	var g := sqrt(k)
	# rgb above 1 = brighter than the colour itself (it's added like light)
	_glow.modulate = Color(1.8, 1.8, 1.8, tuning.charge_glow_strength * g * lerpf(0.5, 1.0, pulse))
	_glow.scale = Vector2.ONE * lerpf(0.6, 1.0, g) * lerpf(0.92, 1.08, pulse)
	# the eyeball (everything but the glow) goes red
	for c in [$Visual/Ball, $Visual/UpperLid, $Visual/LowerLid]:
		c.self_modulate = Color.WHITE.lerp(Color(1.6, 0.35, 0.3), tuning.charge_eye_tint * k * lerpf(0.7, 1.0, pulse))
	ring.modulate.a = tuning.ring_preview_alpha * g * lerpf(0.5, 1.0, pulse)


func _go_attack() -> void:
	state = State.ATTACKING
	_time_left = tuning.attack_time
	visual.position = Vector2.ZERO
	_clear_charge_look()
	# THE BURST: the ring pops out past its size and settles back, starting
	# over-bright (flash) and cooling to its normal red. A thin shockwave
	# keeps flying outward and fades, and the eye recoils.
	var R := tuning.attack_ring_radius
	var grow := maxf(tuning.attack_ring_grow_time, 0.01)
	ring.visible = true
	ring.scale = Vector2.ONE * R * 0.2
	var f := tuning.ring_burst_flash
	ring.modulate = Color(f, f * 0.6, f * 0.6, 1.0)
	var t := create_tween()
	t.tween_property(ring, "scale", Vector2.ONE * R * tuning.ring_burst_overshoot, grow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(ring, "scale", Vector2.ONE * R, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(ring, "modulate", Color.WHITE, 0.25)
	_shockwave.visible = true
	_shockwave.scale = Vector2.ONE * R * 0.5
	_shockwave.modulate = Color(f, f, f, 1.0)
	var sw := create_tween()
	sw.tween_property(_shockwave, "scale", Vector2.ONE * R * 1.8, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sw.parallel().tween_property(_shockwave, "modulate:a", 0.0, 0.35)
	sw.tween_callback(func(): _shockwave.visible = false)
	visual.scale = _base_scale * 1.25
	create_tween().tween_property(visual, "scale", _base_scale, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_hazard_shape.radius = R
	_hazard.active = true
	FX.shake(tuning.ring_burst_shake)


func _finish_turn() -> void:
	_end_attack()
	state = State.IDLE
	_animate_lids(0.0, 0.18)
	_reset_iris()
	turn_finished.emit(self)


func _end_attack() -> void:
	_hazard.active = false
	ring.visible = false
	visual.position = Vector2.ZERO
	visual.scale = _base_scale
	_clear_charge_look()


func _clear_charge_look() -> void:
	_glow.visible = false
	for c in [$Visual/Ball, $Visual/UpperLid, $Visual/LowerLid]:
		c.self_modulate = Color.WHITE


## The glow and the shockwave are made here if the scene doesn't have them.
## To use your own art: add a node named "ChargeGlow" under Visual (it's
## faded/scaled/pulsed by the script) and it will be used instead.
## The glow uses ADD blending, so it brightens what's behind it like light.
func _build_telegraph_fx() -> void:
	_glow = get_node_or_null("Visual/ChargeGlow") as Node2D
	if _glow == null:
		# a soft round glow: a radial gradient texture (hot centre, a strong
		# red band around the eyeball, fading to nothing at the edge)
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([Color(1, 0.4, 0.25, 1), Color(1, 0.12, 0.05, 0.9), Color(1, 0, 0, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		var size := int(28.0 * 2.0 * tuning.charge_glow_size)
		tex.width = size
		tex.height = size
		var spr := Sprite2D.new()
		spr.name = "ChargeGlow"
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_glow = spr
		visual.add_child(_glow)
		visual.move_child(_glow, 0)   # behind the eyeball
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.visible = false
	_shockwave = Line2D.new()
	_shockwave.name = "Shockwave"
	var ring_pts := PackedVector2Array()
	for i in 41:
		ring_pts.append(Vector2.from_angle(TAU * i / 40.0))
	_shockwave.points = ring_pts
	_shockwave.width = 0.04          # scaled up with the ring: ~4 px at radius 95
	_shockwave.default_color = Color(1, 0.6, 0.5)
	_shockwave.z_index = 5
	_shockwave.visible = false
	add_child(_shockwave)


func _reset_iris() -> void:
	iris.position = Vector2.ZERO
	iris.scale = Vector2.ONE
	iris.modulate = Color.WHITE


# ------------------------------------------------------------------ getting hit
func take_hit(hit: HitInfo) -> void:
	_knock(hit.direction)
	_feed_streak_and_chute(hit)
	if not can_be_damaged():
		return   # closed / attacking: it's just a stepping stone
	_take_damage(hit.damage * tuning.eye_hit_damage_multiplier, hit.direction, hit.is_crit, hit.is_perfect)


## Your secondary shot (C) hit it. Only hurts while it's open; a closed
## eye lets the shot fly past.
func take_shot(shot: Node) -> void:
	if not can_be_damaged():
		return
	var dir := 1.0
	if "direction" in shot and shot.direction.x != 0.0:
		dir = signf(shot.direction.x)
	_knock(dir)
	_take_damage(tuning.eye_shot_damage, dir, false, false)


func _take_damage(dmg: float, dir: float, crit: bool, perfect: bool) -> void:
	hp = maxf(0.0, hp - dmg)
	FX.damage_number(global_position + Vector2(-dir * 8, -40 - randf() * 20), int(round(dmg)), crit, perfect)
	damaged.emit(self, dmg)
	_refresh_damage_look()
	if hp <= 0.0:
		_start_dying(tuning.death_telegraph_time)
		return
	_hits_this_turn += 1
	if state == State.OPEN and tuning.hits_to_close > 0 and _hits_this_turn >= tuning.hits_to_close:
		_go_aggressive()


## The same rewards an ore vein gives: the streak (Combo) and a parachute
## top-up. Combo.register_vein() only says yes ONCE per set (per eye, until
## you land); the tuning lets every later hit count too.
func _feed_streak_and_chute(hit: HitInfo) -> void:
	var src := hit.source
	var refill := false
	if Combo.register_vein(self):
		refill = true
	else:
		if tuning.count_every_hit_in_combo:
			Combo.register_hit()
		refill = tuning.refill_chute_every_hit
	if refill and src and src.has_method("on_vein_yield"):
		src.on_vein_yield()


## Hit feedback. A hit on a CLOSED eye is a small knock (it's just a
## stepping stone). A hit that DAMAGES the eye gets the big treatment:
##   * WIGGLE: a quick burst of side-to-side shaking that dies down. Only
##     the position moves (no squash or tilt), so the eye keeps its shape.
##   * FLASH: a red silhouette for an instant, then a pure white
##     silhouette blinking on and off, the classic arcade "you hurt it"
##     signal. WHY a flat overlay instead of brightening the colours: a
##     solid shape reads instantly, even in the corner of your eye.
func _knock(dir: float) -> void:
	if state == State.DYING:
		return
	if _knock_tween:
		_knock_tween.kill()
	if not can_be_damaged():
		visual.position = Vector2(-dir * 5, 3)
		visual.modulate = Color(1.5, 1.3, 1.6)
		_knock_tween = create_tween()
		_knock_tween.tween_property(visual, "position", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_knock_tween.parallel().tween_property(visual, "modulate", Color.WHITE, 0.12)
		return
	if dir == 0.0:
		dir = 1.0
	var amp := tuning.hit_wiggle_strength
	var swings := maxi(tuning.hit_wiggle_swings, 1)
	var step := maxf(tuning.hit_wiggle_time, 0.05) / swings
	visual.modulate = Color.WHITE
	visual.position = Vector2(dir * amp, 0)   # shoved away from the hit
	_knock_tween = create_tween()
	# shake back and forth, each swing smaller
	for i in swings:
		var k := 1.0 - float(i + 1) / swings     # 1 -> 0
		var side := -dir if i % 2 == 0 else dir
		_knock_tween.tween_property(visual, "position", Vector2(side * amp * k, 0), step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_knock_tween.tween_property(visual, "position", Vector2.ZERO, 0.03)
	_blink()


func _blink() -> void:
	if _flash == null:
		_flash = Polygon2D.new()
		_flash.name = "HitFlash"
		var pts := PackedVector2Array()
		for i in 28:
			pts.append(Vector2.from_angle(TAU * i / 28.0) * 31.0)
		_flash.polygon = pts
		visual.add_child(_flash)   # last child = drawn on top of everything
	if _flash_tween:
		_flash_tween.kill()
	var white := Color(1, 1, 1, tuning.hit_flash_alpha)
	var on := maxf(tuning.hit_flash_on_time, 0.01)
	_flash_tween = create_tween()
	# 1) the red pop
	if tuning.hit_red_flash_time > 0.0:
		_flash.color = Color(tuning.hit_red_color, tuning.hit_flash_alpha)
		_flash.visible = true
		_flash_tween.tween_interval(tuning.hit_red_flash_time)
	# 2) the white blinks
	for i in maxi(tuning.hit_flash_blinks, 1):
		_flash_tween.tween_callback(func():
			_flash.color = white
			_flash.visible = true)
		_flash_tween.tween_interval(on)
		_flash_tween.tween_callback(func(): _flash.visible = false)
		_flash_tween.tween_interval(on)


func _refresh_damage_look() -> void:
	var hurt := hp <= tuning.eye_max_hp * tuning.damaged_look_at
	damage_look.visible = hurt
	lid_veins.visible = hurt


# ------------------------------------------------------------------ dying
func _start_dying(telegraph: float) -> void:
	_end_attack()
	state = State.DYING
	_time_left = telegraph
	_animate_lids(1.0, 0.1)   # eye wide open in panic
	iris.scale = Vector2.ONE * 0.6
	iris.modulate = Color(1, 0.5, 0.5)
	if _knock_tween:
		_knock_tween.kill()


func _fall() -> void:
	state = State.DEAD
	visual.position = Vector2.ZERO
	visual.modulate = Color.WHITE
	# set_deferred: we may be inside a physics callback, where Godot doesn't
	# allow switching collision on/off directly.
	$CollisionShape2D.set_deferred("disabled", true)
	var side := -1.0 if randf() < 0.5 else 1.0
	var t := create_tween().set_parallel(true)
	t.tween_property(visual, "position:y", fall_distance, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(visual, "position:x", side * 40.0, 0.9)
	t.tween_property(visual, "rotation", side * 2.5, 0.9)
	t.tween_property(visual, "modulate:a", 0.0, 0.35).set_delay(0.6)
	# the stem goes limp and dark: a dead background element
	if stem:
		t.tween_property(stem, "modulate", Color(0.45, 0.4, 0.45), 0.5)
		t.tween_property(stem, "rotation", side * 0.12, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	FX.shake(0.25)
	died.emit(self)


# ------------------------------------------------------------------ looks
func _look_at_player(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var want := (_player.global_position + Vector2(0, -24) - global_position).limit_length(look_distance)
	iris.position = iris.position.lerp(want, 1.0 - exp(-look_speed * delta))


## 0 = closed, 1 = open. The lids are two half-discs that squash toward
## the top and bottom of the eye.
func _set_lids(open_amount: float) -> void:
	var s := lerpf(1.0, 0.08, open_amount)
	upper_lid.scale.y = s
	lower_lid.scale.y = s


func _animate_lids(open_amount: float, time: float) -> void:
	if _lid_tween:
		_lid_tween.kill()
	var s := lerpf(1.0, 0.08, open_amount)
	_lid_tween = create_tween().set_parallel(true)
	_lid_tween.tween_property(upper_lid, "scale:y", s, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lid_tween.tween_property(lower_lid, "scale:y", s, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
