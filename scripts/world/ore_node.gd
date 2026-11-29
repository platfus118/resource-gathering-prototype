## OreNode: a rock in the mine wall. The harder you hit, the more ore flies out.
## By default it never depletes. With `depletes_on_hit` on (iron, high up in
## the mine) it crumbles after ONE hit and grows back after `respawn_time`.
## That changes the climb: you can't pogo on the same rock, you have to keep
## moving to the next one.
##
## It sits on the "resources" physics layer like trees, so the player's
## attack finds it, but the player walks/jumps in front of it (no collision).
## That's also what makes the air-bounce work: you can be right in front of
## an ore in mid-air, hit it, and pogo off it.
class_name OreNode
extends StaticBody2D

@export_group("Tool")
@export var preferred_tool: StringName = &"pickaxe"
## Damage multiplier for the wrong tool (an axe on a rock).
@export_range(0.0, 1.0) var wrong_tool_multiplier: float = 0.15

@export_group("Drops")
@export var ore_item: ItemData
## One ore flies out per this much damage (with some randomness).
## A tap of 6 damage = ~1 ore, a charged crit of 30 = ~5.
@export var damage_per_ore: float = 6.0
@export var max_ores_per_hit: int = 6
## A stackable secondary (stone), dropped by any tool.
@export var secondary_item: ItemData
@export_range(0.0, 1.0) var secondary_chance: float = 0.5

@export_group("Depleting")
## Crumble after a single hit, then come back after respawn_time seconds.
@export var depletes_on_hit: bool = false
@export var respawn_time: float = 1.25

@export_group("Look")
@export var rock_color: Color = Color(0.42, 0.4, 0.43)
@export var vein_color: Color = Color(0.85, 0.5, 0.3)
@export var radius: float = 24.0

var _shake_tween: Tween
var _depleted := false

@onready var visual: Node2D = $Visual
@onready var sparks: CPUParticles2D = $Sparks


func _ready() -> void:
	# Color the placeholder from the exports, so each ore type is just a
	# different set of Inspector values on the same scene.
	$Visual/Rock.color = rock_color
	for v in $Visual/Veins.get_children():
		v.color = vein_color
	sparks.color = vein_color.lightened(0.3)


func is_hittable() -> bool:
	return not _depleted


func take_hit(hit: HitInfo) -> void:
	var dmg := hit.damage
	var right_tool := preferred_tool == &"" or hit.tool_type == preferred_tool
	if not right_tool:
		dmg = maxf(1.0, roundf(dmg * wrong_tool_multiplier))
		if randf() < 0.5:
			FX.popup_text(global_position + Vector2(0, -50), "need a %s" % preferred_tool, Color(0.8, 0.8, 0.8), 14)

	Combo.register_hit()
	FX.damage_number(global_position + Vector2(-hit.direction * 8, -40 - randf() * 20), int(dmg), hit.is_crit, hit.is_perfect)
	_shake(hit.direction)
	sparks.restart()

	# Drops: more damage = more ore. randf() adds a "maybe one more" roll.
	if right_tool and ore_item:
		var n := clampi(int(dmg / damage_per_ore + randf()), 1, max_ores_per_hit)
		for i in n:
			_drop(ore_item, 1, -hit.direction)
	if secondary_item and randf() < secondary_chance:
		_drop(secondary_item, randi_range(1, 2), -hit.direction)
	if depletes_on_hit:
		_deplete()


func _deplete() -> void:
	# WHY a flag + is_hittable() instead of removing the node: the player's
	# attack (and the boomerang) already skip anything whose is_hittable()
	# is false, so no other code needs to change. Keeping the node also
	# means it comes back in exactly the same spot.
	_depleted = true
	if _shake_tween:
		_shake_tween.kill()
	visual.position = Vector2.ZERO
	# Shrink to a dark little "socket" so you can see where it will return.
	var t := create_tween()
	t.tween_property(visual, "scale", Vector2.ONE * 0.45, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(visual, "modulate", Color(0.35, 0.35, 0.4, 0.6), 0.12)
	await get_tree().create_timer(respawn_time, false).timeout
	if not is_inside_tree():
		return
	_depleted = false
	# Pop back with a little overshoot + flash, so you notice it's ready.
	var r := create_tween()
	visual.modulate = Color(2, 2, 2)
	r.tween_property(visual, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	r.parallel().tween_property(visual, "modulate", Color.WHITE, 0.2)


func _shake(dir: float) -> void:
	# a quick knock + white flash. Pure visual.
	if _shake_tween:
		_shake_tween.kill()
	visual.position = Vector2(-dir * 5, 0)
	visual.modulate = Color(2, 2, 2)
	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "position", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_shake_tween.parallel().tween_property(visual, "modulate", Color.WHITE, 0.12)


func _drop(item: ItemData, amount: int, side: float) -> void:
	# Ores burst out in a fan, mostly toward the player and upward.
	var vel := Vector2(side * randf_range(30, 200) + randf_range(-60, 60), randf_range(-380, -200))
	WorldItem.spawn(item, amount, global_position + Vector2(side * 10, -6), get_parent(), vel)
