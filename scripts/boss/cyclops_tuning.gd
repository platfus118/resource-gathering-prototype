## CyclopsTuning: every number that decides how the Blind Cyclops fight
## plays, in one file (tuning/cyclops/cyclops_default.tres).
##
## WHY a Resource and not @export vars on the boss itself:
##   * you can keep several versions side by side (cyclops_easy.tres,
##     cyclops_brutal.tres) and swap them by dragging one onto the boss,
##   * the eyes, the main eye, the projectiles and the boss all read the
##     SAME file, so a value only ever lives in one place,
##   * the in-game panel (B, editor only) edits this same object live and
##     can save it back to disk.
##
## Presets live in res://tuning/cyclops/ (their own folder, so they never
## show up in the movement panel's preset list). The B panel lists them.
##
## Every value is read at the moment it's used, so changing one while the
## fight runs takes effect on the next eye / shot / phase.
##
## Times are in seconds. HP and damage are in the same units as the
## numbers that pop up when you hit something (a tap with the pick is ~6).
class_name CyclopsTuning
extends Resource

@export_group("Boss HP and phases")
## The giant's total health.
@export_range(10, 3000, 5) var boss_max_hp: float = 300.0
## Damage on a small eye ALSO hurts the giant, times this (1 = same amount).
@export_range(0.0, 3.0, 0.05) var eye_damage_to_boss: float = 1.0
## THE FOUR PHASES (each starts when HP drops to that fraction):
##   1  only the small eyes; the giant hides behind the rocks
##   2  the giant rises (nipples + main eye appear), eyes keep cycling
##   3  spike floor + main eye volleys
##   4  the main eye stays open and shoots every few seconds
@export_range(0.05, 0.99, 0.01) var phase_2_at: float = 0.75
@export_range(0.05, 0.95, 0.01) var phase_3_at: float = 0.4
@export_range(0.0, 0.9, 0.01) var phase_4_at: float = 0.25
## When every small eye is dead, the giant dies too, whatever HP is left.
@export var all_eyes_dead_kills_boss: bool = true

@export_group("Phase transitions")
## Phase 2: how long the giant takes to rise from behind the rocks.
@export_range(0.2, 10.0, 0.1) var phase_2_transition_time: float = 3.0
## Phase 3: the "the floor is changing" warning before the spikes come up.
@export_range(0.0, 10.0, 0.1) var phase_3_transition_time: float = 3.0
## Phase changes pull the camera out to show the whole arena (so you see
## the spikes come up even while you're high in the air), then back.
@export var phase_camera_enabled: bool = true
## Seconds to glide out to the full arena.
@export_range(0.1, 3.0, 0.05) var phase_camera_out_time: float = 0.9
## Seconds to glide back to the player.
@export_range(0.1, 3.0, 0.05) var phase_camera_back_time: float = 0.9
## Extra seconds to stay zoomed out after the change has happened.
@export_range(0.0, 3.0, 0.05) var phase_camera_hold_after: float = 0.5
## Phase 4: a short roar before it starts.
@export_range(0.0, 10.0, 0.1) var phase_4_transition_time: float = 1.2
## Seconds after the fight starts before the first eye opens.
@export_range(0.0, 10.0, 0.1) var start_delay: float = 1.5

@export_group("The giant: hiding and rising")
## Phase 1: how far down the giant sits (px), so he's hidden behind the
## rocks. He rises by this much in phase 2.
@export_range(0, 1200, 5) var giant_hidden_depth: float = 300.0
## Phase 1: he's further back, so smaller (1 = full size). He grows to
## full size as he steps forward.
@export_range(0.3, 1.0, 0.01) var giant_hidden_scale: float = 0.8
## Phase 1: how dark the giant is while he hides (a shape in the gloom
## behind the rocks). 1 = black, 0 = normal colours.
@export_range(0.0, 1.0, 0.05) var giant_hidden_darkness: float = 0.8
## The big "THE BLIND CYCLOPS" title when he rises.
@export var show_boss_title: bool = true
## Seconds after the rise starts before the title fades in.
@export_range(0.0, 10.0, 0.1) var boss_title_delay: float = 1.6

@export_group("HP bar")
## Size of the boss HP bar at the bottom of the screen (px).
@export_range(200, 1200, 10) var hp_bar_width: float = 760.0
@export_range(6, 48, 1) var hp_bar_height: float = 22.0
## The "chip" = the bright piece of bar that shows the damage you just
## did. It holds still this long after a hit...
@export_range(0.0, 2.0, 0.05) var hp_bar_chip_hold: float = 0.6
## ...then drains at this speed (fraction of the full bar per second).
@export_range(0.05, 3.0, 0.05) var hp_bar_chip_drain: float = 0.5
@export var hp_bar_chip_color: Color = Color(1.0, 0.88, 0.5)
## The red fill flashes white for this long on every hit.
@export_range(0.0, 0.5, 0.01) var hp_bar_flash_time: float = 0.08

@export_group("The giant: head searching for you")
## He's blind: his head turns toward where he THINKS you are, even with
## the eye shut. Off = the head stays still.
@export var head_search: bool = true
## He hears where you WERE this many seconds ago (he's always a bit late).
@export_range(0.0, 3.0, 0.05) var head_hearing_delay: float = 0.5
## He holds his guess for a random time between these (s), then guesses
## again: that hold is what makes it look like searching, not tracking.
@export_range(0.05, 5.0, 0.05) var head_hold_min: float = 0.5
@export_range(0.05, 5.0, 0.05) var head_hold_max: float = 1.3
## How wrong a guess can be (px, random each guess).
@export_range(0.0, 400.0, 5.0) var head_guess_error: float = 70.0
## How quickly the head swings to a new guess (higher = snappier).
@export_range(0.5, 20.0, 0.1) var head_turn_speed: float = 3.0
## How far the head can shift toward you (px, sideways and up/down).
@export_range(0.0, 200.0, 1.0) var head_max_shift_x: float = 60.0
@export_range(0.0, 200.0, 1.0) var head_max_shift_y: float = 22.0
## How far it can tilt (degrees).
@export_range(0.0, 45.0, 0.5) var head_max_tilt: float = 9.0
## The main eye's pupil looks at the same guess (not straight at you).
@export var main_eye_looks_at_guess: bool = true

@export_group("Small eyes: size")
## Eyeball size (1 = the original). Scales the art and the hit circle.
@export_range(0.5, 3.0, 0.05) var eye_size: float = 1.35
## Show the stalks the eyes sit on (they grow from the floor up).
@export var eye_stems: bool = true

@export_group("Small eyes: open / close cycle")
## How many small eyes can be open at the same time.
@export_range(1, 8) var eyes_open_at_once: int = 1
## Gap after an eye closes before the next one opens.
@export_range(0.0, 10.0, 0.05) var next_eye_delay: float = 0.8
## Never open the eye that just closed (if another is available).
@export var never_same_eye_twice: bool = true
## The lid opening animation (the eye can't be hurt until it's fully open).
@export_range(0.05, 2.0, 0.05) var eye_open_anim_time: float = 0.25
## How long an eye stays open (looking at you, damageable).
@export_range(0.2, 20.0, 0.1) var open_time: float = 4.0
## Hits that make it close early. 0 = only the timer closes it.
@export_range(0, 20) var hits_to_close: int = 3
## The telegraph: pupil snaps to the centre and the eye glows red.
@export_range(0.1, 5.0, 0.05) var aggressive_time: float = 1.4
## Can you still hurt it while it's charging (a last-chance punish)?
@export var damageable_while_charging: bool = true
## How long the red ring stays out.
@export_range(0.1, 5.0, 0.05) var attack_time: float = 1.0
## Red ring size (px from the eye's centre).
@export_range(30, 300, 1) var attack_ring_radius: float = 95.0
## How fast the ring pops out to full size.
@export_range(0.0, 1.0, 0.01) var attack_ring_grow_time: float = 0.12

@export_group("Small eyes: attack telegraph look")
## How bright the red glow around a charging eye gets (0 = none).
@export_range(0.0, 1.0, 0.05) var charge_glow_strength: float = 0.9
## Size of that glow, in eye-widths (1 = just the eyeball).
@export_range(1.0, 4.0, 0.05) var charge_glow_size: float = 2.6
## How fast the glow throbs at the END of the charge (it starts slow and
## speeds up, like a heartbeat before the hit). Pulses per second.
@export_range(0.0, 20.0, 0.5) var charge_pulse_speed: float = 9.0
## How strongly the whole eyeball turns red while charging (0..1).
@export_range(0.0, 1.0, 0.05) var charge_eye_tint: float = 0.8
## The faint preview of the ring during the charge (its brightest alpha).
@export_range(0.0, 1.0, 0.05) var ring_preview_alpha: float = 0.2
## The burst: the ring overshoots to this many times its size, then
## settles back (1 = no overshoot).
@export_range(1.0, 2.0, 0.05) var ring_burst_overshoot: float = 1.25
## The burst flash brightness (1 = no flash).
@export_range(1.0, 4.0, 0.1) var ring_burst_flash: float = 2.5
## Camera shake when the ring bursts out.
@export_range(0.0, 1.0, 0.05) var ring_burst_shake: float = 0.3

@export_group("Small eyes: hit feedback")
## How far the eye shakes side to side when a hit DAMAGES it (px).
## Hits on a closed eye only get a small knock.
@export_range(0.0, 30.0, 0.5) var hit_wiggle_strength: float = 9.0
## How many back-and-forth shakes before it settles.
@export_range(1, 10) var hit_wiggle_swings: int = 5
## How long the whole wiggle takes.
@export_range(0.05, 1.5, 0.05) var hit_wiggle_time: float = 0.25
## A red silhouette shown for this long right before the white blinks
## (0 = no red flash).
@export_range(0.0, 0.3, 0.005) var hit_red_flash_time: float = 0.05
@export var hit_red_color: Color = Color(1.0, 0.15, 0.1)
## The white flash: how many blinks...
@export_range(1, 8) var hit_flash_blinks: int = 3
## ...how long each blink is on (and off), in seconds...
@export_range(0.01, 0.2, 0.005) var hit_flash_on_time: float = 0.045
## ...and how solid the white is (1 = pure white silhouette).
@export_range(0.0, 1.0, 0.05) var hit_flash_alpha: float = 1.0

@export_group("Small eyes: health")
## Each eye's own health (separate from the giant's).
@export_range(1, 1000, 1) var eye_max_hp: float = 60.0
## Damage of your secondary shot (C) on an OPEN eye.
@export_range(0, 200, 1) var eye_shot_damage: float = 10.0
## Pick damage on an open eye is multiplied by this.
@export_range(0.0, 5.0, 0.05) var eye_hit_damage_multiplier: float = 1.0
## Below this fraction of its HP the eye shows veins + a red vignette.
@export_range(0.0, 1.0, 0.01) var damaged_look_at: float = 0.5
## The "about to die" warning (shaking, flashing) before it falls.
@export_range(0.0, 5.0, 0.05) var death_telegraph_time: float = 1.0

@export_group("Small eyes: bouncing")
## Veins refill a bit of parachute only the FIRST time you hit them per set
## (until you touch the floor). In this fight you're meant to never touch
## the floor, so by default EVERY hit on an eye refills it.
@export var refill_chute_every_hit: bool = true
## Same idea for the combo counter: every hit keeps the streak going.
@export var count_every_hit_in_combo: bool = true

@export_group("Main eye")
## Allow the main eye volley in phase 2 too (normally it starts in phase 3).
@export var main_eye_in_phase_2: bool = false
## Phase 3: seconds from the phase starting to the first volley.
@export_range(0.0, 30.0, 0.1) var main_eye_first_delay: float = 3.0
## Phase 3: seconds between one volley ending and the next starting.
@export_range(0.5, 60.0, 0.1) var main_eye_interval: float = 9.0
## The big lid opening/closing animation.
@export_range(0.05, 3.0, 0.05) var main_eye_open_anim_time: float = 0.6
## Phase 3: wait after opening before the first shot.
@export_range(0.0, 10.0, 0.1) var volley_first_shot_delay: float = 1.5
## Phase 3: shots per volley.
@export_range(1, 10) var volley_shots: int = 2
## Phase 3: wait between shots in a volley.
@export_range(0.0, 10.0, 0.1) var volley_shot_gap: float = 1.5
## Phase 3: wait after the last shot before it closes.
@export_range(0.0, 10.0, 0.1) var volley_close_delay: float = 1.5
## Phase 3: this much damage during ONE opening makes it close early
## (and the small eyes come back). 0 = never closes early.
@export_range(0, 500, 1) var main_eye_damage_to_close: float = 30.0
## Phase 4: seconds between shots (the eye stays open).
@export_range(0.3, 20.0, 0.1) var phase_4_shot_interval: float = 3.0
## Phase 4: keep the small eyes opening/closing while the main eye is open.
@export var phase_4_small_eyes_cycle: bool = true
## The red-tint charge before every shot (the telegraph).
@export_range(0.0, 3.0, 0.05) var shot_charge_time: float = 0.7
## Damage of your secondary shot (C) on the main eye.
@export_range(0, 200, 1) var main_eye_shot_damage: float = 20.0
## Pick hits on the main eye (if you get up there) are multiplied by this.
@export_range(0.0, 5.0, 0.05) var main_eye_pick_damage_multiplier: float = 1.0

@export_group("Homing projectile")
@export_range(20, 1000, 5) var projectile_speed: float = 210.0
## How fast it can turn toward you (degrees per second). Low = easy to dodge.
@export_range(0, 720, 5) var projectile_turn_rate: float = 110.0
@export_range(0.5, 20.0, 0.1) var projectile_lifetime: float = 3.0
@export_range(4, 60, 1) var projectile_radius: float = 12.0
## Your shot (C) destroys it.
@export var projectile_shootable: bool = true
## Your pick destroys it, and in the air you pogo off it.
@export var projectile_pogoable: bool = true

@export_group("Spikes")
## How tall the floor and ceiling spikes are (px).
@export_range(10, 128, 1) var spike_height: float = 44.0
## Phase 3: when the main eye opens, spikes come out of the CEILING too,
## so bouncing up to the main eye is dangerous (shoot it instead).
@export var ceiling_spikes_in_phase_3: bool = true
## Phase 4 (main eye always open): ceiling spikes stay out.
@export var ceiling_spikes_in_phase_4: bool = true
## The ceiling's red warning before its spikes come out.
@export_range(0.0, 3.0, 0.05) var ceiling_spike_warning_time: float = 0.6
## On = touching the spikes (floor or ceiling) kills you (R to retry), like level spikes.
## Off = it hurts and pops you back up (handy while tuning).
@export var spike_floor_kills: bool = true
## The pop when spike_floor_kills is off.
@export_range(200, 1500, 10) var spike_pop_velocity: float = 750.0

@export_group("Nipples")
## Two bounce pads on the giant's chest: backup stepping stones when eyes
## are dead. They never damage him. Off = gone.
@export var nipples_enabled: bool = true

@export_group("Testing")
## When the spike floor is up (phase 3+), respawning puts you in the air
## above the left-most living eye instead of on the spikes, so you can
## pogo straight back in. (Testing only: the real game won't respawn you
## mid-fight.)
@export var respawn_above_eye: bool = true
## How high above that eye you appear (px).
@export_range(40, 600, 10) var respawn_height_above_eye: float = 160.0
## Start the fight at this fraction of HP (0.7 = straight into phase 2).
@export_range(0.01, 1.0, 0.01) var start_hp_fraction: float = 1.0
## The phase / eye-state text under the HP bar.
@export var show_debug_text: bool = true
