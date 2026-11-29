## Gate: a solid block of rock that closes a passage. Hit it with a pick of
## `tier` or better and it breaks for good. A weaker pick just clunks (the
## same grey feedback as a locked vein), so you know to come back.
##
## It's on BOTH the world layer (you stand on it / can't walk through) and
## the resources layer (your attack finds it).
class_name Gate
extends StaticBody2D

## Unique id so a broken gate stays broken when the scene reloads.
@export var gate_id: String = "gate"
@export_range(1, 5) var tier: int = 2
@export var size: Vector2 = Vector2(48, 120)
@export var color: Color = Color(0.32, 0.3, 0.36)

var _poly: Polygon2D
var _label: Label


func _ready() -> void:
	if GameState.broken_gates.has(gate_id):
		queue_free()
		return
	collision_layer = 1 | 8
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -size.y * 0.5)
	add_child(cs)
	_poly = Polygon2D.new()
	var h := size * 0.5
	_poly.polygon = PackedVector2Array([Vector2(-h.x, -size.y), Vector2(h.x, -size.y), Vector2(h.x, 0), Vector2(-h.x, 0)])
	_poly.color = color
	add_child(_poly)
	# cracks, so it reads as "breakable"
	for i in 3:
		var c := Line2D.new()
		c.width = 2
		c.default_color = color.darkened(0.5)
		var y := -size.y * (0.25 + 0.25 * i)
		c.points = PackedVector2Array([Vector2(-h.x + 4, y), Vector2(-4, y - 10), Vector2(6, y + 6), Vector2(h.x - 4, y - 4)])
		add_child(c)
	_label = Label.new()
	var ls := LabelSettings.new()
	ls.font_size = 18
	ls.outline_size = 4
	ls.outline_color = Color.BLACK
	_label.label_settings = ls
	_label.text = ["", "I", "II", "III", "IV", "V"][tier]
	_label.size = Vector2(40, 24)
	_label.position = Vector2(-20, -size.y * 0.5 - 12)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func is_hittable() -> bool:
	return true


func get_bounce_factor(_tool_type: StringName) -> float:
	return 0.45


func take_hit(hit: HitInfo) -> void:
	if hit.tool_type == &"pickaxe" and GameState.pick_tier >= tier:
		_break()
		return
	FX.popup_text(global_position + Vector2(0, -size.y - 16), "needs pick %s" % _label.text, Color(0.7, 0.7, 0.75), 15)
	_poly.position.x = -hit.direction * 2
	var t := create_tween()
	t.tween_property(_poly, "position:x", 0.0, 0.1)
	FX.shake(0.06)


func _break() -> void:
	GameState.broken_gates[gate_id] = true
	FX.shake(0.4)
	FX.hitstop(0.08)
	FX.popup_text(global_position + Vector2(0, -size.y - 16), "Gate broken!", Color(1, 0.9, 0.5), 22)
	# chunks fly out
	for i in 10:
		var p := Polygon2D.new()
		var r := randf_range(4, 9)
		p.polygon = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r * 0.6), Vector2(r * 0.7, r), Vector2(-r * 0.8, r * 0.7)])
		p.color = color.lightened(randf_range(0.0, 0.2))
		p.global_position = global_position + Vector2(randf_range(-size.x, size.x) * 0.5, -randf() * size.y)
		get_parent().add_child(p)
		var t := p.create_tween()
		var to := p.position + Vector2(randf_range(-120, 120), randf_range(-60, 160))
		t.tween_property(p, "position", to, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(p, "modulate:a", 0.0, 0.6)
		t.tween_callback(p.queue_free)
	queue_free()
