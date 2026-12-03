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
##   PHASE 1  (HP above phase_2_at)
##       one small eye at a time opens; hit it while it's open. The floor
##       is a normal floor.
##   -> TRANSITION: every eye shuts, the floor glows red, spikes come up.
##   PHASE 2  (HP above phase_3_at)
##       eyes keep taking turns. Every main_eye_interval seconds the big
##       eye opens, all small eyes shut, and it fires volley_shots homing
##       shots. Shoot it (C, hold W) while bouncing on the closed eyes.
##       Enough damage (main_eye_damage_to_close) shuts it early.
##   -> a short roar.
##   PHASE 3  the big eye stays open and fires every phase_3_shot_interval.
##   DEAD     HP 0, or every small eye dead (all_eyes_dead_kills_boss).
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

enum Phase { ONE, TO_TWO, TWO, TO_THREE, THREE, DEAD }
const PHASE_NAMES := ["PHASE 1", "-> phase 2", "PHASE 2", "-> phase 3", "PHASE 3", "DEAD"]

@export var tuning: CyclopsTuning
@export var boss_name: String = "THE BLIND CYCLOPS"
## Off = the boss waits until something calls start_fight() (e.g. a
## trigger when you walk into the room, later).
@export var starts_active: bool = true
@export var show_hp_bar: bool = true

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

@onready var main_eye: CyclopsMainEye = $MainEye
@onready var spike_floor: CyclopsSpikeFloor = $SpikeFloor
@onready var projectiles: Node2D = $Projectiles
@onready var body_art: Node2D = get_node_or_null("Body")


func _ready() -> void:
	if tuning == null:
		tuning = load("res://tuning/cyclops_default.tres")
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
	if hp <= tuning.boss_max_hp * tuning.phase_3_at:
		spike_floor.raised = 1.0
		_set_phase(Phase.THREE)
		_p3_timer = tuning.main_eye_open_anim_time + 0.5
	elif hp <= tuning.boss_max_hp * tuning.phase_2_at:
		spike_floor.raised = 1.0
		_set_phase(Phase.TWO)
	else:
		_set_phase(Phase.ONE)
	if spike_floor.raised >= 1.0:
		_move_respawn_above_eye(true)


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
	spike_floor.kills = tuning.spike_floor_kills
	spike_floor.pop_velocity = tuning.spike_pop_velocity
	if _hud:
		_update_hud(delta)
	if not _fighting:
		return
	match phase:
		Phase.ONE:
			_run_small_eyes(delta)
			if tuning.main_eye_in_phase_1:
				_run_volleys(delta)
		Phase.TWO:
			_run_small_eyes(delta)
			_run_volleys(delta)
		Phase.THREE:
			if tuning.phase_3_small_eyes_cycle:
				_run_small_eyes(delta)
			_run_phase_three(delta)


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
	_main_timer = tuning.main_eye_interval
	_eye_timer = maxf(tuning.next_eye_delay, tuning.main_eye_open_anim_time)


func _on_main_eye_damaged(amount: float) -> void:
	if _volley_running and tuning.main_eye_damage_to_close > 0.0:
		_volley_damage += amount
		if _volley_damage >= tuning.main_eye_damage_to_close:
			FX.popup_text(main_eye.global_position + Vector2(0, -80), "!!", Color(1, 0.85, 0.4), 28)
			_end_volley()
	damage_boss(amount)


func _run_phase_three(delta: float) -> void:
	if not main_eye.is_open:
		main_eye.open()
	if main_eye.is_charging:
		return
	_p3_timer -= delta
	if _p3_timer <= 0.0:
		_p3_timer = tuning.phase_3_shot_interval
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


func _transition_to_two() -> void:
	var ticket := _new_ticket()
	_volley_running = false
	main_eye.close()
	_close_small_eyes()
	_set_phase(Phase.TO_TWO)
	_roar(tuning.phase_2_transition_time)
	# the floor warns you: red glow growing, spike tips poking up
	var t := create_tween()
	t.tween_property(spike_floor, "warning", 1.0, maxf(tuning.phase_2_transition_time, 0.01))
	if not await _wait(tuning.phase_2_transition_time, ticket):
		return
	var up := create_tween()
	up.tween_property(spike_floor, "raised", 1.0, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.parallel().tween_property(spike_floor, "warning", 0.0, 0.4)
	FX.shake(0.4)
	_move_respawn_above_eye(false)
	_set_phase(Phase.TWO)
	_main_timer = tuning.main_eye_first_delay
	_eye_timer = tuning.next_eye_delay
	_check_phase()   # a huge hit may already have gone past phase 3


func _transition_to_three() -> void:
	var ticket := _new_ticket()
	_volley_running = false
	main_eye.close()
	_close_small_eyes()
	_set_phase(Phase.TO_THREE)
	_roar(tuning.phase_3_transition_time)
	if not await _wait(tuning.phase_3_transition_time, ticket):
		return
	if spike_floor.raised < 1.0:
		spike_floor.raised = 1.0
	_set_phase(Phase.THREE)
	main_eye.open()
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
	if body_art:
		var b := create_tween()
		b.tween_property(body_art, "modulate", Color(0.4, 0.38, 0.42), 2.0)
		b.parallel().tween_property(body_art, "position:y", body_art.position.y + 40.0, 2.0).set_trans(Tween.TRANS_QUAD)
	FX.shake(0.6)
	FX.hitstop(0.2)
	FX.popup_text(main_eye.global_position + Vector2(0, -40), "%s FALLS" % boss_name, Color(1, 0.85, 0.5), 34)
	defeated.emit()


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(p)


## The giant shakes (the Body art node) and the camera rumbles.
func _roar(time: float) -> void:
	FX.shake(0.35)
	if body_art == null:
		return
	var base := body_art.position
	var t := create_tween()
	var steps := int(maxf(time, 0.2) / 0.05)
	for i in steps:
		var k := 1.0 - float(i) / steps
		t.tween_property(body_art, "position", base + Vector2(randf_range(-6, 6), randf_range(-3, 3)) * k, 0.05)
	t.tween_property(body_art, "position", base, 0.05)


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

	var w := 560.0
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(0.05, 0.03, 0.06, 0.85)
	_bar_bg.anchor_left = 0.5
	_bar_bg.anchor_right = 0.5
	_bar_bg.anchor_top = 1.0
	_bar_bg.anchor_bottom = 1.0
	_bar_bg.offset_left = -w * 0.5
	_bar_bg.offset_right = w * 0.5
	_bar_bg.offset_top = -34
	_bar_bg.offset_bottom = -22
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar_bg)
	# the white "chip" bar lags behind the red one, so you SEE how much a
	# hit took off
	_bar_chip = ColorRect.new()
	_bar_chip.color = Color(1, 0.95, 0.85)
	_bar_chip.size = Vector2(w - 4, 8)
	_bar_chip.position = Vector2(2, 2)
	_bar_bg.add_child(_bar_chip)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.75, 0.12, 0.2)
	_bar_fill.size = Vector2(w - 4, 8)
	_bar_fill.position = Vector2(2, 2)
	_bar_bg.add_child(_bar_fill)
	# little ticks where the phases change
	for f in [tuning.phase_2_at, tuning.phase_3_at]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.7)
		tick.size = Vector2(2, 12)
		tick.position = Vector2(2 + (w - 4) * f - 1, 0)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar_bg.add_child(tick)

	_name_label = Label.new()
	_name_label.text = boss_name
	var ls := LabelSettings.new()
	ls.font_size = 16
	ls.outline_size = 4
	ls.outline_color = Color.BLACK
	ls.font_color = Color(0.95, 0.85, 0.9)
	_name_label.label_settings = ls
	_name_label.position = Vector2(0, -24)
	_name_label.size = Vector2(w, 20)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	var w := _bar_bg.size.x - 4
	var f := clampf(hp / maxf(tuning.boss_max_hp, 1.0), 0.0, 1.0)
	_bar_fill.size.x = w * f
	# chip catches up after a short moment
	_chip_hp = move_toward(_chip_hp, hp, tuning.boss_max_hp * 0.6 * delta) if _chip_hp > hp else hp
	_bar_chip.size.x = w * clampf(_chip_hp / maxf(tuning.boss_max_hp, 1.0), 0.0, 1.0)
	_bar_bg.visible = _fighting
	if phase == Phase.DEAD:
		_bar_bg.modulate.a = move_toward(_bar_bg.modulate.a, 0.0, delta * 0.5)

	_debug_label.visible = tuning.show_debug_text
	if not tuning.show_debug_text:
		return
	var lines := PackedStringArray()
	lines.append("%s   HP %d / %d" % [PHASE_NAMES[phase], ceili(hp), int(tuning.boss_max_hp)])
	if _volley_running:
		lines.append("main eye: VOLLEY  (%d / %d dmg to shut)" % [int(_volley_damage), int(tuning.main_eye_damage_to_close)])
	elif phase == Phase.TWO or (phase == Phase.ONE and tuning.main_eye_in_phase_1):
		lines.append("main eye opens in %.1f" % maxf(_main_timer, 0.0))
	elif phase == Phase.THREE:
		lines.append("main eye: open, next shot %.1f" % maxf(_p3_timer, 0.0))
	for i in eyes.size():
		var e := eyes[i]
		var t := ""
		if e.state != CyclopsEye.State.IDLE and e.is_alive():
			t = " %.1f" % e.time_left()
		lines.append("eye %d: %s%s   hp %d" % [i + 1, e.state_name(), t, ceili(e.hp)])
	lines.append("B: boss tuning panel")
	_debug_label.text = "\n".join(lines)
