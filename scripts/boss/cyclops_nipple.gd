## CyclopsNipple: a bounce pad on the giant's chest.
##
## A backup stepping stone: you can pogo off it like a closed eye (same
## bounce, same streak and parachute refill), but it never hurts the giant.
## Switch them all off with the tuning's `nipples_enabled` (they vanish
## and stop being bounceable) if the fight turns out too easy.
##
## Like the eyes, it's a layer-4 body with the three "vein promises"
## (is_hittable / get_bounce_factor / take_hit), so the player's own pogo
## code handles the bounce.
## The art is made in code if there's no "Visual" child: add your own
## Sprite2D named Visual to replace it.
class_name CyclopsNipple
extends StaticBody2D

@export var tuning: CyclopsTuning
@export var radius: float = 20.0
@export var areola_color: Color = Color(0.55, 0.3, 0.42)
@export var nub_color: Color = Color(0.68, 0.38, 0.5)

var visual: Node2D
## False while the giant hides behind the rocks (phase 1): not bounceable.
## The boss sets this.
var revealed := true
var _knock_tween: Tween


func _ready() -> void:
	add_to_group("cyclops_nipples")
	collision_layer = 8   # layer 4: the pick finds it, pogo-able
	collision_mask = 0
	if tuning == null:
		tuning = load("res://tuning/cyclops/cyclops_default.tres")
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	cs.shape = shape
	add_child(cs)
	visual = get_node_or_null("Visual") as Node2D
	if visual == null:
		visual = Node2D.new()
		visual.name = "Visual"
		add_child(visual)
		visual.add_child(_disc(radius, areola_color))
		visual.add_child(_disc(radius * 0.4, nub_color, Vector2(0, -1)))
		visual.add_child(_disc(radius * 0.15, nub_color.lightened(0.35), Vector2(-2, -3)))
	refresh()


func _disc(r: float, c: Color, offset := Vector2.ZERO) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(offset + Vector2.from_angle(TAU * i / 20.0) * Vector2(r, r * 0.85))
	p.polygon = pts
	p.color = c
	return p


## Show/hide from the tuning toggle (the boss calls this every frame, so
## the B-panel checkbox works live).
func refresh() -> void:
	visible = tuning.nipples_enabled


func is_hittable() -> bool:
	return tuning.nipples_enabled and revealed


func get_bounce_factor(_tool_type: StringName) -> float:
	return 1.0


func take_hit(hit: HitInfo) -> void:
	# same rewards as a closed eye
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
	# a little jiggle (it's a bounce pad, not a damage hit)
	if _knock_tween:
		_knock_tween.kill()
	visual.position = Vector2(-hit.direction * 4, 3)
	_knock_tween = create_tween()
	_knock_tween.tween_property(visual, "position", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
