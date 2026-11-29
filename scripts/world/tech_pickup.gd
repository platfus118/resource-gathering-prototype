## TechPickup: a glowing orb in the tower that teaches a movement tech.
## Touch it and you have it for good (jump reset or dash).
class_name TechPickup
extends Area2D

## "jump_reset" or "dash"
@export_enum("jump_reset", "dash") var tech: String = "jump_reset"

const INFO := {
	"jump_reset": {"name": "Jump Reset", "how": "Every bounce gives you one air jump.", "color": Color(0.5, 1.0, 0.7)},
	"dash": {"name": "Dash", "how": "Shift / L: dash sideways. Refills on a bounce or landing.", "color": Color(0.6, 0.7, 1.0)},
}

var _orb: Polygon2D


func _ready() -> void:
	if _has():
		queue_free()
		return
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = 18
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	var c: Color = INFO[tech].color
	_orb = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector2(cos(a), sin(a)) * 10.0)
	_orb.polygon = pts
	_orb.color = c
	add_child(_orb)
	var light := PointLight2D.new()
	light.set_script(load("res://scripts/fx/flicker_light.gd"))
	light.color = c
	light.set("radius", 70.0)
	light.set("base_energy", 0.9)
	add_child(light)
	var t := _orb.create_tween().set_loops()
	t.tween_property(_orb, "position:y", -6.0, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(_orb, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	body_entered.connect(_on_body_entered)


func _has() -> bool:
	return GameState.has_jump_reset if tech == "jump_reset" else GameState.has_dash


func _on_body_entered(body: Node) -> void:
	if not body is Player:
		return
	if tech == "jump_reset":
		GameState.has_jump_reset = true
	else:
		GameState.has_dash = true
	GameState.notify_progress()
	FX.popup_text(global_position + Vector2(0, -40), INFO[tech].name + "!", INFO[tech].color, 26)
	FX.popup_text(global_position + Vector2(0, -10), INFO[tech].how, Color.WHITE, 15)
	FX.shake(0.2)
	queue_free()
