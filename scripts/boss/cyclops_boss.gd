## CyclopsBoss: the brain of the Blind Cyclops fight.
##
## THE SPLIT (why it's several scripts):
##   * the EYES and the MAIN EYE are the "musicians": each knows how to
##     open, look, charge, attack, get hurt and die.
##   * this script is the "conductor": it decides WHICH eye opens WHEN,
##     keeps the giant's HP, and switches phases. All the fight's rules
##     are here, in the order they happen, so this is the file to read.
##   * every number comes from `tuning` (a CyclopsTuning .tres), so you
##     tweak the fight in the Inspector without touching code.
##
## THE FIGHT:
##   PHASE 1  (HP above phase_2_at, 75%)
##       only the small eyes. The giant is a dark shape hiding behind the
##       rocks. One small eye at a time opens; hit it while it's open.
##   -> THE GIANT RISES: the rocks tumble, he grows out of the gloom
##       (closer + brighter), the camera pulls out and his name card shows.
##   PHASE 2  (HP above phase_3_at, 40%)
##       eyes keep taking turns. His head now searches for you, and the
##       nipples are bounce pads.
##   -> TRANSITION: every eye shuts, the floor glows red, spikes come up.
##   PHASE 3  (HP above phase_4_at, 25%)
##       eyes keep taking turns. Every main_eye_interval seconds the big
##       eye opens, all small eyes shut, and it fires volley_shots homing
##       shots. Shoot it (C, hold W) while bouncing on the closed eyes.
##       Enough damage (main_eye_damage_to_close) shuts it early.
##   -> a short roar.
##   PHASE 4  the big eye stays open and fires every phase_4_shot_interval.
##   DEAD     HP 0, or every small eye dead (all_eyes_dead_kills_boss).
##
## HIS HEAD (he's blind): it doesn't aim at you. Every so often he makes a
## new GUESS of where you are, using where you were a moment ago plus a
## random error, holds that guess, and slowly turns toward it. Hold +
## delay + error = it looks like searching, not tracking. (_update_head)
##
## The whole boss is one scene (elements/cyclops_boss.tscn), so you can
## drop it into any level from the Level Elements dock. Its origin is the
## middle of the arena floor's top surface.
class_name CyclopsBoss
extends Node2D

signal phase_changed(phase: Phase)
## Fired once when the giant dies. Later, a door / room transition can
## listen to this.
signal defeated

enum Phase { ONE, TO_TWO, TWO, TO_THREE, THREE, TO_FOUR, FOUR, DEAD }
const PHASE_NAMES := ["PHASE 1 (hiding)", "-> he rises", "PHASE 2", "-> spikes", "PHASE 3", "-> roar", "PHASE 4", "DEAD"]

@export var tuning: CyclopsTuning
## Shown on the HP bar and on the big name card when he rises.
@export var boss_name: String = "The Blind Cyclops"
## Optional small line under the name card (empty = none).
@export var boss_subtitle: String = ""
## The point his head turns around (his neck), in the Giant node's space.
@export var head_pivot: Vector2 = Vector2(0, -300)
## Off = the boss waits until something calls start_fight() (e.g. a
## trigger when you walk into the room, later).
@export var starts_active: bool = true
@export var show_hp_bar: bool = true
## The area the phase-change camera shows, relative to the boss's origin
## (the middle of the floor). The default fits the test arena wall to
## wall. If you paste the boss into a different room, set this to cover
## that room.
@export var arena_rect: Rect2 = Rect2(-768, -848, 1536, 864)

var hp := 1.0
var phase: Phase = Phase.ONE
var eyes: Array[CyclopsEye] = []

var _fighting := false
var _eye_timer := 0.0        # counts down to the next small eye opening
var _main_timer := 0.0       # phase 2: counts down to the next volley
var _p3_timer := 0.0         # phase 3: counts down to the next shot
var _volley_running := false
var _volley_damage := 0.0
var _last_eye: CyclopsEye
## A "ticket number" for running sequences (transitions, volleys). They
## wait a few seconds between steps; bumping this number cancels every
## sequence that's still waiting, because each one checks its ticket
## after every wait. Simple way to say "stop whatever you were doing".
var _seq := 0

var _hud: CanvasLayer
var _bar_fill: ColorRect
var _bar_chip: ColorRect
var _bar_bg: ColorRect
var _name_label: Label
var _debug_label: Label
var _chip_hp := 1.0
var _shown_hp := -1.0        # last HP the bar showed (to spot a hit)
var _chip_wait := 0.0        # the chip holds still this long after a hit
var _flash_left := 0.0       # the fill flashes white this long after a hit
var _bar_frame: ColorRect

@onready var main_eye: CyclopsMainEye = $GiantClip/Giant/HeadRig/MainEye
@onready var spike_floor: CyclopsSpikeFloor = $SpikeFloor
@onready var projectiles: Node2D = $Projectiles
## Everything that is the giant (body, head, main eye, nipples). It's
## moved/scaled/darkened as one piece to hide him and make him rise.
## Its parent GiantClip is a mask (clip_children): only the part of him
## inside its rectangle (the arena, above the floor) is drawn, so his
## sunk-in body never pokes out under the level.
@onready var giant: Node2D = get_node_or_null("GiantClip/Giant")
## The head, main eye and face: turned and shifted to "search" for you.
@onready var head_rig: Node2D = get_node_or_null("GiantClip/Giant/HeadRig")
## Rocks in front of the hiding giant; they tumble down when he rises.
## (Inside RocksClip, the same kind of mask as GiantClip.)
@onready var rocks: Node2D = get_node_or_null("RocksClip/Rocks")
## Optional: a second CyclopsSpikeFloor with points_down on, at the ceiling.
@onready var ceiling_spikes: CyclopsSpikeFloor = get_node_or_null("CeilingSpikes")

var _ceiling_tween: Tween
# the giant's pose, applied every frame in _apply_giant_pose()
var _reveal := 1.0           # 0 = hidden behind the rocks, 1 = fully out
var _dead_amount := 0.0      # 0 = alive, 1 = slumped
var _roar_offset := Vector2.ZERO
# head search (see _update_head)
var _clock := 0.0
var _heard: Array = []       # [time, position] pairs, oldest first
var _guess := Vector2.ZERO   # where he thinks you are (global)
var _look := Vector2.ZERO    # where his head is pointing now (global)
var _hold := 0.0
var _arena_cam: Camera2D
var _cam_seq := 0


func _ready() -> void:
	if tuning == null:
		tuning = load("res://tuning/cyclops/cyclops_default.tres")
	main_eye.tuning = tuning
	main_eye.damaged.connect(_on_main_eye_damaged)
	if show_hp_bar:
		_build_hud()
	if OS.has_feature("editor"):
		var panel := CyclopsTuningPanel.new()
		panel.boss = self
		add_child(panel)
	# Wait one frame so every eye in the level has finished its own _ready
	# (eyes you dragged in from the dock can be anywhere in the level).
	await get_tree().process_frame
	_gather_eyes()
	for n in get_tree().get_nodes_in_group("cyclops_nipples"):
		n.tuning = tuning
	if starts_active:
		start_fight()


## WHY a group instead of "my child nodes": the eyes add themselves to the
## "cyclops_eyes" group, so an eye you drop ANYWHERE in the level joins
## the fight. (One boss per level, so there's no confusion.)
func _gather_eyes() -> void:
	eyes.clear()
	for n in get_tree().get_nodes_in_group("cyclops_eyes"):
		var e := n as CyclopsEye
		if e == null:
			continue
		e.tuning = tuning
		e.hp = tuning.eye_max_hp
		# the stalk grows from the eye down into the floor (my origin = the
		# floor's top), plus a bit so it disappears behind the floor tiles
		e.stem_length = global_position.y - e.global_position.y + 48.0
		e.apply_size()
		e._refresh_damage_look()
		if not e.turn_finished.is_connected(_on_eye_turn_finished):
			e.turn_finished.connect(_on_eye_turn_finished)
			e.damaged.connect(_on_eye_damaged)
			e.died.connect(_on_eye_died)
		eyes.append(e)


func start_fight() -> void:
	_fighting = true
	hp = tuning.boss_max_hp * tuning.start_hp_fraction
	_chip_hp = hp
	_eye_timer = tuning.start_delay
	_main_timer = tuning.main_eye_first_delay
	# Testing: start_hp_fraction can drop you straight into a later phase.
	if hp <= tuning.boss_max_hp * tuning.phase_4_at:
		spike_floor.raised = 1.0
		_set_phase(Phase.FOUR)
		_p3_timer = tuning.main_eye_open_anim_time + 0.5
	elif hp <= tuning.boss_max_hp * tuning.phase_3_at:
		spike_floor.raised = 1.0
		_set_phase(Phase.THREE)
	elif hp <= tuning.boss_max_hp * tuning.phase_2_at:
		_set_phase(Phase.TWO)
	else:
		_set_phase(Phase.ONE)
	_set_revealed(phase != Phase.ONE, true)
	if spike_floor.raised >= 1.0:
		_move_respawn_above_eye(true)
	if phase == Phase.FOUR and tuning.ceiling_spikes_in_phase_4:
		_set_ceiling(true)


## Swap to another tuning file (the B panel's preset list). Everything
## that reads tuning gets the new one.
func set_tuning(t: CyclopsTuning) -> void:
	tuning = t
	main_eye.tuning = t
	for e in eyes:
		e.tuning = t
		e.apply_size()
	for n in get_tree().get_nodes_in_group("cyclops_nipples"):
		n.tuning = t


## TESTING: once the floor is spikes, the level's spawn point would drop
## you straight onto them. So the player's respawn point moves up above
## the left-most living eye (you appear there, open the parachute or
## pogo the eye). `now` = also move the player there right away.
func _move_respawn_above_eye(now: bool) -> void:
	if not tuning.respawn_above_eye:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("set_spawn_point"):
		return
	var best: CyclopsEye = null
	for e in eyes:
		if e.is_alive() and (best == null or e.global_position.x < best.global_position.x):
			best = e
	if best == null:
		return
	player.set_spawn_point(best.global_position + Vector2(0, -tuning.respawn_height_above_eye))
	if now:
		player.respawn()


# ======================================================================
#  EVERY FRAME
# ======================================================================
func _physics_process(delta: float) -> void:
	for sf in [spike_floor, ceiling_spikes]:
		if sf:
			sf.kills = tuning.spike_floor_kills
			sf.pop_velocity = tuning.spike_pop_velocity
			if sf.spike_height != tuning.spike_height:
				sf.spike_height = tuning.spike_height
	for n in get_tree().get_nodes_in_group("cyclops_nipples"):
		n.refresh()
	_update_head(delta)
	_apply_giant_pose()
	if _hud:
		_update_hud(delta)
	if not _fighting:
		return
	match phase:
		Phase.ONE:
			_run_small_eyes(delta)
		Phase.TWO:
			_run_small_eyes(delta)
			if tuning.main_eye_in_phase_2:
				_run_volleys(delta)
		Phase.THREE:
			_run_small_eyes(delta)
			_run_volleys(delta)
		Phase.FOUR:
			if tuning.phase_4_small_eyes_cycle:
				_run_small_eyes(delta)
			_run_phase_four(delta)


# ------------------------------------------------------------- small eyes
func _run_small_eyes(delta: float) -> void:
	if _volley_running:
		return   # the main eye is open: small eyes stay shut
	_eye_timer -= delta
	if _eye_timer > 0.0:
		return
	var busy := 0
	for e in eyes:
		if e.is_alive() and not e.is_idle():
			busy += 1
	if busy >= tuning.eyes_open_at_once:
		return
	var e := _pick_eye()
	if e == null:
		return
	e.open()
	_last_eye = e
	# if several may be open at once, don't open them all in the same frame
	_eye_timer = 0.4


func _pick_eye() -> CyclopsEye:
	var choices: Array[CyclopsEye] = []
	for e in eyes:
		if e.is_alive() and e.is_idle():
			choices.append(e)
	if tuning.never_same_eye_twice and choices.size() > 1:
		choices.erase(_last_eye)
	return null if choices.is_empty() else choices.pick_random()


func _close_small_eyes() -> void:
	for e in eyes:
		e.force_close()


func _on_eye_turn_finished(_eye: CyclopsEye) -> void:
	_eye_timer = maxf(_eye_timer, tuning.next_eye_delay)


func _on_eye_damaged(_eye: CyclopsEye, amount: float) -> void:
	damage_boss(amount * tuning.eye_damage_to_boss)


func _on_eye_died(_eye: CyclopsEye) -> void:
	_eye_timer = maxf(_eye_timer, tuning.next_eye_delay)
	if phase == Phase.DEAD:
		return
	if spike_floor.raised >= 1.0:
		_move_respawn_above_eye(false)   # that eye may have been the spawn
	for e in eyes:
		if e.state != CyclopsEye.State.DEAD:
			return
	# that was the last one
	if tuning.all_eyes_dead_kills_boss:
		damage_boss(hp)


# ------------------------------------------------------------- main eye
func _run_volleys(delta: float) -> void:
	if _volley_running:
		return
	_main_timer -= delta
	if _main_timer <= 0.0:
		_volley()


## Phase 2's main eye attack, step by step. `await _wait(...)` pauses this
## function for that many seconds while the game keeps running; it
## returns false if the sequence got cancelled meanwhile (phase change,
## shut early by damage), and then we just stop.
func _volley() -> void:
	var ticket := _new_ticket()
	_volley_running = true
	_volley_damage = 0.0
	_close_small_eyes()
	main_eye.open()
	if tuning.ceiling_spikes_in_phase_3 and phase == Phase.THREE:
		_set_ceiling(true)
	if not await _wait(tuning.main_eye_open_anim_time + tuning.volley_first_shot_delay, ticket):
		return
	for i in tuning.volley_shots:
		await main_eye.charge_and_fire(projectiles)
		if ticket != _seq:
			return
		if i < tuning.volley_shots - 1:
			if not await _wait(tuning.volley_shot_gap, ticket):
				return
	if not await _wait(tuning.volley_close_delay, ticket):
		return
	_end_volley()


func _end_volley() -> void:
	_new_ticket()   # cancels the volley if it's still waiting
	_volley_running = false
	main_eye.close()
	_set_ceiling(false)
	_main_timer = tuning.main_eye_interval
	_eye_timer = maxf(tuning.next_eye_delay, tuning.main_eye_open_anim_time)


func _on_main_eye_damaged(amount: float) -> void:
	if _volley_running and tuning.main_eye_damage_to_close > 0.0:
		_volley_damage += amount
		if _volley_damage >= tuning.main_eye_damage_to_close:
			FX.popup_text(main_eye.global_position + Vector2(0, -80), "!!", Color(1, 0.85, 0.4), 28)
			_end_volley()
	damage_boss(amount)


func _run_phase_four(delta: float) -> void:
	if not main_eye.is_open:
		main_eye.open()
	if main_eye.is_charging:
		return
	_p3_timer -= delta
	if _p3_timer <= 0.0:
		_p3_timer = tuning.phase_4_shot_interval
		main_eye.charge_and_fire(projectiles)


# ======================================================================
#  HP AND PHASES
# ======================================================================
## Anything that hurts the giant goes through here.
func damage_boss(amount: float) -> void:
	if phase == Phase.DEAD or not _fighting:
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		_die()
		return
	_check_phase()


func _check_phase() -> void:
	if phase == Phase.ONE and hp <= tuning.boss_max_hp * tuning.phase_2_at:
		_transition_to_two()
	elif phase == Phase.TWO and hp <= tuning.boss_max_hp * tuning.phase_3_at:
		_transition_to_three()
	elif phase == Phase.THREE and hp <= tuning.boss_max_hp * tuning.phase_4_at:
		_transition_to_four()


## PHASE 2: the giant rises from behind the rocks.
func _transition_to_two() -> void:
	var ticket := _new_ticket()
	_volley_running = false
	main_eye.close()
	_close_small_eyes()
	_set_phase(Phase.TO_TWO)
	var time := maxf(tuning.phase_2_transition_time, 0.2)
	_roar(time)
	_pull_camera_out(time + tuning.phase_camera_hold_after)
	_tumble_rocks(time * 0.6)
	# he grows out of the gloom: up, closer (bigger) and brighter, all
	# driven by the one number _reveal (see _apply_giant_pose)
	var t := create_tween()
	t.tween_property(self, "_reveal", 1.0, time).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if tuning.show_boss_title:
		get_tree().create_timer(tuning.boss_title_delay, false).timeout.connect(func():
			if is_inside_tree() and phase != Phase.DEAD:
				BossTitle.show_title(get_tree(), boss_name, boss_subtitle)
				FX.shake(0.25))
	if not await _wait(time, ticket):
		return
	_set_revealed(true, false)
	FX.shake(0.4)
	_set_phase(Phase.TWO)
	_main_timer = tuning.main_eye_first_delay
	_eye_timer = tuning.next_eye_delay
	_check_phase()   # a huge hit may already have gone past phase 3


## PHASE 3: the floor turns to spikes.
func _transition_to_three() -> void:
	var ticket := _new_ticket()
	_volley_running = false
	main_eye.close()
	_set_ceiling(false)
	_close_small_eyes()
	_set_phase(Phase.TO_THREE)
	_roar(tuning.phase_3_transition_time)
	_pull_camera_out(tuning.phase_3_transition_time + tuning.phase_camera_hold_after)
	# the floor warns you: red glow growing, spike tips poking up
	var t := create_tween()
	t.tween_property(spike_floor, "warning", 1.0, maxf(tuning.phase_3_transition_time, 0.01))
	if not await _wait(tuning.phase_3_transition_time, ticket):
		return
	var up := create_tween()
	up.tween_property(spike_floor, "raised", 1.0, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.parallel().tween_property(spike_floor, "warning", 0.0, 0.4)
	FX.shake(0.4)
	_move_respawn_above_eye(false)
	_set_phase(Phase.THREE)
	_main_timer = tuning.main_eye_first_delay
	_eye_timer = tuning.next_eye_delay
	_check_phase()   # a huge hit may already have gone past phase 4


## PHASE 4: a roar, then the main eye stays open.
func _transition_to_four() -> void:
	var ticket := _new_ticket()
	_volley_running = false
	main_eye.close()
	_set_ceiling(false)
	_close_small_eyes()
	_set_phase(Phase.TO_FOUR)
	_roar(tuning.phase_4_transition_time)
	_pull_camera_out(tuning.phase_4_transition_time + tuning.phase_camera_hold_after)
	if not await _wait(tuning.phase_4_transition_time, ticket):
		return
	if spike_floor.raised < 1.0:
		spike_floor.raised = 1.0
	_set_phase(Phase.FOUR)
	main_eye.open()
	if tuning.ceiling_spikes_in_phase_4:
		_set_ceiling(true)
	_p3_timer = tuning.main_eye_open_anim_time + 0.5
	_eye_timer = tuning.next_eye_delay


func _die() -> void:
	_new_ticket()
	_volley_running = false
	_set_phase(Phase.DEAD)
	main_eye.close()
	for e in eyes:
		e.kill(randf_range(0.3, 1.0))
	for p in projectiles.get_children():
		if p.has_method("pop"):
			p.pop()
	var t := create_tween()
	t.tween_property(spike_floor, "raised", 0.0, 1.0).set_delay(1.0)
	t.parallel().tween_property(spike_floor, "warning", 0.0, 0.3)
	_set_ceiling(false)
	_pull_camera_out(2.5)
	# he slumps: darker, sinks a little, head droops (see _apply_giant_pose)
	create_tween().tween_property(self, "_dead_amount", 1.0, 2.0).set_trans(Tween.TRANS_QUAD)
	FX.shake(0.6)
	FX.hitstop(0.2)
	FX.popup_text(main_eye.global_position + Vector2(0, -40), "%s FALLS" % boss_name.to_upper(), Color(1, 0.85, 0.5), 34)
	defeated.emit()


## Ceiling spikes out (with a short red warning first) or back in.
func _set_ceiling(on: bool) -> void:
	if ceiling_spikes == null:
		return
	if on and ceiling_spikes.raised >= 1.0:
		return
	if _ceiling_tween:
		_ceiling_tween.kill()
	_ceiling_tween = create_tween()
	if on:
		_ceiling_tween.tween_property(ceiling_spikes, "warning", 1.0, maxf(tuning.ceiling_spike_warning_time, 0.01))
		_ceiling_tween.tween_property(ceiling_spikes, "raised", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_ceiling_tween.parallel().tween_property(ceiling_spikes, "warning", 0.0, 0.3)
	else:
		_ceiling_tween.tween_property(ceiling_spikes, "warning", 0.0, 0.1)
		_ceiling_tween.parallel().tween_property(ceiling_spikes, "raised", 0.0, 0.35)


## THE PHASE CAMERA: glide out until the whole arena is on screen, stay
## there for `stay` seconds (counted from now), then glide back to the
## player's own camera.
## HOW: a second Camera2D (made here) takes over. It starts exactly where
## the player's camera is, eases to the arena, and on the way back it
## chases where the player's camera WILL be (worked out each frame from
## the player's position, the zoom and the level edges), then hands
## control back snapped to that same spot, so there's no second move.
## (WHY not just ask the player's camera where it is: a camera that isn't
## the active one stops updating, so it would report an old position.)
func _pull_camera_out(stay: float) -> void:
	if not tuning.phase_camera_enabled:
		return
	var player := get_tree().get_first_node_in_group("player")
	var pcam := player.get_node_or_null("Camera2D") as Camera2D if player else null
	if pcam == null:
		return
	_cam_seq += 1
	var my := _cam_seq
	if _arena_cam == null:
		_arena_cam = Camera2D.new()
		_arena_cam.name = "ArenaCamera"
		_arena_cam.top_level = true   # ignore my transform: positions are global
		add_child(_arena_cam)
	var cur := get_viewport().get_camera_2d()
	var from_pos := cur.get_screen_center_position() if cur else pcam.get_screen_center_position()
	var from_zoom := cur.zoom if cur else pcam.zoom
	_arena_cam.global_position = from_pos
	_arena_cam.zoom = from_zoom
	_arena_cam.make_current()
	# where to go: the arena rect's centre, zoomed so all of it fits
	var r := Rect2(global_position + arena_rect.position, arena_rect.size)
	var vp := get_viewport_rect().size
	var z := minf(vp.x / r.size.x, vp.y / r.size.y)
	var to_pos := r.get_center()
	var to_zoom := Vector2(z, z)
	var out := create_tween()
	out.tween_method(func(t: float):
		_arena_cam.global_position = from_pos.lerp(to_pos, t)
		_arena_cam.zoom = from_zoom.lerp(to_zoom, t),
		0.0, 1.0, tuning.phase_camera_out_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(maxf(stay, tuning.phase_camera_out_time), false).timeout
	if my != _cam_seq or not is_instance_valid(pcam):
		return
	var back := create_tween()
	back.tween_method(func(t: float):
		_arena_cam.global_position = to_pos.lerp(_player_cam_center(pcam), t)
		_arena_cam.zoom = to_zoom.lerp(pcam.zoom, t),
		0.0, 1.0, tuning.phase_camera_back_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	if my == _cam_seq and is_instance_valid(pcam):
		pcam.make_current()
		# jump the player's camera straight to its target (no smoothing
		# catch-up from its old, stale position)
		pcam.align()
		pcam.reset_smoothing()


## Where the player's camera centres the screen when it's settled: on
## the camera node (it rides on the player), pushed inside the level's
## edges (its limits) for the current zoom.
func _player_cam_center(pcam: Camera2D) -> Vector2:
	var c := pcam.global_position + pcam.offset
	var half := get_viewport_rect().size / pcam.zoom * 0.5
	if pcam.limit_enabled:
		c.x = _clamp_axis(c.x, pcam.limit_left, pcam.limit_right, half.x)
		c.y = _clamp_axis(c.y, pcam.limit_top, pcam.limit_bottom, half.y)
	return c


func _clamp_axis(v: float, lo: float, hi: float, half: float) -> float:
	if hi - lo <= half * 2.0:
		return (lo + hi) * 0.5   # level smaller than the screen: centre it
	return clampf(v, lo + half, hi - half)


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)


## The giant shakes and the camera rumbles. (It shakes _roar_offset, which
## is added on top of his pose, so it can run while he's rising.)
func _roar(time: float) -> void:
	FX.shake(0.35)
	var t := create_tween()
	var steps := int(maxf(time, 0.2) / 0.05)
	for i in steps:
		var k := 1.0 - float(i) / steps
		t.tween_property(self, "_roar_offset", Vector2(randf_range(-6, 6), randf_range(-3, 3)) * k, 0.05)
	t.tween_property(self, "_roar_offset", Vector2.ZERO, 0.05)


# ======================================================================
#  THE GIANT: hiding, rising, and his searching head
# ======================================================================
## Hidden (phase 1) or out. `instant` = no animation (start of the fight
## or a test start in a later phase).
func _set_revealed(on: bool, instant: bool) -> void:
	for n in get_tree().get_nodes_in_group("cyclops_nipples"):
		n.revealed = on
	if instant:
		_reveal = 1.0 if on else 0.0
		if rocks:
			rocks.visible = not on
	_apply_giant_pose()


## Every frame: puts the giant where _reveal / _dead_amount / the roar say.
## WHY one function computes it all (instead of tweening his position here
## and his colour there): several things move him at once (rising +
## roaring + dying), and adding them up in one place means they never
## fight over the same property.
func _apply_giant_pose() -> void:
	if giant == null:
		return
	var r := _reveal
	var s := lerpf(tuning.giant_hidden_scale, 1.0, r)
	giant.scale = Vector2(s, s)   # scales around his feet (the floor)
	giant.position = Vector2(0, tuning.giant_hidden_depth * (1.0 - r) + 40.0 * _dead_amount) + _roar_offset
	var dark := lerpf(tuning.giant_hidden_darkness, 0.0, r)
	dark = maxf(dark, 0.6 * _dead_amount)
	giant.modulate = Color(1, 1, 1).lerp(Color(0, 0, 0), dark)
	giant.modulate.a = 1.0


## The rocks in front of him fall away (down behind the floor), one after
## another, tilting as they go.
func _tumble_rocks(time: float) -> void:
	if rocks == null or not rocks.visible:
		return
	var kids := rocks.get_children()
	for i in kids.size():
		var rock := kids[i] as Node2D
		if rock == null:
			continue
		var t := create_tween()
		t.tween_interval(time * float(i) / maxf(kids.size(), 1) * 0.7)
		t.tween_callback(func(): FX.shake(0.15))
		t.tween_property(rock, "position:y", rock.position.y + 520.0, time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(rock, "rotation", randf_range(-0.25, 0.25), time * 0.6)
		t.parallel().tween_property(rock, "modulate:a", 0.0, time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(time + 0.1, false).timeout.connect(func(): rocks.visible = false)


## The searching head. He "hears" where you were head_hearing_delay
## seconds ago, makes a guess (plus some random error), HOLDS that guess
## for a random moment, then guesses again. The head eases toward the
## guess, so it drifts, settles, drifts again: searching, not aiming.
func _update_head(delta: float) -> void:
	if head_rig == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_clock += delta
	if player:
		_heard.append([_clock, player.global_position + Vector2(0, -24)])
	# forget what's older than we'll ever need
	while _heard.size() > 2 and _heard[1][0] < _clock - tuning.head_hearing_delay:
		_heard.pop_front()
	if _look == Vector2.ZERO:
		_look = head_rig.to_global(head_pivot) + Vector2(0, -100)
		_guess = _look
	if phase == Phase.DEAD or not tuning.head_search:
		# relax back to straight ahead (dead: droop)
		var rest := 0.12 if phase == Phase.DEAD else 0.0
		head_rig.rotation = lerpf(head_rig.rotation, rest, 1.0 - exp(-2.0 * delta))
		head_rig.position = head_rig.position.lerp(head_pivot - head_pivot.rotated(head_rig.rotation), 1.0 - exp(-2.0 * delta))
		main_eye.use_guess = false
		return
	_hold -= delta
	if _hold <= 0.0 and not _heard.is_empty():
		_hold = randf_range(tuning.head_hold_min, maxf(tuning.head_hold_min, tuning.head_hold_max))
		var heard: Vector2 = _heard[0][1]   # the oldest = delay seconds ago
		_guess = heard + Vector2.from_angle(randf() * TAU) * randf() * tuning.head_guess_error
	_look = _look.lerp(_guess, 1.0 - exp(-tuning.head_turn_speed * delta))
	# turn "where he looks" into a shift + tilt of the head, around the neck
	var neck := giant.to_global(head_pivot) if giant else global_position + head_pivot
	var d := _look - neck
	var shift := Vector2(
		clampf(d.x / 500.0, -1.0, 1.0) * tuning.head_max_shift_x,
		clampf((d.y + 250.0) / 400.0, -1.0, 1.0) * tuning.head_max_shift_y)
	var tilt := clampf(d.x / 600.0, -1.0, 1.0) * deg_to_rad(tuning.head_max_tilt)
	head_rig.rotation = tilt
	head_rig.position = head_pivot + shift - head_pivot.rotated(tilt)
	main_eye.use_guess = tuning.main_eye_looks_at_guess
	main_eye.guess_point = _look


# ------------------------------------------------------------- sequence helpers
func _new_ticket() -> int:
	_seq += 1
	return _seq


func _wait(seconds: float, ticket: int) -> bool:
	# `false` = the timer pauses when the game is paused
	await get_tree().create_timer(maxf(seconds, 0.0), false).timeout
	return ticket == _seq and is_inside_tree()


# ======================================================================
#  TESTING HELPERS (the B panel uses these)
# ======================================================================
func debug_set_hp_fraction(f: float) -> void:
	if phase == Phase.DEAD:
		return
	hp = maxf(tuning.boss_max_hp * f, 0.0)
	_chip_hp = hp
	_shown_hp = hp
	if hp <= 0.0:
		_die()
	else:
		_check_phase()


func debug_volley() -> void:
	if not _volley_running and phase != Phase.DEAD:
		_volley()


func debug_kill_random_eye() -> void:
	var alive := eyes.filter(func(e): return e.is_alive())
	if not alive.is_empty():
		alive.pick_random().kill(tuning.death_telegraph_time)


## B panel "Phase N" buttons: drop HP to just under that phase's line.
func debug_go_to_phase(n: int) -> void:
	var at: float = [1.0, tuning.phase_2_at, tuning.phase_3_at, tuning.phase_4_at][clampi(n - 1, 0, 3)]
	debug_set_hp_fraction(at - 0.01)


# ======================================================================
#  HUD: HP bar (bottom centre) + debug text (top right)
# ======================================================================
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)

	# THE HP BAR, back to front: a light frame, the dark background, the
	# "chip" (the damage you just did: it holds still for a moment, then
	# drains), and the red fill on top (which flashes white on each hit).
	var w := tuning.hp_bar_width
	var h := tuning.hp_bar_height
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(0.05, 0.03, 0.06, 0.9)
	_bar_bg.anchor_left = 0.5
	_bar_bg.anchor_right = 0.5
	_bar_bg.anchor_top = 1.0
	_bar_bg.anchor_bottom = 1.0
	_bar_bg.offset_left = -w * 0.5
	_bar_bg.offset_right = w * 0.5
	_bar_bg.offset_top = -30 - h
	_bar_bg.offset_bottom = -30
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.modulate.a = 0.0   # hidden until the giant shows himself
	root.add_child(_bar_bg)
	_bar_frame = ColorRect.new()
	_bar_frame.color = Color(0.85, 0.75, 0.6, 0.55)
	_bar_frame.position = Vector2(-2, -2)
	_bar_frame.size = Vector2(w + 4, h + 4)
	_bar_frame.show_behind_parent = true
	_bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar_frame)
	_bar_chip = ColorRect.new()
	_bar_chip.color = tuning.hp_bar_chip_color
	_bar_chip.size = Vector2(w - 6, h - 6)
	_bar_chip.position = Vector2(3, 3)
	_bar_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar_chip)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.75, 0.12, 0.2)
	_bar_fill.size = Vector2(w - 6, h - 6)
	_bar_fill.position = Vector2(3, 3)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar_fill)
	# little ticks where the phases change
	for f in [tuning.phase_2_at, tuning.phase_3_at, tuning.phase_4_at]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.75)
		tick.size = Vector2(2, h + 4)
		tick.position = Vector2(3 + (w - 6) * f - 1, -2)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar_bg.add_child(tick)

	_name_label = Label.new()
	_name_label.text = boss_name.to_upper()
	var ls := LabelSettings.new()
	ls.font_size = 32   # pixel font: 16, 32, 48 stay crisp
	ls.outline_size = 6
	ls.outline_color = Color.BLACK
	ls.font_color = Color(0.95, 0.87, 0.75)
	_name_label.label_settings = ls
	_name_label.position = Vector2(0, -40)
	_name_label.size = Vector2(w, 36)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_name_label)

	_debug_label = Label.new()
	var ds := LabelSettings.new()
	ds.font_size = 12
	ds.outline_size = 3
	ds.outline_color = Color.BLACK
	_debug_label.label_settings = ds
	_debug_label.anchor_left = 1.0
	_debug_label.anchor_right = 1.0
	_debug_label.offset_left = -300
	_debug_label.offset_right = -12
	_debug_label.offset_top = 10
	_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_debug_label)


func _update_hud(delta: float) -> void:
	var w := _bar_bg.size.x - 6
	var max_hp := maxf(tuning.boss_max_hp, 1.0)
	# a hit since last frame? -> flash the fill, and hold the chip still
	if _shown_hp >= 0.0 and hp < _shown_hp:
		_flash_left = tuning.hp_bar_flash_time
		_chip_wait = tuning.hp_bar_chip_hold
	_shown_hp = hp
	_bar_fill.size.x = w * clampf(hp / max_hp, 0.0, 1.0)
	_flash_left = maxf(_flash_left - delta, 0.0)
	_bar_fill.color = Color(1, 1, 1) if _flash_left > 0.0 else Color(0.75, 0.12, 0.2)
	# the chip: waits, then drains down to the real HP
	if _chip_hp <= hp:
		_chip_hp = hp
	elif _chip_wait > 0.0:
		_chip_wait -= delta
	else:
		_chip_hp = move_toward(_chip_hp, hp, max_hp * tuning.hp_bar_chip_drain * delta)
	_bar_chip.size.x = w * clampf(_chip_hp / max_hp, 0.0, 1.0)
	_bar_chip.color = tuning.hp_bar_chip_color
	# the whole bar (and his name) only shows once he's risen: in phase 1
	# he's a mystery. It fades in halfway through the rise.
	var show := _fighting and not (phase == Phase.ONE or (phase == Phase.TO_TWO and _reveal < 0.5))
	var target_a := 1.0 if show and phase != Phase.DEAD else 0.0
	var speed := 0.5 if phase == Phase.DEAD else 1.5
	_bar_bg.modulate.a = move_toward(_bar_bg.modulate.a, target_a, delta * speed)
	_bar_bg.visible = _bar_bg.modulate.a > 0.0

	_debug_label.visible = tuning.show_debug_text
	if not tuning.show_debug_text:
		return
	var lines := PackedStringArray()
	lines.append("%s   HP %d / %d" % [PHASE_NAMES[phase], ceili(hp), int(tuning.boss_max_hp)])
	if _volley_running:
		lines.append("main eye: VOLLEY  (%d / %d dmg to shut)" % [int(_volley_damage), int(tuning.main_eye_damage_to_close)])
	elif phase == Phase.THREE or (phase == Phase.TWO and tuning.main_eye_in_phase_2):
		lines.append("main eye opens in %.1f" % maxf(_main_timer, 0.0))
	elif phase == Phase.FOUR:
		lines.append("main eye: open, next shot %.1f" % maxf(_p3_timer, 0.0))
	for i in eyes.size():
		var e := eyes[i]
		var t := ""
		if e.state != CyclopsEye.State.IDLE and e.is_alive():
			t = " %.1f" % e.time_left()
		lines.append("eye %d: %s%s   hp %d" % [i + 1, e.state_name(), t, ceili(e.hp)])
	lines.append("B: boss tuning panel")
	_debug_label.text = "\n".join(lines)
