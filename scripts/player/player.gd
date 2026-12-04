## Player: movement, the charged chop attack, and picking things up.
##
## HOW TO TUNE: select the Player node in main.tscn (or open player.tscn)
## and look at the Inspector. Every @export var below shows up there,
## grouped into sections. Change values WHILE THE GAME RUNS and they apply
## live (turn on "Debug > Synchronize Script Changes" if needed... values
## edited in the Remote scene tree apply instantly).
##
## STRUCTURE (the order things happen every physics frame):
##   1. read input
##   2. timers (coyote, jump buffer)
##   3. horizontal movement (accel / decel)
##   4. gravity + jumping
##   5. move_and_slide()  <- Godot does the collision for us
##   6. attack state machine
##   7. visuals (squash/stretch, facing, tool swing)
## Visuals are LAST and never affect gameplay. That way you can replace the
## placeholder shapes with sprites/animations without breaking the feel.
class_name Player
extends CharacterBody2D

# ======================================================================
#  MOVEMENT TUNABLES
#  Units: pixels and seconds. "accel 2000" = gains 2000 px/s of speed per
#  second, so reaching max_speed 260 takes 260/2000 = 0.13s.
# ======================================================================
@export_group("Run")
@export var max_speed: float = 260.0
## How fast you reach max speed on the ground.
@export var ground_accel: float = 2000.0
## How fast you stop when you let go. Higher = less "ice skating".
@export var ground_decel: float = 2600.0
## Used when pressing the OPPOSITE direction. Higher = snappier turnaround.
@export var ground_turn_accel: float = 4200.0

@export_group("Air control")
## Air accel lower than ground = you commit to a jump but can still steer.
@export var air_accel: float = 1300.0
## Low air decel = you keep momentum when you let go mid-jump.
@export var air_decel: float = 500.0
@export var air_turn_accel: float = 2200.0

@export_group("Jump & gravity")
## Upward speed at jump start (negative = up in Godot).
@export var jump_velocity: float = -560.0
@export var gravity: float = 1700.0
## Falling faster than rising makes jumps feel less floaty.
@export var fall_gravity_multiplier: float = 1.7
## Near the top of the jump (while holding jump) gravity is reduced = a tiny
## "hang time", easier to aim landings and mid-air attacks.
@export var apex_gravity_multiplier: float = 0.55
## |vertical speed| below this counts as "at the apex".
@export var apex_threshold: float = 70.0
@export var max_fall_speed: float = 900.0
## Releasing jump early multiplies upward speed by this = short hops.
@export_range(0.0, 1.0) var jump_cut_multiplier: float = 0.45
## Grace time after walking off a ledge where you can still jump.
@export var coyote_time: float = 0.1
## If you press jump slightly BEFORE landing, the jump still happens.
@export var jump_buffer_time: float = 0.12
## Down + jump on a one-way platform drops you through it. This is how
## long that platform ignores you (long enough to clear its thickness).
@export var drop_through_time: float = 0.25

# ======================================================================
#  ATTACK TUNABLES
#  Timeline of one swing:
#   [hold: CHARGING] -> release -> [WINDUP delay] -> HIT! -> [RECOVERY]
#  While charging, the bar over your head fills. Once full there's a short
#  "perfect" window (bar flashes gold). Hold longer and power drains away.
# ======================================================================
@export_group("Attack: charge")
## Off = no charging: pressing attack goes straight into the windup
## (the anticipation pull-back) and every swing is a plain tap.
## The mine turns this off; the forest keeps it.
@export var charge_enabled: bool = true
## Seconds of holding to fill the bar.
@export var charge_time: float = 0.75
## Seconds the bar stays full = the "perfect release" window.
@export var perfect_window: float = 0.22
## Seconds over which the power drains after the perfect window.
@export var overcharge_decay_time: float = 0.8
## The lowest power can drain to (0..1).
@export_range(0.0, 1.0) var overcharge_min_power: float = 0.25
## Releases faster than this count as a quick tap (no charge).
@export var tap_threshold: float = 0.1
## A full charge multiplies damage by this.
@export var max_charge_damage_multiplier: float = 2.6
## Releasing in the perfect window always crits.
@export var perfect_release_always_crits: bool = true
## Movement speed multiplier while holding a charge.
@export_range(0.0, 1.0) var charge_move_multiplier: float = 0.45

@export_group("Attack: timing")
## The "weighty" pause between releasing and the hit landing.
@export var windup_time: float = 0.16
## Extra windup for a fully charged swing (bigger swing, bigger pause).
@export var windup_extra_at_full_charge: float = 0.06
## Time after the hit before you can act again.
@export var recovery_time: float = 0.22
## Movement multiplier during windup and recovery.
@export_range(0.0, 1.0) var swing_move_multiplier: float = 0.3
## While attacking in the air, falling gravity is multiplied by this
## (a little hang so air attacks feel controllable).
@export var air_attack_gravity_multiplier: float = 0.45

@export_group("Attack: damage")
## Damage with nothing in the hand slot.
@export var bare_hand_damage: float = 1.0
@export var bare_hand_reach: float = 32.0
@export_range(0.0, 1.0) var crit_chance: float = 0.12
@export var crit_multiplier: float = 1.8
## Random spread on damage, Maple Story style (0.1 = +-10%).
@export_range(0.0, 0.5) var damage_variance: float = 0.12

@export_group("Air bounce")
## Hitting something while airborne bounces you up (Maple-style pogo).
@export var bounce_enabled: bool = true
## Upward speed after a quick (uncharged) air hit.
@export var bounce_velocity: float = 480.0
## Extra upward speed for a fully charged air hit = bounce higher.
@export var bounce_charge_bonus: float = 360.0
## After a bounce (until you land), ALL gravity is multiplied by this.
## Lower = floatier bounces, more air time to line up the next hit.
@export var bounce_gravity_multiplier: float = 0.6
## While bouncing, falling uses this instead of fall_gravity_multiplier
## (so you don't plummet after the apex of a bounce).
@export var bounce_fall_gravity_multiplier: float = 1.25
## While CHARGING in the air you sink no faster than this (px/s).
## This is the "hover while charging" that makes mid-air charges possible.
@export var air_charge_max_fall_speed: float = 200.0
## Charging fills this much faster while airborne, so you can chain
## charged bounces up a column (1 = same speed as on the ground).
@export var air_charge_speed_multiplier: float = 1.6
## After a bounce, recovery is shortened by this multiplier so you can
## start charging the next hit sooner and chain up a column of ores.
@export_range(0.0, 1.0) var bounce_recovery_multiplier: float = 0.35

@export_group("Juice")
@export var hit_shake: float = 0.22
@export var crit_shake: float = 0.45
@export var hit_hitstop: float = 0.045
@export var crit_hitstop: float = 0.09
## Squash/stretch amount on jump and land.
@export var jump_stretch: Vector2 = Vector2(0.72, 1.3)
@export var land_squash: Vector2 = Vector2(1.35, 0.7)
## How fast the body springs back to normal shape.
@export var squash_return_speed: float = 14.0
## Lean into running, degrees.
@export var run_lean_degrees: float = 6.0

@export_group("Pickup")
## Holding the pickup key keeps vacuuming items, one every X seconds.
@export var pickup_repeat_interval: float = 0.12
@export var starting_hand_item: ItemData

@export_group("Parachute")
## Jump held while falling (or a new press in the air) opens it; let go
## to close it and dive. It drains while open.
## Fastest you fall with the canopy open.
@export var glide_fall_speed: float = 75.0
## How hard opening the canopy brakes a fast fall (px/s per second).
## High on purpose: from full fall speed (900) it catches you in ~0.15s.
@export var chute_brake: float = 6000.0
## Horizontal max speed multiplier while gliding. Below 1 = you drift
## slower sideways under the canopy, so it's a "come down safely" tool.
@export var glide_speed_multiplier: float = 0.7
## Landing with the canopy open never plops you, however far you fell.
@export var chute_prevents_plop: bool = true
## Fraction of a full canopy refilled by each vein that yields ore.
@export_range(0.0, 1.0) var chute_refill_per_vein: float = 0.18

@export_group("Parachute physics")
## On = the canopy is simulated: air drag pulls you toward the glide speed
## (so a fast fall gets a real "yank" when it opens), you keep and steer
## momentum instead of snapping to a speed, and the canopy swings to trail
## your motion. Off = the old simple brake.
@export var chute_physical: bool = true
## Seconds for the canopy to fill with air after opening. During this the
## drag ramps up from 0, so you keep falling for a moment, then get yanked.
@export var chute_deploy_time: float = 0.18
## Sideways push from left/right while gliding (px/s per second).
@export var chute_steer_accel: float = 700.0
## Fastest sideways drift under the canopy; air drag holds you there.
@export var chute_max_drift_speed: float = 190.0
## How hard the canopy swings toward where the air pushes it (spring).
@export var chute_swing_stiffness: float = 60.0
## Friction on the swing. Low = keeps rocking, high = settles at once.
@export var chute_swing_damping: float = 5.0
## How much the canopy follows the air flow (1 = fully trails your motion,
## 0.5 = half way: it stays mostly above you, like a real one).
@export_range(0.0, 1.0) var chute_tilt_follow: float = 0.55
## Most the canopy tilts away from straight up, in degrees.
@export var chute_max_tilt: float = 40.0
## How much the body leans along with the canopy (0 = stays upright).
@export_range(0.0, 1.0) var chute_body_lean: float = 0.35

@export_group("Pogo control (Hornet style)")
## Share of your sideways speed kept when you pogo (1 = all, 0.3 = most of it
## is killed, so the bounce goes UP, not along).
@export_range(0.0, 1.0) var bounce_horizontal_keep: float = 1.0
## Seconds after a pogo where left/right barely steer you (commitment).
@export var bounce_control_lock_time: float = 0.0
## Steering strength during that lock (0 = none, 1 = normal).
@export_range(0.0, 1.0) var bounce_air_control_multiplier: float = 1.0
## Seconds over which steering fades back in after the lock.
@export var bounce_control_ramp_time: float = 0.0
## Near the top of a bounce, gravity is multiplied by this: the "hold"
## at the apex (1 = no hold).
@export var bounce_apex_gravity_multiplier: float = 1.0
## Vertical speed below which a bounce counts as "at the top" (px/s).
@export var bounce_apex_threshold: float = 80.0
## Hitting an enemy that ISN'T stunned in the air gives only this small
## hop (px/s up), with no dash/jump refill. Stun it with the shot first for
## a full pogo.
@export var enemy_hop_velocity: float = 260.0

@export_group("Camera")
## Most the camera zooms out on a big climb (below 1 = zoom OUT so you see
## more of what's ahead). 1 = off.
@export var camera_apex_zoom: float = 0.78
## You must climb this high above where you left the ground (px) before
## the camera starts zooming out. A normal jump climbs about 100 px, so
## plain jumps don't move the camera.
@export var camera_zoom_start_height: float = 130.0
## Climbing this high (px) gives the full zoom out. In between, the zoom
## grows with the climb, so a small pogo = a little zoom, a chain = full.
@export var camera_zoom_full_height: float = 380.0
## Seconds to settle when zooming out (higher = slower, gentler).
@export var camera_zoom_out_time: float = 0.7
## Seconds it stays zoomed out after you land, before easing back in.
@export var camera_zoom_hold: float = 0.35
## Seconds to settle when zooming back in.
@export var camera_zoom_in_time: float = 0.9
## Zoom while talking to someone (above 1 = closer). 1 = off.
@export var camera_talk_zoom: float = 1.15

@export_group("Plop (falling)")
## A drop taller than this (px) is a hard landing: you plop flat, and some
## of the ore lying around that you haven't collected yet is destroyed.
## The first section of the tower is lower than this, so falls there are safe.
@export var hard_fall_height: float = 430.0
## Share of uncollected ore destroyed by a hard landing: at hard_fall_height,
## and at 3x that height or more.
@export_range(0.0, 1.0) var hard_fall_loss_min: float = 0.25
@export_range(0.0, 1.0) var hard_fall_loss_max: float = 0.6
## Lying flat after a plop for at least this long; then any move gets you up.
@export var plop_min_time: float = 0.45

@export_group("Movement tech")
## Jump reset: a bounce gives you back one air jump (found in the tower).
## Dash: a quick horizontal burst, once per airtime, refilled by a bounce.
@export var dash_speed: float = 620.0
@export var dash_time: float = 0.14

@export_group("Misc")
## Falling below this Y respawns you.
@export var kill_y: float = 1500.0
## Touching the ground refills the parachute (the test level uses this;
## in the tower only camps refill it).
@export var refill_chute_on_land: bool = false
## Off = hard landings never plop you.
@export var plop_enabled: bool = true

# ======================================================================
#  TUNING RESOURCE
#  Drop a MovementTuning .tres here and its values replace the ones above
#  when the level starts (see movement_tuning.gd for why). Leave it empty
#  and the Player uses its own values, exactly like before.
# ======================================================================
@export_group("Tuning")
@export var tuning: MovementTuning

# ======================================================================
#  SECONDARY SHOT (C): a small blade thrown straight ahead, or straight
#  up while holding Up/W. It flips levers and stuns enemies. It never
#  runs out, it just has a cooldown.
# ======================================================================
@export_group("Secondary shot")
@export var shot_enabled: bool = true
@export var shot_speed: float = 900.0
@export var shot_range: float = 420.0
@export var shot_cooldown: float = 1.0
## A short anticipation before the blade leaves your hand (like the pick's
## windup, but shorter). Up/W is read when it fires, so you can still aim.
@export var shot_windup: float = 0.07

# ======================================================================
#  DEATH: painted spike tiles (and the Spikes element) kill you. You fly
#  off screen like a ragdoll, then a prompt asks you to press R.
# ======================================================================
@export_group("Death")
## The launch when you die (x away from where you were facing, y up).
@export var death_launch: Vector2 = Vector2(220, 560)
## Spin speed while flying off (degrees per second).
@export var death_spin: float = 720.0
## Seconds before the "press R" prompt appears.
@export var death_prompt_delay: float = 0.6
## Physics layer bit of the paintable spike tiles (layer 8).
const SPIKE_TILE_BIT := 128

# ======================================================================
#  FLINCH: what "damage" does for now (there is no HP yet).
#  Getting hurt kills almost all your momentum, takes your controls away
#  for a moment, then you blink (invincible) for a bit.
# ======================================================================
@export_group("Flinch")
@export var flinch_time: float = 0.4
@export var flinch_knockback: Vector2 = Vector2(140, 220)
@export var flinch_invuln_time: float = 1.0
@export var flinch_gravity_multiplier: float = 0.8

# ======================================================================
#  NODE REFERENCES
#  "%Name" finds a node marked as "Unique Name" in the scene (right click a
#  node > Access as Unique Name). This survives re-parenting nodes.
# ======================================================================
@onready var visual: Node2D = %Visual
@onready var flip: Node2D = %Flip
@onready var tool_pivot: Node2D = %ToolPivot
@onready var tool_head: Polygon2D = %ToolHead
@onready var tool_handle: Polygon2D = %ToolHandle
@onready var charge_bar: Node2D = %ChargeBar
@onready var attack_area: Area2D = %AttackArea
@onready var attack_shape: CollisionShape2D = %AttackShape
@onready var pickup_area: Area2D = %PickupArea
@onready var inventory: Inventory = %Inventory

enum AttackState { NONE, CHARGING, WINDUP, RECOVERY }

var facing: float = 1.0
var attack_state: AttackState = AttackState.NONE

var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _was_on_floor := false
var _jump_held := false
## True only while rising from a REAL jump. Letting go of jump cuts the
## jump short, but must NOT cut a bounce (you didn't press jump for that).
var _jump_rising := false

var _charge_timer := 0.0
var _attack_timer := 0.0
var _release_power := 0.0      # power (0..1) locked in when you release
var _release_perfect := false

var _boomerang: Node2D = null   # the thrown tool, while it's flying
var _bounced_this_swing := false
## True from a bounce until you touch the ground: floatier gravity.
var _bouncing := false
var _tool_angle := 0.0         # current tool rotation (degrees)
var _pickup_cooldown := 0.0
var _incoming := {}            # ItemData -> amount currently flying to us
var _spawn_point := Vector2.ZERO

# tower movement state
var chute: float = 0.0             # seconds of glide left
var _chute_armed := false          # jump re-pressed in the air and still held
var _chute_open := false
## Read by the UI (ChuteGauge).
var chute_open: bool:
	get: return _chute_open
var _chute_empty_warned := false
var _fall_peak_y := 0.0            # highest point since you last stood/braked
var _plopped := false
var _plop_timer := 0.0
var _air_jumps := 0
var _dash_ready := true
var _dash_timer := 0.0
var _dash_dir := 1.0
var _canopy: Polygon2D

# shot + flinch state
var _shot_timer := 0.0             # cooldown left
var _flinch_timer := 0.0           # controls locked while > 0
## True while a dialogue is open (the camera leans in a little).
var talking := false
var _invuln_timer := 0.0           # can't be hurt while > 0
var _shot_windup_timer := 0.0      # > 0 = a shot is about to fire
var _dead := false
var _dead_timer := 0.0
var _saved_mask := 0
var _death_prompt: CanvasLayer
var _chute_open_time := 0.0        # seconds since the canopy opened
var _chute_angle := 0.0            # canopy tilt, radians (0 = straight up)
var _chute_ang_vel := 0.0
var _bounce_lock_timer := 0.0      # > 0 = steering is limited after a pogo
var _base_zoom := Vector2.ONE
var _camera: Camera2D
var _zoom_hold := 0.0
var _ground_y := 0.0     # where you last stood (for the camera climb)
var _climb := 0.0       # highest climb above that, this time in the air
var _zoom := 1.0        # current zoom multiplier (1 = normal)
var _zoom_vel := 0.0    # its speed, for the smooth ease in and out

# Tool rotation keyframes, in degrees. 0 = handle pointing straight down,
# angles go clockwise, so 270 = pointing forward, 180 = straight up.
# Charging goes REST -> forward -> up (bigger number to smaller), windup pulls
# further back behind the head, then the hit snaps it to SWING_END in front.
const TOOL_REST := 325.0
const TOOL_RAISED := 170.0
const TOOL_WINDUP := 135.0
const TOOL_SWING_END := 300.0


func _ready() -> void:
	add_to_group("player")
	apply_tuning()
	_spawn_point = global_position
	inventory.hand_changed.connect(_on_hand_changed)
	pickup_area.body_entered.connect(_on_pickup_area_body_entered)
	pickup_area.body_exited.connect(_on_pickup_area_body_exited)
	if starting_hand_item and not GameState.starting_items_given:
		inventory.set_hand(starting_hand_item)
	else:
		_on_hand_changed(inventory.hand)
	GameState.starting_items_given = true
	_move_to_spawn_point()
	_tool_angle = TOOL_REST
	chute = GameState.chute_capacity
	_fall_peak_y = global_position.y
	_build_chute_visuals()
	GameState.progress_changed.connect(_apply_progress)
	_apply_progress()


## Copies every value of the `tuning` resource onto the Player variable
## with the same name. Called at start, and by the Tuning panel (P)
## every time you move a slider.
## WHY copy instead of reading tuning.max_speed everywhere? The rest of
## this script (and Tal's mine, which has no tuning file) keeps working
## unchanged: the tuning file is just a "preset" poured over the defaults.
func apply_tuning() -> void:
	if tuning == null:
		return
	for prop in tuning.get_property_list():
		if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var key: String = prop.name
		if key == "chute_capacity":
			# the canopy size lives in GameState (camps upgrade it there)
			GameState.chute_capacity = tuning.chute_capacity
			chute = minf(chute, GameState.chute_capacity) if chute > 0.0 else GameState.chute_capacity
		elif key in self:
			set(key, tuning.get(key))


## Puts you back at the spawn point with everything reset (no fade).
func respawn() -> void:
	if _dead:
		_dead = false
		collision_mask = _saved_mask
		visual.rotation = 0.0
		if is_instance_valid(_death_prompt):
			_death_prompt.queue_free()
	_invuln_timer = 0.0
	_shot_windup_timer = 0.0
	global_position = _spawn_point
	velocity = Vector2.ZERO
	_fall_peak_y = global_position.y
	_dash_timer = 0.0
	_flinch_timer = 0.0
	_plopped = false
	_bouncing = false
	_chute_open = false
	attack_state = AttackState.NONE
	refill_chute()
	visual.scale = Vector2(0.8, 1.25)
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing.call_deferred()


## Where respawn() sends you. The test level sets it from its SpawnPoint.
func set_spawn_point(pos: Vector2) -> void:
	_spawn_point = pos


## Called by anything dangerous (spikes, enemies) when it touches you.
## `from` = where the danger is, so the little shove goes away from it.
func take_damage(from: Vector2) -> void:
	if _invuln_timer > 0.0:
		return
	_flinch_timer = flinch_time
	_invuln_timer = flinch_invuln_time
	# Cancel whatever you were doing: that's what sells the "ouch".
	attack_state = AttackState.NONE
	_dash_timer = 0.0
	_chute_open = false
	_chute_armed = false
	_bouncing = false
	_jump_rising = false
	var away := signf(global_position.x - from.x)
	if away == 0.0:
		away = -facing
	# Almost all momentum is gone; just a small hop away from the danger.
	velocity = Vector2(away * flinch_knockback.x, -flinch_knockback.y)
	visual.scale = Vector2(1.3, 0.75)
	visual.modulate = Color(1, 0.35, 0.35)
	FX.shake(0.3)
	FX.hitstop(0.06)


func is_flinching() -> bool:
	return _flinch_timer > 0.0


func is_dead() -> bool:
	return _dead


## Killed (spike tiles, the Spikes element): you're launched up and spin off
## the bottom of the screen with no collisions, then "press R" shows up.
## WHY no collisions: the body falls through everything, so the ragdoll can
## never get stuck on a ledge and the camera (clamped to the level) lets it
## drop out of view.
func die() -> void:
	if _dead:
		return
	_dead = true
	_dead_timer = 0.0
	_saved_mask = collision_mask
	collision_mask = 0
	attack_state = AttackState.NONE
	_dash_timer = 0.0
	_flinch_timer = 0.0
	_chute_open = false
	_shot_windup_timer = 0.0
	velocity = Vector2(-facing * death_launch.x, -death_launch.y)
	visual.modulate = Color(1, 0.35, 0.35)
	visual.scale = Vector2(1.3, 0.7)
	FX.shake(0.5)
	FX.hitstop(0.12)


func _update_dead(delta: float) -> void:
	_dead_timer += delta
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed * 1.5)
	global_position += velocity * delta
	visual.rotation += deg_to_rad(death_spin) * delta * signf(velocity.x if velocity.x != 0.0 else 1.0)
	visual.scale = visual.scale.lerp(Vector2.ONE, 1.0 - exp(-8.0 * delta))
	_canopy.visible = false
	charge_bar.visible = false
	if _dead_timer >= death_prompt_delay and not is_instance_valid(_death_prompt):
		_show_death_prompt()


func _show_death_prompt() -> void:
	_death_prompt = CanvasLayer.new()
	_death_prompt.layer = 40
	var label := Label.new()
	label.text = "Ouch!  Press R to try again"
	var ls := LabelSettings.new()
	ls.font_size = 48   # pixel font: multiples of 16 stay crisp
	ls.outline_size = 6
	ls.outline_color = Color.BLACK
	label.label_settings = ls
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_prompt.add_child(label)
	add_child(_death_prompt)
	label.scale = Vector2(1.3, 1.3)
	label.pivot_offset = get_viewport_rect().size * 0.5
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Are we touching a painted spike tile? Spike tiles sit on physics layer 8,
## which the Player doesn't collide with (so they don't block you); we just
## ask the physics engine whether our body shape overlaps one.
func _touching_spike_tiles() -> bool:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = cs.shape
	q.transform = cs.global_transform
	q.collision_mask = SPIKE_TILE_BIT
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## Light radius (and anything else that follows upgrades).
func _apply_progress() -> void:
	var light := get_node_or_null("Light")
	if light and light.has_method("set_radius"):
		light.set_radius(GameState.light_radius())
	chute = minf(chute, GameState.chute_capacity)


## After a scene change, appear at the Marker2D GameState asked for.
func _move_to_spawn_point() -> void:
	if GameState.next_spawn == "":
		return
	for marker in get_tree().get_nodes_in_group("spawn_points"):
		if marker.name == GameState.next_spawn:
			global_position = marker.global_position
			_spawn_point = global_position
			# snap the camera there instead of smoothing across the level
			var cam := get_node_or_null("Camera2D") as Camera2D
			if cam:
				cam.reset_smoothing.call_deferred()
	GameState.next_spawn = ""


func _physics_process(delta: float) -> void:
	var input_x := Input.get_axis("move_left", "move_right")
	var on_floor := is_on_floor()

	# ------------------------------------------- plopped: lying flat
	if _plopped:
		_update_plopped(delta, input_x)
		return

	# ------------------------------------------- dead: ragdoll
	if _dead:
		_update_dead(delta)
		return
	if _touching_spike_tiles():
		die()
		return

	# ------------------------------------------- hurt: flinch
	_invuln_timer -= delta
	_shot_timer -= delta
	if _flinch_timer > 0.0:
		_shot_windup_timer = 0.0
		_update_flinch(delta)
		return

	# ------------------------------------------- secondary shot
	if shot_enabled and Input.is_action_just_pressed("shoot") and _shot_timer <= 0.0 and _shot_windup_timer <= 0.0:
		_shot_timer = shot_cooldown
		_shot_windup_timer = maxf(shot_windup, 0.0001)
		visual.scale = Vector2(0.92, 1.08)   # tiny pull-back = anticipation
	if _shot_windup_timer > 0.0:
		_shot_windup_timer -= delta
		if _shot_windup_timer <= 0.0:
			_shoot()

	# ------------------------------------------- dash
	if Input.is_action_just_pressed("dash") and GameState.has_dash and _dash_ready and attack_state == AttackState.NONE:
		_dash_ready = false
		_dash_timer = dash_time
		_dash_dir = signf(input_x) if input_x != 0.0 else facing
		_chute_armed = false
		visual.scale = Vector2(1.4, 0.75)
		FX.shake(0.05)
	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = Vector2(_dash_dir * dash_speed, 0.0)
		if _dash_timer <= 0.0:
			velocity.x = _dash_dir * max_speed
		move_and_slide()
		_fall_peak_y = global_position.y
		_was_on_floor = is_on_floor()
		_update_attack(delta)
		_update_visuals(delta)
		return

	# ---------------------------------------------------- 2. timers
	# Coyote: refill while grounded, count down in the air.
	if on_floor:
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta
	# Jump buffer: remember a jump press for a short time.
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer -= delta
	_jump_held = Input.is_action_pressed("jump")

	# ---------------------------------------------------- 3. horizontal
	var speed_mult := 1.0
	match attack_state:
		AttackState.CHARGING:
			speed_mult = charge_move_multiplier
		AttackState.WINDUP, AttackState.RECOVERY:
			speed_mult = swing_move_multiplier
	if _chute_open and not chute_physical:
		speed_mult *= glide_speed_multiplier
	var target_speed := input_x * max_speed * speed_mult

	# Pick which acceleration applies right now.
	var accel: float
	var turning := input_x != 0.0 and velocity.x != 0.0 and signf(input_x) != signf(velocity.x)
	if on_floor:
		accel = ground_decel if input_x == 0.0 else (ground_turn_accel if turning else ground_accel)
	else:
		accel = air_decel if input_x == 0.0 else (air_turn_accel if turning else air_accel)
	# After a pogo, steering is weak for a moment, then fades back in.
	_bounce_lock_timer -= delta
	if not on_floor and _bounce_lock_timer > 0.0:
		var ramp := maxf(bounce_control_ramp_time, 0.0001)
		var t := clampf(_bounce_lock_timer / ramp, 0.0, 1.0)   # 1 = still locked
		accel *= lerpf(1.0, bounce_air_control_multiplier, t)
	if _chute_open and chute_physical:
		pass   # the canopy's own physics moves you sideways (_update_chute)
	else:
		# move_toward = "go from A toward B by at most this step". Frame-rate safe.
		velocity.x = move_toward(velocity.x, target_speed, accel * delta)

	# ---------------------------------------------------- 4. gravity & jump
	if not on_floor:
		var g := gravity
		if velocity.y > 0.0:
			g *= bounce_fall_gravity_multiplier if _bouncing else fall_gravity_multiplier
		elif absf(velocity.y) < apex_threshold and _jump_held:
			g *= apex_gravity_multiplier
		if _bouncing:
			g *= bounce_gravity_multiplier
			if absf(velocity.y) < bounce_apex_threshold:
				g *= bounce_apex_gravity_multiplier   # the hang at the top
		if attack_state != AttackState.NONE and velocity.y > 0.0:
			g *= air_attack_gravity_multiplier
		var fall_cap := max_fall_speed
		if attack_state == AttackState.CHARGING:
			fall_cap = air_charge_max_fall_speed
		velocity.y = velocity.y + g * delta
		if velocity.y > fall_cap:
			if attack_state == AttackState.CHARGING:
				# brake toward the hover speed instead of snapping (no jolt
				# when you start charging while already falling fast)
				velocity.y = maxf(fall_cap, velocity.y - 5000.0 * delta)
			else:
				velocity.y = fall_cap

	if _jump_buffer_timer > 0.0 and on_floor and Input.is_action_pressed("move_down") and _try_drop_through():
		pass   # down + jump on a one-way platform = drop through it
	elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_do_jump()
	elif Input.is_action_just_pressed("jump") and not on_floor:
		if _air_jumps > 0:
			# jump reset (earned by a bounce) = a mid-air jump
			_air_jumps -= 1
			_do_jump()
		else:
			_chute_armed = true

	_update_chute(delta, on_floor)

	# Variable jump height: let go early = shorter jump.
	if velocity.y >= 0.0:
		_jump_rising = false
	if Input.is_action_just_released("jump") and _jump_rising:
		velocity.y *= jump_cut_multiplier
		_jump_rising = false

	# ---------------------------------------------------- 5. move!
	var fall_speed_before := velocity.y
	move_and_slide()
	on_floor = is_on_floor()
	if on_floor and not _was_on_floor:
		_on_landed(fall_speed_before)
	_was_on_floor = on_floor
	if _plopped:
		return
	# Track where the current fall started (for hard landings).
	if on_floor or velocity.y <= 0.0 or (_chute_open and velocity.y <= glide_fall_speed + 30.0):
		_fall_peak_y = global_position.y

	# Facing follows input, but is locked during a swing (commitment!).
	if input_x != 0.0 and attack_state in [AttackState.NONE, AttackState.CHARGING]:
		facing = signf(input_x)

	# ---------------------------------------------------- 6. attack & pickup
	_update_attack(delta)
	_update_pickup(delta)

	# ---------------------------------------------------- 7. visuals
	_update_visuals(delta)

	if global_position.y > kill_y:
		respawn()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_level"):
		if _dead:
			respawn()   # after a death, R puts you back at the spawn point
		else:
			get_tree().reload_current_scene()


# ======================================================================
#  JUMP / LAND
# ======================================================================
func _do_jump() -> void:
	velocity.y = jump_velocity
	_jump_rising = true
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0   # can't double-jump off coyote time
	visual.scale = jump_stretch


## Down + jump while standing on a one-way platform: fall through it.
## We ignore that one body for a moment (not the whole layer, so a
## platform right below still catches you). Returns false on solid ground.
func _try_drop_through() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > -0.7:
			continue   # not the floor under us
		var shape := c.get_collider_shape() as CollisionShape2D
		var body := c.get_collider() as CollisionObject2D
		# A painted platform layer (TileMapLayer) is in this group: the
		# whole layer is one-way, so we ignore that layer for a moment.
		var tile_platform := c.get_collider() is TileMapLayer and (c.get_collider() as Node).is_in_group("one_way_platforms")
		if tile_platform:
			_drop_through_layer(c.get_collider())
			return true
		if shape == null or body == null or not shape.one_way_collision:
			continue
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		add_collision_exception_with(body)
		global_position.y += 2.0
		velocity.y = maxf(velocity.y, 60.0)
		visual.scale = Vector2(0.9, 1.15)
		get_tree().create_timer(drop_through_time).timeout.connect(_end_drop_through.bind(body))
		return true
	return false


func _end_drop_through(body: CollisionObject2D) -> void:
	if is_instance_valid(body):
		remove_collision_exception_with(body)


## Same as above for painted platforms. The platform tiles live on their
## own physics layer (7, "platforms"), so we stop colliding with that layer
## for a moment. Walls (layer 1) stay solid the whole time.
const PLATFORM_LAYER_BIT := 64

func _drop_through_layer(_layer: TileMapLayer) -> void:
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	var bits := PLATFORM_LAYER_BIT
	collision_mask &= ~bits
	global_position.y += 2.0
	velocity.y = maxf(velocity.y, 60.0)
	visual.scale = Vector2(0.9, 1.15)
	get_tree().create_timer(drop_through_time).timeout.connect(func(): collision_mask |= bits)


func _on_landed(impact_speed: float) -> void:
	_bouncing = false
	_air_jumps = 0
	_dash_ready = true
	_chute_armed = false
	# Touching the floor closes the set: combo resets, veins recharge.
	Combo.close_set()
	if refill_chute_on_land:
		refill_chute()
	var drop := global_position.y - _fall_peak_y
	if plop_enabled and drop >= hard_fall_height and not (chute_prevents_plop and _chute_open):
		_plop(drop)
		return
	# Squash more on harder landings.
	var t := clampf(impact_speed / max_fall_speed, 0.0, 1.0)
	visual.scale = Vector2.ONE.lerp(land_squash, 0.35 + 0.65 * t)
	if t > 0.8:
		FX.shake(0.12)


# ======================================================================
#  PARACHUTE
# ======================================================================
func _update_chute(delta: float, on_floor: bool) -> void:
	if not Input.is_action_pressed("jump"):
		_chute_armed = false
	elif not on_floor and velocity.y > 0.0:
		# Holding jump while FALLING opens it too (not only a fresh press),
		# so holding through the top of a jump catches you straight away.
		_chute_armed = true
	var want := _chute_armed and GameState.has_parachute and not on_floor and velocity.y > -40.0
	if want and chute <= 0.0:
		if not _chute_empty_warned:
			_chute_empty_warned = true
			FX.popup_text(global_position + Vector2(0, -80), "chute empty!", Color(1, 0.5, 0.4), 16)
		want = false
	if want and not _chute_open:
		visual.scale = Vector2(0.85, 1.2)   # little tug as it catches air
		_chute_open_time = 0.0
		# the canopy opens trailing your motion
		_chute_angle = _chute_target_angle()
		_chute_ang_vel = 0.0
	_chute_open = want
	if _chute_open:
		chute = maxf(0.0, chute - delta)
		_chute_open_time += delta
		if chute_physical:
			_chute_physics(delta)
		# brake toward the glide speed (a late open still catches you)
		elif velocity.y > glide_fall_speed:
			velocity.y = maxf(glide_fall_speed, velocity.y - chute_brake * delta)
	_update_chute_swing(delta)


## The simulated canopy.
## AIR DRAG: real drag grows with speed SQUARED. So when you open it at full
## fall speed the drag is huge (a hard yank), and it fades as you slow down,
## until it exactly cancels gravity at glide_fall_speed (terminal velocity).
## The canopy needs chute_deploy_time to fill, so the yank comes a moment
## after you press, like a real one. Sideways works the same way: steering
## is a push, and drag caps the drift at chute_max_drift_speed, so you keep
## momentum and drift on after letting go instead of stopping dead.
func _chute_physics(delta: float) -> void:
	var fill := clampf(_chute_open_time / maxf(chute_deploy_time, 0.001), 0.0, 1.0)
	fill = fill * fill   # fills slowly, then catches all at once
	# drag constant so that drag == gravity exactly at glide_fall_speed
	var g := gravity * fall_gravity_multiplier
	var ky := g / maxf(glide_fall_speed * glide_fall_speed, 1.0)
	if velocity.y > 0.0:
		# v / (1 + k|v|dt) = stable quadratic drag even at high speed
		velocity.y = velocity.y / (1.0 + ky * fill * velocity.y * delta)
	var input_x := Input.get_axis("move_left", "move_right")
	velocity.x += input_x * chute_steer_accel * delta
	var kx := chute_steer_accel / maxf(chute_max_drift_speed * chute_max_drift_speed, 1.0)
	velocity.x = velocity.x / (1.0 + kx * maxf(fill, 0.3) * absf(velocity.x) * delta)


## Where the canopy "wants" to point: opposite your motion (air pushes it
## back), so falling straight = straight up, drifting right = leans left.
func _chute_target_angle() -> float:
	if velocity.length() < 1.0:
		return 0.0
	var a := Vector2.UP.angle_to(-velocity) * chute_tilt_follow
	var lim := deg_to_rad(chute_max_tilt)
	return clampf(a, -lim, lim)


## A damped spring rotates the canopy toward that angle: it overshoots and
## rocks a little (stiffness), and friction settles it (damping).
func _update_chute_swing(delta: float) -> void:
	var target := _chute_target_angle() if _chute_open else 0.0
	_chute_ang_vel += (target - _chute_angle) * chute_swing_stiffness * delta
	_chute_ang_vel *= exp(-chute_swing_damping * delta)
	_chute_angle += _chute_ang_vel * delta


func refill_chute() -> void:
	chute = GameState.chute_capacity
	_chute_empty_warned = false


## A vein gave ore: top up the canopy a little.
func on_vein_yield() -> void:
	if GameState.has_parachute:
		chute = minf(GameState.chute_capacity, chute + GameState.chute_capacity * chute_refill_per_vein)
		_chute_empty_warned = false


# ======================================================================
#  PLOP (Jump King style: no death, you just lose the height)
# ======================================================================
func _plop(drop: float) -> void:
	_plopped = true
	_plop_timer = plop_min_time
	_chute_open = false
	attack_state = AttackState.NONE
	velocity = Vector2.ZERO
	visual.scale = Vector2(1.6, 0.4)
	FX.shake(0.45)
	FX.popup_text(global_position + Vector2(0, -60), "PLOP", Color(1, 0.8, 0.6), 26)
	# Destroy some of the ore lying around that you haven't collected yet.
	var t := clampf((drop - hard_fall_height) / (hard_fall_height * 2.0), 0.0, 1.0)
	var loss := lerpf(hard_fall_loss_min, hard_fall_loss_max, t)
	var lost := 0
	for wi in get_tree().get_nodes_in_group("trip_ore"):
		if wi is WorldItem and not wi.is_vacuuming() and randf() < loss:
			lost += wi.amount
			_poof(wi)
	if lost > 0:
		FX.popup_text(global_position + Vector2(0, -90), "-%d ore shattered" % lost, Color(1, 0.45, 0.4), 18)


func _poof(wi: WorldItem) -> void:
	wi.remove_from_group("trip_ore")
	wi.collision_layer = 0
	var tw := wi.create_tween()
	tw.tween_property(wi, "scale", Vector2(1.6, 1.6), 0.08)
	tw.tween_property(wi, "scale", Vector2.ZERO, 0.15)
	tw.parallel().tween_property(wi, "modulate", Color(1, 0.3, 0.3, 0), 0.15)
	tw.tween_callback(wi.queue_free)


func _update_plopped(delta: float, input_x: float) -> void:
	_plop_timer -= delta
	velocity.x = 0.0
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	visual.scale = visual.scale.lerp(Vector2(1.5, 0.45), 1.0 - exp(-20.0 * delta))
	charge_bar.visible = false
	_update_chute_visuals()
	if _plop_timer <= 0.0 and (input_x != 0.0 or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack")):
		_plopped = false
		_fall_peak_y = global_position.y
		_was_on_floor = is_on_floor()
		visual.scale = Vector2(0.8, 1.25)   # spring back up


func _build_chute_visuals() -> void:
	# The canopy's origin is where the lines meet the player (0, -36), so
	# rotating it swings the canopy around your hands like a pendulum.
	_canopy = Polygon2D.new()
	_canopy.position = Vector2(0, -36)
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(Vector2(cos(a) * 34.0, -42.0 + sin(a) * 16.0))
	pts.append(Vector2(30, -38))
	pts.append(Vector2(-30, -38))
	_canopy.polygon = pts
	_canopy.color = Color(0.95, 0.55, 0.3)
	_canopy.visible = false
	for x in [-28.0, 0.0, 28.0]:
		var line := Line2D.new()
		line.width = 1.0
		line.default_color = Color(0.9, 0.85, 0.75)
		line.points = PackedVector2Array([Vector2(x, -40), Vector2(0, 0)])
		_canopy.add_child(line)
	add_child(_canopy)


func _update_chute_visuals() -> void:
	# (the charge left is shown by the ChuteGauge in the top-left UI)
	_canopy.visible = _chute_open
	_canopy.rotation = _chute_angle
	# the harness sits on your BACK, near the top (behind where you face)
	_canopy.position = Vector2(-facing * 9.0, -36.0)


# ======================================================================
#  ATTACK STATE MACHINE
#  WHY a state machine? An attack has phases that must happen in order,
#  and each phase allows different things (you can't start a new swing
#  during recovery). One variable `attack_state` makes the rules explicit
#  and easy to debug: print(attack_state) tells you exactly where you are.
# ======================================================================
func _update_attack(delta: float) -> void:
	match attack_state:
		AttackState.NONE:
			# Can't attack while your boomerang is still out.
			# (no swing when the click was on a UI button, e.g. the craft menu)
			if Input.is_action_just_pressed("attack") and not is_instance_valid(_boomerang) \
					and get_viewport().gui_get_hovered_control() == null:
				_charge_timer = 0.0
				if charge_enabled:
					attack_state = AttackState.CHARGING
				else:
					# No charge: straight into the anticipation pull-back.
					_start_windup(0.0, false)

		AttackState.CHARGING:
			_charge_timer += delta * (1.0 if is_on_floor() else air_charge_speed_multiplier)
			if not Input.is_action_pressed("attack"):
				# Released: lock in the power, start the windup pause.
				if _charge_timer < tap_threshold:
					_start_windup(0.0, false)
				else:
					_start_windup(get_charge_power(), is_in_perfect_window())

		AttackState.WINDUP:
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				if inventory.hand and inventory.hand.is_throwable:
					_throw()
				else:
					_perform_hit()
				attack_state = AttackState.RECOVERY
				_attack_timer = recovery_time
				if inventory.hand:
					_attack_timer += inventory.hand.recovery_bonus
				if _bounced_this_swing:
					_attack_timer *= bounce_recovery_multiplier

		AttackState.RECOVERY:
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				attack_state = AttackState.NONE


## Locks in the swing's power and starts the windup pause (the anticipation).
func _start_windup(power: float, perfect: bool) -> void:
	_release_power = power
	_release_perfect = perfect
	attack_state = AttackState.WINDUP
	_attack_timer = windup_time + windup_extra_at_full_charge * power
	if inventory.hand:
		_attack_timer += inventory.hand.windup_bonus


## Charge power right now, 0..1. Rises, holds at 1 (perfect window), drains.
func get_charge_power() -> float:
	if _charge_timer < tap_threshold:
		return 0.0
	if _charge_timer <= charge_time:
		# ease-in so the last bit of the bar takes commitment
		return ease(_charge_timer / charge_time, 1.4)
	var over := _charge_timer - charge_time - perfect_window
	if over <= 0.0:
		return 1.0
	var t := clampf(over / overcharge_decay_time, 0.0, 1.0)
	return lerpf(1.0, overcharge_min_power, t)


func is_in_perfect_window() -> bool:
	return _charge_timer >= charge_time and _charge_timer <= charge_time + perfect_window


func is_overcharged() -> bool:
	return _charge_timer > charge_time + perfect_window


func _perform_hit() -> void:
	var tool := inventory.hand
	var base: float = tool.tool_damage if tool else bare_hand_damage
	var max_targets: int = tool.max_targets if tool else 1
	var stagger: float = tool.hit_stagger if tool else 0.0
	var falloff: float = tool.multi_hit_falloff if tool else 1.0

	# Snap the tool forward = the "smear frame" of the swing.
	_tool_angle = TOOL_SWING_END

	# 1) Find everything in the hitbox, closest first.
	var targets := _find_targets()
	targets = targets.slice(0, max_targets)

	# Air hit = bounce! Stronger (more charged) hits bounce higher.
	_bounced_this_swing = false
	var soft_hop: bool = not targets.is_empty() and targets[0].has_method("is_pogoable") \
			and not targets[0].is_pogoable()
	if bounce_enabled and soft_hop and not is_on_floor():
		# An enemy that isn't stunned: just a little knock upward. No pogo
		# state, no dash/jump refill, so enemies aren't free stepping stones.
		velocity.y = minf(velocity.y, -enemy_hop_velocity)
		_jump_rising = false
		visual.scale = Vector2(1.1, 0.95)
	elif bounce_enabled and not targets.is_empty() and not is_on_floor():
		# A vein/gate your pick can't handle yet gives a weak bounce.
		var factor := 1.0
		if targets[0].has_method("get_bounce_factor"):
			factor = targets[0].get_bounce_factor(tool.tool_type if tool else &"")
		_bounced_this_swing = true
		_bouncing = true
		velocity.y = -(bounce_velocity + bounce_charge_bonus * _release_power) * factor
		velocity.x *= bounce_horizontal_keep
		_bounce_lock_timer = bounce_control_lock_time + bounce_control_ramp_time
		_jump_rising = false
		_chute_armed = false
		visual.scale = jump_stretch if factor >= 1.0 else Vector2(1.1, 0.95)
		# movement tech refills on a bounce
		if GameState.has_jump_reset:
			_air_jumps = 1
		_dash_ready = true

	# 2) Hit them one after another: the closest NOW, the next one
	#    `stagger` seconds later, and so on. That delay is what makes a
	#    multi-hit feel like a wave rolling through the trees instead of
	#    one flat "everything at once" hit.
	for i in targets.size():
		var hit := _roll_hit(base * pow(falloff, i))
		if i == 0 or stagger <= 0.0:
			_deliver_hit(targets[i], hit, i)
		else:
			get_tree().create_timer(stagger * i).timeout.connect(_deliver_hit.bind(targets[i], hit, i))


## Asks the physics engine what overlaps the hitbox RIGHT NOW.
## WHY not attack_area.get_overlapping_bodies()? Area2D doesn't report frozen
## RigidBodies (our standing trees), and a direct query is exact to this
## frame. The AttackArea node is still useful: it's where the shape lives,
## so you can SEE the hitbox (Debug > Visible Collision Shapes).
func _find_targets() -> Array:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = attack_shape.shape
	query.transform = attack_shape.global_transform
	query.collision_mask = attack_area.collision_mask   # layer 4 "resources"
	var found := []
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var body: Object = result.collider
		# a body with 2 shapes (trunk + canopy) shows up twice: keep it once
		if body in found or not body.has_method("take_hit"):
			continue
		if body.has_method("is_hittable") and not body.is_hittable():
			continue
		found.append(body)
	found.sort_custom(func(a, b):
		return absf(a.global_position.x - global_position.x) < absf(b.global_position.x - global_position.x))
	return found


## Rolls damage + crit for ONE target. Each target gets its own roll, so a
## multi-hit shows different numbers (and maybe a crit in the middle).
func _roll_hit(base: float) -> HitInfo:
	return roll_hit(base, _release_power, _release_perfect, facing)


## Public version, also used by the thrown boomerang (which remembers the
## power it was thrown with).
func roll_hit(base: float, power: float, perfect: bool, direction: float) -> HitInfo:
	var hit := HitInfo.new()
	hit.source = self
	hit.direction = direction
	hit.charge = power
	hit.tool_type = inventory.hand.tool_type if inventory.hand else &""
	hit.is_perfect = perfect
	hit.is_crit = randf() < crit_chance or (perfect and perfect_release_always_crits)
	var dmg := base * lerpf(1.0, max_charge_damage_multiplier, power)
	dmg *= randf_range(1.0 - damage_variance, 1.0 + damage_variance)
	if hit.is_crit:
		dmg *= crit_multiplier
	hit.damage = maxf(1.0, roundf(dmg))
	return hit


func _deliver_hit(target: Object, hit: HitInfo, order: int) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("is_hittable") and not target.is_hittable():
		return
	target.take_hit(hit)
	# If that hit just felled it, the target plays its own (softer) freeze,
	# so we skip ours to avoid stacking two hitstops.
	var felled: bool = target.has_method("is_hittable") and not target.is_hittable()
	# Later hits in a ripple shake a little less, so the first one reads
	# as the "main" impact.
	var fade := 1.0 / (1.0 + order * 0.5)
	FX.shake((crit_shake if hit.is_crit else hit_shake * (1.0 + _release_power)) * fade)
	if not felled:
		FX.hitstop((crit_hitstop if hit.is_crit else hit_hitstop) * fade)


# ======================================================================
#  THROWING (boomerang)
#  Same charge + windup as a swing, but at the hit moment we spawn a
#  Boomerang node instead of checking the hitbox. The Boomerang does its own
#  hitting while it flies, then calls catch_boomerang() when it's back.
# ======================================================================
func _throw() -> void:
	_tool_angle = TOOL_SWING_END
	var b := Boomerang.new()
	b.item = inventory.hand
	b.thrower = self
	b.power = _release_power
	b.perfect = _release_perfect
	b.direction = facing
	b.position = global_position + Vector2(facing * 22, -26)
	get_parent().add_child(b)
	_boomerang = b
	inventory.hand_locked = true
	_on_hand_changed(inventory.hand)   # hides the tool in the hand
	FX.shake(0.06)


func catch_boomerang() -> void:
	_boomerang = null
	inventory.hand_locked = false
	_on_hand_changed(inventory.hand)
	visual.scale = Vector2(1.15, 0.88)
	_tool_angle = TOOL_REST - 40.0   # little "catch" flick, springs back


# ======================================================================
#  SECONDARY SHOT + FLINCH
# ======================================================================
func _shoot() -> void:
	var dir := Vector2(facing, 0.0)
	if Input.is_action_pressed("aim_up"):
		dir = Vector2.UP
	var s := Shot.new()
	s.direction = dir
	s.speed = shot_speed
	s.max_distance = shot_range
	s.shooter = self
	s.position = global_position + Vector2(facing * 14.0, -26.0) if dir.y == 0.0 else global_position + Vector2(0, -48)
	get_parent().add_child(s)
	visual.scale = Vector2(1.12, 0.9)
	FX.shake(0.04)


## 0 = just fired, 1 = ready. Read by the little cooldown pip over your head.
func get_shot_ready() -> float:
	if shot_cooldown <= 0.0:
		return 1.0
	return clampf(1.0 - _shot_timer / shot_cooldown, 0.0, 1.0)


## While flinching: no steering, no attacks, momentum bleeds away fast.
func _update_flinch(delta: float) -> void:
	_flinch_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	velocity.y = minf(velocity.y + gravity * flinch_gravity_multiplier * delta, max_fall_speed)
	move_and_slide()
	_was_on_floor = is_on_floor()
	_fall_peak_y = global_position.y   # a flinch never plops you
	_update_visuals(delta)
	if global_position.y > kill_y:
		respawn()


# ======================================================================
#  PICKUP
#  Press/hold Z: the nearest item in range starts flying toward us.
#  We "reserve" inventory space for items in flight (_incoming), so five
#  logs can't all fly toward the last free slot.
# ======================================================================
func _update_pickup(delta: float) -> void:
	_pickup_cooldown -= delta
	if not Input.is_action_pressed("pickup") or _pickup_cooldown > 0.0:
		return
	var just := Input.is_action_just_pressed("pickup")
	var best: WorldItem = null
	var best_d := INF
	for body in pickup_area.get_overlapping_bodies():
		if body is WorldItem and not body.is_vacuuming():
			var d := global_position.distance_squared_to(body.global_position)
			if d < best_d:
				best = body
				best_d = d
	if best == null:
		return
	var pending: int = _incoming.get(best.item, 0)
	if inventory.space_for(best.item, pending + best.amount) < pending + best.amount:
		if just:
			FX.popup_text(global_position + Vector2(0, -70), "Inventory full", Color(1, 0.4, 0.4))
		_pickup_cooldown = 0.4
		return
	_incoming[best.item] = pending + best.amount
	best.vacuum_to(self)
	_pickup_cooldown = pickup_repeat_interval


## Called by a WorldItem when it reaches us.
func collect(world_item: WorldItem) -> bool:
	_incoming[world_item.item] = maxi(0, _incoming.get(world_item.item, 0) - world_item.amount)
	# Picking up a tool with an empty hand: wield it straight away.
	if world_item.item.is_tool and inventory.hand == null:
		inventory.set_hand(world_item.item)
		return true
	var left := inventory.add(world_item.item, world_item.amount)
	if left == 0:
		visual.scale = Vector2(1.12, 0.9)   # tiny "gulp"
		return true
	world_item.amount = left
	return false


## Drops a whole inventory slot on the ground in front of us (right click).
func drop_slot(index: int) -> void:
	var s = inventory.take_slot(index)
	if s == null:
		return
	var vel := Vector2(facing * randf_range(80, 140), -220)
	WorldItem.spawn(s.item, s.amount, global_position + Vector2(facing * 14, -24), get_parent(), vel)


## Drops the wielded tool on the ground.
func drop_hand() -> void:
	var item := inventory.take_hand()
	if item == null:
		return
	var vel := Vector2(facing * randf_range(80, 140), -220)
	WorldItem.spawn(item, 1, global_position + Vector2(facing * 14, -24), get_parent(), vel)


func _on_pickup_area_body_entered(body: Node) -> void:
	if body is WorldItem:
		body.set_highlight(true)


func _on_pickup_area_body_exited(body: Node) -> void:
	if body is WorldItem:
		body.set_highlight(false)


# ======================================================================
#  VISUALS (placeholder). Nothing here affects gameplay.
# ======================================================================
func _on_hand_changed(item: ItemData) -> void:
	var has_tool := item != null
	var in_air := is_instance_valid(_boomerang)
	tool_head.visible = has_tool and not in_air
	tool_handle.visible = has_tool and not in_air
	if has_tool:
		# Rebuild the placeholder tool from the item's numbers.
		# The handle hangs down the pivot's +Y axis. The blade sits on the -X
		# side, because that's the side that leads when the swing rotates
		# clockwise (towards the front).
		var L := item.handle_length
		var hs := item.head_size
		tool_handle.color = item.handle_color
		tool_handle.polygon = PackedVector2Array([Vector2(-2, 0), Vector2(2, 0), Vector2(2, L), Vector2(-2, L)])
		tool_head.color = item.color
		if item.head_shape == ItemData.HeadShape.DOUBLE:
			tool_head.polygon = Boomerang.double_head_polygon(L, hs)
		elif item.head_shape == ItemData.HeadShape.PICK:
			# a curved bar across the end of the handle, tips bending back
			tool_head.polygon = PackedVector2Array([
				Vector2(-hs.x, L - 7), Vector2(-hs.x * 0.5, L + 2), Vector2(0, L + 4),
				Vector2(hs.x * 0.5, L + 2), Vector2(hs.x, L - 7), Vector2(hs.x * 0.5, L - 2),
				Vector2(0, L - 2), Vector2(-hs.x * 0.5, L - 2)])
		else:
			tool_head.polygon = PackedVector2Array([
				Vector2(-2, L - hs.y * 0.75), Vector2(-hs.x, L - hs.y), Vector2(-hs.x - 2, L - hs.y * 0.5),
				Vector2(-hs.x, L), Vector2(-2, L - hs.y * 0.15)])
	var reach := item.tool_reach if has_tool else bare_hand_reach
	var height := item.tool_hit_height if has_tool else 48.0
	# Resize the hit area to the tool's reach.
	var rect := attack_shape.shape as RectangleShape2D
	rect.size = Vector2(reach, height)


func _update_visuals(delta: float) -> void:
	# Spring scale back to 1. (1 - exp(-k*dt)) = smooth, frame-rate safe lerp.
	visual.scale = visual.scale.lerp(Vector2.ONE, 1.0 - exp(-squash_return_speed * delta))
	flip.scale.x = facing

	# Lean into horizontal speed (under a canopy: swing with it instead).
	var lean := deg_to_rad(run_lean_degrees) * clampf(velocity.x / max_speed, -1.0, 1.0)
	if _chute_open:
		lean = _chute_angle * chute_body_lean
	_update_camera_zoom(delta)
	visual.rotation = lerp_angle(visual.rotation, lean, 1.0 - exp(-12.0 * delta))

	# Hit area sits in front of us. (We move it instead of flipping with scale,
	# because negative scale on physics shapes is unreliable.)
	var reach := (attack_shape.shape as RectangleShape2D).size.x
	attack_area.position.x = facing * (8.0 + reach * 0.5)

	# Tool angle per phase.
	var target := TOOL_REST
	var speed := 12.0
	match attack_state:
		AttackState.CHARGING:
			target = lerpf(TOOL_REST, TOOL_RAISED, clampf(_charge_timer / charge_time, 0.0, 1.0))
			if is_in_perfect_window():
				target += randf_range(-4, 4)   # trembling with power
			speed = 18.0
		AttackState.WINDUP:
			target = TOOL_WINDUP              # anticipation: pull back further
			speed = 20.0
		AttackState.RECOVERY:
			target = TOOL_REST
			speed = 7.0
	_tool_angle = lerpf(_tool_angle, target, 1.0 - exp(-speed * delta))
	tool_pivot.rotation_degrees = _tool_angle

	_update_chute_visuals()

	queue_redraw()   # the shot cooldown pip (see _draw)

	# Hurt: red while flinching, then blink while invincible.
	if _flinch_timer > 0.0:
		visual.modulate = Color(1, 0.35, 0.35)
	elif _invuln_timer > 0.0:
		visual.modulate = Color(1, 1, 1, 0.35 if fmod(_invuln_timer, 0.12) < 0.06 else 0.9)
	else:
		visual.modulate = Color.WHITE

	# Charge bar over the head.
	if attack_state == AttackState.CHARGING and _charge_timer >= tap_threshold:
		charge_bar.visible = true
		charge_bar.value = get_charge_power()
		charge_bar.perfect = is_in_perfect_window()
		charge_bar.overcharged = is_overcharged()
	else:
		charge_bar.visible = false


## Climb zoom: the higher you get above the ground you left, the more the
## camera eases out, so a big pogo chain or a tall climb shows you more of
## the room, and ordinary jumps leave the camera alone.
##
## WHY by height climbed (and not "at the top of any jump", as before):
## height is what you're actually DOING. A plain jump barely leaves the
## ground, so it shouldn't move the camera; three pogos in a row take you
## high up, and that's when seeing further helps. Chained bounces keep
## adding up because the climb only resets when you land.
##
## WHY a spring ("smooth damp") instead of the old lerp: a lerp moves
## fastest in its very first frame, which is what felt like a jolt. The
## spring starts slow, speeds up, then settles: an ease in AND out, like a
## camera operator would do it. The *_time values are roughly how long it
## takes to arrive.
func _update_camera_zoom(delta: float) -> void:
	if _camera == null:
		_camera = get_node_or_null("Camera2D") as Camera2D
		if _camera == null:
			return
		_base_zoom = _camera.zoom
	var target := 1.0
	if is_on_floor() or _dead:
		_ground_y = global_position.y
		_climb = 0.0
		_zoom_hold -= delta
	else:
		_climb = maxf(_climb, _ground_y - global_position.y)
		_zoom_hold = camera_zoom_hold
	var span := maxf(1.0, camera_zoom_full_height - camera_zoom_start_height)
	var amount := smoothstep(0.0, 1.0, (_climb - camera_zoom_start_height) / span)
	if amount > 0.0:
		target = lerpf(1.0, camera_apex_zoom, amount)
	elif _zoom_hold > 0.0:
		target = minf(_zoom, 1.0)   # just landed: hold where we are a moment
	if talking:
		target *= camera_talk_zoom
	var t := camera_zoom_out_time if target < _zoom else camera_zoom_in_time
	_zoom = _smooth_damp(_zoom, target, maxf(0.05, t), delta)
	_camera.zoom = _base_zoom * _zoom


## Spring that moves `cur` towards `target`, taking about `time` seconds,
## easing in and out (no overshoot). Keeps its speed in _zoom_vel.
func _smooth_damp(cur: float, target: float, time: float, delta: float) -> float:
	var omega := 2.0 / time
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - target
	var temp := (_zoom_vel + omega * change) * delta
	_zoom_vel = (_zoom_vel - omega * temp) * decay
	return target + (change + temp) * decay


## A small ring over your head that fills while the shot (C) recharges.
## It disappears when the shot is ready.
func _draw() -> void:
	if not shot_enabled:
		return
	var r := get_shot_ready()
	if r >= 1.0:
		return
	var c := Vector2(0, -62)
	draw_arc(c, 5.0, 0.0, TAU, 16, Color(0, 0, 0, 0.5), 3.0)
	draw_arc(c, 5.0, -PI * 0.5, -PI * 0.5 + TAU * r, 16, Color(0.85, 0.95, 1.0), 2.0)
