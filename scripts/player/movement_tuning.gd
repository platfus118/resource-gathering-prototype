## MovementTuning: every number that decides how the player FEELS, in one file.
##
## WHY a Resource (.tres) instead of values on the Player node?
##   * A resource is a FILE. You can duplicate it (right click > Duplicate) to
##     keep "floaty.tres" and "snappy.tres" side by side, and swap them by
##     dragging one onto the Player's `tuning` slot.
##   * It's shared: every level that uses the same .tres feels the same.
##   * The in-game Tuning panel (P) edits this resource live and its Save
##     button writes it back to disk, so tweaks made while playing are kept.
##
## HOW it reaches the player: Player.apply_tuning() copies every value below
## onto the Player variable with the SAME NAME. So to add a new knob:
##   1. add an @export here with the same name as a Player variable
##   2. that's it (the Tuning panel builds its sliders from this list too).
## A Player without a tuning resource (Tal's mine) just uses its own values.
##
## Units: pixels and seconds. Up is NEGATIVE y in Godot (so jump_velocity
## is negative).
class_name MovementTuning
extends Resource

@export_group("Run")
## Top running speed (px/s).
@export_range(50, 800, 5) var max_speed: float = 260.0
## How fast you reach max speed on the ground (px/s gained per second).
@export_range(100, 10000, 50) var ground_accel: float = 2000.0
## How fast you stop when you let go. Higher = less ice skating.
@export_range(100, 10000, 50) var ground_decel: float = 2600.0
## Used when pressing the OPPOSITE way. Higher = snappier turnaround.
@export_range(100, 12000, 50) var ground_turn_accel: float = 4200.0

@export_group("Air control")
## Steering in the air. Lower than ground = you commit to a jump.
@export_range(0, 10000, 50) var air_accel: float = 1300.0
## Low = you keep your momentum when you let go mid-air.
@export_range(0, 10000, 50) var air_decel: float = 500.0
@export_range(0, 12000, 50) var air_turn_accel: float = 2200.0

@export_group("Jump")
## Upward speed at jump start. More negative = higher jump.
@export_range(-1400, -150, 5) var jump_velocity: float = -560.0
## Base gravity (px/s per second).
@export_range(200, 5000, 10) var gravity: float = 1700.0
## Gravity multiplier while falling. Above 1 = snappy, less floaty jumps.
@export_range(0.2, 4.0, 0.05) var fall_gravity_multiplier: float = 1.7
## Gravity multiplier at the top of the jump while jump is held (hang time).
@export_range(0.05, 1.5, 0.05) var apex_gravity_multiplier: float = 0.55
## Vertical speed below this counts as "at the apex".
@export_range(0, 400, 5) var apex_threshold: float = 70.0
@export_range(100, 2500, 10) var max_fall_speed: float = 900.0
## Letting go of jump early multiplies the upward speed by this (short hop).
@export_range(0.0, 1.0, 0.05) var jump_cut_multiplier: float = 0.45
## Grace time after walking off a ledge where jump still works.
@export_range(0.0, 0.4, 0.01) var coyote_time: float = 0.1
## A jump pressed this long BEFORE landing still happens on landing.
@export_range(0.0, 0.4, 0.01) var jump_buffer_time: float = 0.12

@export_group("Parachute (glide)")
## Fastest you fall with the canopy open.
@export_range(10, 400, 5) var glide_fall_speed: float = 75.0
## How hard opening the canopy brakes a fast fall.
@export_range(500, 20000, 100) var chute_brake: float = 6000.0
## Sideways speed multiplier while gliding.
@export_range(0.1, 2.0, 0.05) var glide_speed_multiplier: float = 0.7
## Seconds of glide in a full canopy.
@export_range(0.2, 20.0, 0.1) var chute_capacity: float = 2.2
## Touching the ground fills the canopy (handy for testing).
@export var refill_chute_on_land: bool = true

@export_group("Parachute physics")
## On = real-feeling canopy (drag, momentum, swing). Off = simple brake.
@export var chute_physical: bool = true
## Seconds for the canopy to fill: you keep falling, then get yanked.
@export_range(0.0, 1.0, 0.01) var chute_deploy_time: float = 0.18
## Sideways push from left/right under the canopy.
@export_range(0, 4000, 10) var chute_steer_accel: float = 700.0
## Fastest sideways drift under the canopy (drag holds you there).
@export_range(10, 800, 5) var chute_max_drift_speed: float = 190.0
## Spring that swings the canopy to trail your motion.
@export_range(1, 300, 1) var chute_swing_stiffness: float = 60.0
## Friction on the swing (low = keeps rocking).
@export_range(0.0, 30.0, 0.1) var chute_swing_damping: float = 5.0
## How much the canopy follows the air flow (1 = fully trails your motion).
@export_range(0.0, 1.0, 0.05) var chute_tilt_follow: float = 0.55
## Most the canopy tilts, degrees.
@export_range(0, 90, 1) var chute_max_tilt: float = 40.0
## How much the body leans with the canopy.
@export_range(0.0, 1.0, 0.05) var chute_body_lean: float = 0.35

@export_group("Dash")
@export_range(100, 2000, 10) var dash_speed: float = 620.0
@export_range(0.02, 0.6, 0.01) var dash_time: float = 0.14

@export_group("Attack (pick)")
## Off = every press is a quick tap (Tal's mine style).
@export var charge_enabled: bool = false
## Anticipation pause between pressing attack and the hit.
@export_range(0.0, 0.5, 0.01) var windup_time: float = 0.16
## Time after the hit before you can swing again.
@export_range(0.0, 0.8, 0.01) var recovery_time: float = 0.22
## Run speed multiplier while swinging.
@export_range(0.0, 1.0, 0.05) var swing_move_multiplier: float = 0.7
## Falling gravity multiplier while swinging in the air (a little hang).
@export_range(0.0, 1.5, 0.05) var air_attack_gravity_multiplier: float = 0.45

@export_group("Pogo bounce")
## Upward speed when an air hit lands on something.
@export_range(100, 1400, 10) var bounce_velocity: float = 600.0
## Gravity multiplier from a bounce until you land. Lower = floatier.
@export_range(0.1, 1.5, 0.05) var bounce_gravity_multiplier: float = 0.6
## Falling gravity multiplier while bouncing.
@export_range(0.2, 3.0, 0.05) var bounce_fall_gravity_multiplier: float = 1.25
## Recovery is shortened by this after a bounce, to chain hits.
@export_range(0.0, 1.0, 0.05) var bounce_recovery_multiplier: float = 0.35

@export_group("Pogo control")
## Share of sideways speed kept on a pogo (low = the bounce goes straight up).
@export_range(0.0, 1.0, 0.05) var bounce_horizontal_keep: float = 1.0
## Seconds after a pogo with weak steering.
@export_range(0.0, 1.0, 0.01) var bounce_control_lock_time: float = 0.0
## Steering strength during the lock (0 = none).
@export_range(0.0, 1.0, 0.05) var bounce_air_control_multiplier: float = 1.0
## Seconds for steering to fade back in after the lock.
@export_range(0.0, 1.0, 0.01) var bounce_control_ramp_time: float = 0.0
## Gravity multiplier at the top of a bounce (the hang). 1 = none.
@export_range(0.05, 1.5, 0.05) var bounce_apex_gravity_multiplier: float = 1.0
## "At the top" while vertical speed is below this.
@export_range(0, 400, 5) var bounce_apex_threshold: float = 80.0
## Small hop off an enemy that isn't stunned (no refills). Shot = stun = full pogo.
@export_range(0, 1000, 10) var enemy_hop_velocity: float = 260.0

@export_group("Camera")
## Most the camera zooms out on a big climb (below 1 = zoom out). 1 = off.
@export_range(0.5, 1.2, 0.01) var camera_apex_zoom: float = 0.78
## Climb (px above where you left the ground) before any zoom. Normal jump ~100.
@export_range(0, 800, 5) var camera_zoom_start_height: float = 130.0
## Climb (px) that gives the full zoom out.
@export_range(50, 1500, 10) var camera_zoom_full_height: float = 380.0
## Seconds to ease out (higher = gentler).
@export_range(0.05, 3.0, 0.05) var camera_zoom_out_time: float = 0.7
## Seconds it stays zoomed out after you land.
@export_range(0.0, 2.0, 0.05) var camera_zoom_hold: float = 0.35
## Seconds to ease back in.
@export_range(0.05, 3.0, 0.05) var camera_zoom_in_time: float = 0.9
## Zoom while talking (above 1 = closer). 1 = off.
@export_range(1.0, 1.6, 0.01) var camera_talk_zoom: float = 1.15

@export_group("Secondary shot")
## Speed of the thrown blade (px/s).
@export_range(100, 2000, 10) var shot_speed: float = 900.0
## How far it flies before it fizzles out (px).
@export_range(32, 1500, 8) var shot_range: float = 420.0
## Seconds between shots.
@export_range(0.0, 5.0, 0.05) var shot_cooldown: float = 1.0
## Short anticipation before the shot leaves your hand.
@export_range(0.0, 0.3, 0.01) var shot_windup: float = 0.07

@export_group("Flinch (getting hurt)")
## Seconds you can't steer after getting hurt.
@export_range(0.0, 1.5, 0.01) var flinch_time: float = 0.4
## The little shove away from what hurt you (x sideways, y upward).
@export var flinch_knockback: Vector2 = Vector2(140, 220)
## Seconds of blinking invincibility after a hit (counts from the hit).
@export_range(0.0, 3.0, 0.05) var flinch_invuln_time: float = 1.0
## How much of the gravity applies during the flinch (lower = hangs a bit).
@export_range(0.0, 1.5, 0.05) var flinch_gravity_multiplier: float = 0.8

@export_group("Hard landing (plop)")
@export var plop_enabled: bool = false
@export_range(100, 2000, 10) var hard_fall_height: float = 430.0
