## The little bar over the player's head. Pure drawing, no logic.
## The player sets value / perfect / overcharged every frame.
extends Node2D

@export var size: Vector2 = Vector2(44, 7)
@export var fill_color: Color = Color(1.0, 0.85, 0.3)
@export var perfect_color: Color = Color(0.4, 1.0, 1.0)
@export var overcharged_color: Color = Color(0.9, 0.3, 0.25)

var value: float = 0.0
var perfect: bool = false
var overcharged: bool = false
var _flash := 0.0


func _process(delta: float) -> void:
	_flash += delta
	queue_redraw()   # ask Godot to call _draw() again this frame


func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	draw_rect(r.grow(2), Color(0.1, 0.07, 0.05))
	draw_rect(r, Color(0.25, 0.2, 0.15))
	var c := fill_color
	if perfect:
		# flash between cyan and white = "release NOW"
		c = perfect_color.lerp(Color.WHITE, 0.5 + 0.5 * sin(_flash * 40.0))
	elif overcharged:
		c = overcharged_color
	draw_rect(Rect2(r.position, Vector2(size.x * value, size.y)), c)
