## ChoppableTree: a resource node with HP that drops logs and falls over.
##
## Lifecycle:  STANDING --(hp hits 0)--> FALLING --(settles)--> burst into logs
##                     \-> leaves a Stump behind, which regrows a tree later.
##
## WHY is the whole tree a RigidBody2D?
## While standing it is "frozen" (acts like a static wall the physics engine
## ignores pushing). When it dies we simply un-freeze it and give it a shove
## at the top: real physics makes it topple, roll and thud. No hand-made
## falling animation needed, and every fall is slightly different.
##
## The trunk does NOT collide with the player (different physics layer),
## so you walk in front of trees like in Maple Story.
class_name ChoppableTree
extends RigidBody2D

@export_group("Health")
@export var max_hp: float = 40.0
## Which tool this resource wants. Other tools/bare hands do reduced damage.
@export var preferred_tool: StringName = &"axe"
## Damage multiplier for the wrong tool (a pickaxe on a tree). The wrong
## tool also never knocks logs loose, only the bonus item (acorns).
@export_range(0.0, 1.0) var wrong_tool_multiplier: float = 0.15

@export_group("Drops")
@export var log_item: ItemData
## When HP drops below this fraction, ONE log is knocked loose (a little
## reward mid-chop). Set to 0 to turn it off.
@export_range(0.0, 1.0) var half_hp_log_at: float = 0.5
## Logs that burst out when the fallen tree disappears (the main payout).
@export var logs_on_fall_min: int = 3
@export var logs_on_fall_max: int = 3
## A stackable bonus drop, to test stacking in the inventory.
@export var bonus_item: ItemData
@export_range(0.0, 1.0) var bonus_drop_chance_per_hit: float = 0.15
@export var bonus_drop_max: int = 1

@export_group("Falling")
## Shove applied at the top of the tree when it dies.
## Scaled up by how charged the killing blow was.
@export var fall_impulse: float = 5000.0
## The killing blow's damage is compared to this. A hit of this much damage
## gives the normal fall; double damage = double shove, and so on.
@export var fall_reference_damage: float = 14.0
## Limits for that ratio (so tiny hits still topple, huge ones don't go to orbit).
@export var fall_strength_min: float = 0.8
@export var fall_strength_max: float = 2.5
## Above this strength the tree is also LAUNCHED (flies), not just tipped.
@export var launch_threshold: float = 1.4
## Launch impulse per point of strength above the threshold (x = sideways, y = up).
@export var launch_impulse: Vector2 = Vector2(3500, 5000)
## After falling, wait at least this long before bursting into logs...
@export var min_lie_time: float = 1.2
## ...but never longer than this.
@export var max_lie_time: float = 3.5

## Freeze-frame when the tree is felled (seconds). Longer than a normal hit
## so the killing blow feels like an event.
@export var felled_hitstop: float = 0.06
## How slow time gets during that freeze (0 = full stop, 1 = no freeze).
@export_range(0.0, 1.0) var felled_hitstop_time_scale: float = 0.3

@export_group("Regrow")
@export var stump_scene: PackedScene
## Seconds until the stump grows a new tree. 0 = never.
@export var regrow_time: float = 15.0

@export_group("Look")
@export var wobble_degrees: float = 5.0
@export var top_height: float = 175.0      # where leaves burst / impulse applies

enum State { STANDING, FALLING, GONE }
var state: State = State.STANDING
var hp: float

var _hit_drops := 0
var _fall_timer := 0.0
var _thudded := false
var _hp_bar_alpha := 0.0
var _wobble_tween: Tween

@onready var visual: Node2D = $Visual
@onready var stump_visual: Node2D = $StumpVisual
@onready var leaves: CPUParticles2D = $Visual/Leaves


func _ready() -> void:
	hp = max_hp
	freeze = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_hp_bar_alpha = maxf(0.0, _hp_bar_alpha - delta * 0.4)
	queue_redraw()
	if state != State.FALLING:
		return
	_fall_timer += delta
	var settled := linear_velocity.length() < 15.0 and absf(angular_velocity) < 0.3
	if (_fall_timer > min_lie_time and settled) or _fall_timer > max_lie_time:
		_burst_into_logs()


# ======================================================================
#  Called by the player's attack. Any object with take_hit() can be hit.
#  (This is "duck typing": the player doesn't care if it's a tree, a rock
#  or an enemy, just that it has a take_hit function.)
# ======================================================================
func is_hittable() -> bool:
	return state == State.STANDING


func take_hit(hit: HitInfo) -> void:
	if state != State.STANDING:
		return
	var dmg := hit.damage
	var right_tool := preferred_tool == &"" or hit.tool_type == preferred_tool
	if not right_tool:
		dmg = maxf(1.0, roundf(dmg * wrong_tool_multiplier))
		if randf() < 0.5:
			FX.popup_text(global_position + Vector2(0, -120), "need an %s" % preferred_tool, Color(0.8, 0.8, 0.8), 14)
	hp -= dmg
	Combo.register_hit()
	_hp_bar_alpha = 1.0

	FX.damage_number(global_position + Vector2(-hit.direction * 10, -110 - randf() * 30), int(dmg), hit.is_crit, hit.is_perfect)
	_wobble(hit.direction, hit.charge)
	leaves.restart()

	var hit_height := -60.0 - randf() * 40.0
	# One log the first time HP crosses the threshold (but not on the
	# killing blow: the fall pays out then anyway).
	if right_tool and log_item and _hit_drops == 0 and hp > 0.0 and hp <= max_hp * half_hp_log_at:
		_hit_drops += 1
		_drop(log_item, 1, Vector2(0, hit_height), -hit.direction)
	if bonus_item and randf() < bonus_drop_chance_per_hit:
		_drop(bonus_item, randi_range(1, bonus_drop_max), Vector2(0, -top_height), -hit.direction)

	if hp <= 0.0:
		_fall(hit)


func _wobble(dir: float, charge: float) -> void:
	# Tree bends away from the hit then springs back. Pure visual.
	if _wobble_tween:
		_wobble_tween.kill()
	var amount := deg_to_rad(wobble_degrees * (1.0 + charge))
	visual.rotation = 0.0
	_wobble_tween = create_tween()
	_wobble_tween.tween_property(visual, "rotation", amount * dir, 0.05)
	_wobble_tween.tween_property(visual, "rotation", -amount * dir * 0.4, 0.12)
	_wobble_tween.tween_property(visual, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _drop(item: ItemData, amount: int, local_offset: Vector2, side: float) -> void:
	# Pop items out toward the player's side, a bit randomized.
	var vel := Vector2(side * randf_range(60, 170), randf_range(-320, -200))
	WorldItem.spawn(item, amount, global_position + local_offset + Vector2(side * 16, 0), get_parent(), vel)


func _fall(hit: HitInfo) -> void:
	state = State.FALLING
	_hp_bar_alpha = 0.0
	if _wobble_tween:
		_wobble_tween.kill()
	visual.rotation = 0.0

	# Leave a stump where we stood (a separate static body you can stand on).
	stump_visual.visible = false
	if stump_scene:
		var stump := stump_scene.instantiate()
		stump.position = position
		stump.regrow_time = regrow_time
		stump.tree_scene = load(scene_file_path) if scene_file_path != "" else null
		get_parent().add_child.call_deferred(stump)

	FX.shake(0.35)
	FX.hitstop(felled_hitstop, felled_hitstop_time_scale)
	Combo.register_fell()

	# Unfreeze, wait one physics frame so the engine registers it, then shove
	# the TOP of the tree in the hit direction. Pushing high up = rotation.
	freeze = false
	await get_tree().physics_frame
	# Reactivity: the harder the final blow, the harder it falls.
	var strength := clampf(hit.damage / fall_reference_damage, fall_strength_min, fall_strength_max)
	apply_impulse(Vector2(hit.direction * fall_impulse * strength, 0.0), Vector2(0.0, -top_height))
	# Really strong blows also launch the whole trunk through the air.
	var extra := strength - launch_threshold
	if extra > 0.0:
		apply_central_impulse(Vector2(hit.direction * launch_impulse.x, -launch_impulse.y) * extra)


func _on_body_entered(_body: Node) -> void:
	# The "thud" when the canopy hits the ground.
	if state == State.FALLING and not _thudded and absf(rotation) > deg_to_rad(50):
		_thudded = true
		FX.shake(0.5)
		FX.hitstop(0.05)
		leaves.restart()


func _burst_into_logs() -> void:
	state = State.GONE
	FX.shake(0.25)
	var n := randi_range(logs_on_fall_min, logs_on_fall_max)
	for i in n:
		# spread logs along the length of the fallen trunk
		var along := lerpf(30.0, top_height, float(i) / maxf(1.0, n - 1))
		var pos := to_global(Vector2(0, -along))
		WorldItem.spawn(log_item, 1, pos + Vector2(0, -10), get_parent(), Vector2(randf_range(-90, 90), randf_range(-300, -180)))
	# quick fade then remove
	freeze = true
	collision_layer = 0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)


func play_grow_in() -> void:
	visual.scale = Vector2(0.2, 0.2)
	var t := create_tween()
	t.tween_property(visual, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	# Little HP bar above the tree, fades out a while after the last hit.
	if state != State.STANDING or _hp_bar_alpha <= 0.0:
		return
	var w := 60.0
	var r := Rect2(Vector2(-w * 0.5, -top_height - 70), Vector2(w, 6))
	var a := minf(1.0, _hp_bar_alpha * 3.0)
	draw_rect(r.grow(2), Color(0, 0, 0, 0.6 * a))
	draw_rect(Rect2(r.position, Vector2(w * clampf(hp / max_hp, 0, 1), r.size.y)), Color(0.4, 0.9, 0.3, a))
