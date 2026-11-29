## OreNode: a VEIN in the tower. Veins are permanent stairs: you pogo off
## them to climb, and each hit knocks ore loose. The ore falls (almost)
## straight down and lands on the nearest surface below.
##
## TOWER RULES (see Combo for the "set"):
##   * a vein yields ore ONCE per set. Hit it again before you touch the
##     floor and it still bounces you, but gives no ore and no combo
##     (it goes dim so you can see it's spent). Touching the floor recharges it.
##   * `tier` above your pick tier = you can't mine it yet: weak bounce,
##     a dull grey clunk and a lock number, so you know to come back later.
##
## It sits on the "resources" physics layer like trees, so the player's
## attack finds it, but the player walks/jumps in front of it (no collision).
class_name OreNode
extends StaticBody2D

@export_group("Tool")
@export var preferred_tool: StringName = &"pickaxe"
## Damage multiplier for the wrong tool (an axe on a rock).
@export_range(0.0, 1.0) var wrong_tool_multiplier: float = 0.15

@export_group("Tier")
## The ore level: 1 copper, 2 tin, 3 iron. You need a pick of at least
## this tier to mine it, and it sets the base-ore cut
## (GameState.ORE_LEVEL_REDUCTION).
@export_range(1, 5) var tier: int = 1
## Bounce strength (x normal) when your pick is too weak for this vein.
@export_range(0.0, 1.0) var weak_bounce_factor: float = 0.45

@export_group("Drops")
@export var ore_item: ItemData
## Damage worth one ore at 100% mining on copper. The starting pick's
## tap (6 damage) = ~1 copper, before the combo.
@export var damage_per_ore: float = 6.0
@export var max_ores_per_hit: int = 6
## A stackable secondary (stone), dropped by any tool.
@export var secondary_item: ItemData
@export_range(0.0, 1.0) var secondary_chance: float = 0.5
## Most ore one hit can give WITH the combo multiplier on top.
@export var max_ores_with_combo: int = 14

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
var _lock_label: Label

@onready var visual: Node2D = $Visual
@onready var sparks: CPUParticles2D = $Sparks


func _ready() -> void:
	# Color the placeholder from the exports, so each ore type is just a
	# different set of Inspector values on the same scene.
	# Size: the placeholder art and circle are drawn at radius 24.
	if not is_equal_approx(radius, 24.0):
		var k := radius / 24.0
		for c in visual.get_children():
			c.scale = Vector2.ONE * k
		var cs := $CollisionShape2D as CollisionShape2D
		cs.shape = cs.shape.duplicate()
		(cs.shape as CircleShape2D).radius = radius
	$Visual/Rock.color = rock_color
	for v in $Visual/Veins.get_children():
		v.color = vein_color
	sparks.color = vein_color.lightened(0.3)
	add_to_group("veins")
	_lock_label = Label.new()
	var ls := LabelSettings.new()
	ls.font_size = 14
	ls.font_color = Color(0.8, 0.8, 0.85)
	ls.outline_size = 4
	ls.outline_color = Color(0, 0, 0)
	_lock_label.label_settings = ls
	_lock_label.text = ["", "I", "II", "III", "IV", "V"][tier]
	_lock_label.position = Vector2(-12, -10)
	_lock_label.size = Vector2(24, 20)
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lock_label)
	Combo.set_closed.connect(_on_set_closed)
	GameState.progress_changed.connect(_refresh_look)
	_refresh_look()


func can_mine() -> bool:
	return GameState.pick_tier >= tier


## How hard you bounce off this vein (1 = normal). The player asks this
## BEFORE delivering the hit.
func get_bounce_factor(tool_type: StringName) -> float:
	var right_tool := preferred_tool == &"" or tool_type == preferred_tool
	return 1.0 if right_tool and can_mine() else weak_bounce_factor


func _refresh_look() -> void:
	var locked := not can_mine()
	_lock_label.visible = locked
	var used := Combo.is_vein_used(self)
	for v in $Visual/Veins.get_children():
		if locked:
			v.color = vein_color.lerp(Color(0.35, 0.35, 0.38), 0.7)
		elif used:
			v.color = vein_color.darkened(0.6)
		else:
			v.color = vein_color


func _on_set_closed() -> void:
	_refresh_look()


func is_hittable() -> bool:
	return not _depleted


func take_hit(hit: HitInfo) -> void:
	var dmg := hit.damage
	var right_tool := preferred_tool == &"" or hit.tool_type == preferred_tool
	if not right_tool:
		dmg = maxf(1.0, roundf(dmg * wrong_tool_multiplier))
		if randf() < 0.5:
			FX.popup_text(global_position + Vector2(0, -50), "need a %s" % preferred_tool, Color(0.8, 0.8, 0.8), 14)

	# Too hard for your pick: a dull clunk, no ore, no combo.
	if right_tool and not can_mine():
		_clunk(hit.direction)
		FX.popup_text(global_position + Vector2(0, -48), "too hard (needs pick %s)" % _lock_label.text, Color(0.7, 0.7, 0.75), 14)
		return

	_shake(hit.direction)

	# Already used this set: still a stair, but spent.
	if Combo.is_vein_used(self):
		FX.popup_text(global_position + Vector2(0, -44), "spent", Color(0.6, 0.6, 0.65), 13)
		return

	Combo.register_vein(self)
	FX.damage_number(global_position + Vector2(-hit.direction * 8, -40 - randf() * 20), int(dmg), hit.is_crit, hit.is_perfect)
	sparks.restart()
	if hit.source and hit.source.has_method("on_vein_yield"):
		hit.source.on_vein_yield()

	# Drops: ore = damage share x mining% x (1 - ore level cut) x combo.
	# Fractions are rolled (0.45 = 45% chance of one ore), so a hard ore
	# can give nothing on a lone hit; the combo is how you make it pay.
	if right_tool and ore_item:
		var mult := Combo.multiplier()
		var base := minf(dmg / damage_per_ore, max_ores_per_hit) * GameState.base_ore_factor(tier)
		var amount := base * mult
		var n := mini(int(amount) + (1 if randf() < fmod(amount, 1.0) else 0), max_ores_with_combo)
		for i in n:
			_drop(ore_item, 1, -hit.direction)
		Combo.add_set_ore(n)
		if n == 0:
			FX.popup_text(global_position + Vector2(0, -62), "crumbs", Color(0.65, 0.6, 0.55), 13)
		elif mult > 1.0:
			FX.popup_text(global_position + Vector2(30, -62), "x%.1f" % mult, Color(1.0, 0.85, 0.4), 18)
	if secondary_item and randf() < secondary_chance:
		_drop(secondary_item, randi_range(1, 2), -hit.direction)
	_refresh_look()
	if depletes_on_hit:
		_deplete()


## The "you can't mine this yet" feedback: grey, heavy, short.
func _clunk(dir: float) -> void:
	if _shake_tween:
		_shake_tween.kill()
	visual.position = Vector2(-dir * 2, 0)
	visual.modulate = Color(0.6, 0.6, 0.7)
	_shake_tween = create_tween()
	_shake_tween.tween_property(visual, "position", Vector2.ZERO, 0.08)
	_shake_tween.parallel().tween_property(visual, "modulate", Color.WHITE, 0.25)
	var old := sparks.color
	sparks.color = Color(0.55, 0.55, 0.6)
	sparks.amount = 5
	sparks.restart()
	FX.shake(0.05)
	await get_tree().create_timer(0.5, false).timeout
	if is_inside_tree():
		sparks.color = old
		sparks.amount = 12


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
	# Ore pops out a little and falls almost straight down, so it lands on
	# the nearest surface under this vein (and you know where to collect it).
	var vel := Vector2(side * randf_range(10, 70) + randf_range(-30, 30), randf_range(-160, -60))
	var wi := WorldItem.spawn(item, amount, global_position + Vector2(side * 6, 10), get_parent(), vel)
	wi.add_to_group("trip_ore")
