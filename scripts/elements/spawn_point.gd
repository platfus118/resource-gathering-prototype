## SpawnPoint: where the player starts, and where they come back to after
## falling out of the level. Only one per level (the Level Elements dock
## moves the existing one instead of adding a second).
##
## @tool = this script also runs INSIDE the editor, which is how it can draw
## its little flag there. Anything gameplay-related is skipped in the editor
## with `Engine.is_editor_hint()`.
@tool
class_name SpawnPoint
extends Marker2D


func _ready() -> void:
	add_to_group("level_spawn")
	queue_redraw()


func _draw() -> void:
	# Only drawn in the editor: in the game the player stands here anyway.
	if not Engine.is_editor_hint():
		return
	draw_rect(Rect2(-11, -40, 22, 40), Color(0.92, 0.42, 0.3, 0.45))
	draw_line(Vector2(14, 0), Vector2(14, -56), Color(0.9, 0.9, 0.9), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(15, -56), Vector2(36, -49), Vector2(15, -42)]), Color(0.3, 0.9, 0.5))
	draw_string(ThemeDB.fallback_font, Vector2(-18, 14), "SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
