## LevelBounds: the size of the level, on the tile grid.
##
## * In the editor it draws the level's outline (and a faint grid), so you
##   see how much room you have. Change `size_tiles` and it redraws.
## * The "Paint border walls" button paints solid tiles all around the edge
##   (on the `walls` layer), so the level is closed in one click.
## * In the game it stops the camera at the edges, and anything that falls
##   out of the bounds is sent back to the spawn point.
##
## The node's position is the top-left corner of the level. Keep it on the
## grid (a multiple of tile_size) so the outline matches the tiles.
@tool
class_name LevelBounds
extends Node2D

## Level size in tiles (width, height).
@export var size_tiles: Vector2i = Vector2i(80, 40):
	set(v):
		size_tiles = Vector2i(maxi(4, v.x), maxi(4, v.y))
		queue_redraw()
@export var tile_size: int = 32:
	set(v):
		tile_size = maxi(4, v)
		queue_redraw()
## The tile layer the border button paints into.
@export var walls: TileMapLayer
## How thick the painted border is, in tiles.
@export_range(1, 10) var border_thickness: int = 2
## Show the faint tile grid in the editor.
@export var show_grid: bool = true:
	set(v):
		show_grid = v
		queue_redraw()
## Falling this many px below the bottom edge respawns you.
@export var fall_margin: float = 64.0
## Stop the camera at the level's edges.
@export var clamp_camera: bool = true

@export_tool_button("Paint border walls", "TileMap") var _paint_button = paint_border
@export_tool_button("Clear tiles outside bounds", "Remove") var _clear_button = clear_outside


func get_rect_px() -> Rect2:
	return Rect2(global_position, Vector2(size_tiles * tile_size))


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and clamp_camera:
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			var r := get_rect_px()
			cam.limit_left = int(r.position.x)
			cam.limit_top = int(r.position.y)
			cam.limit_right = int(r.end.x)
			cam.limit_bottom = int(r.end.y)
			cam.reset_smoothing()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var r := get_rect_px().grow(fall_margin)
	for p in get_tree().get_nodes_in_group("player"):
		if not r.has_point(p.global_position) and p.has_method("respawn"):
			p.respawn()


## Paints a frame of solid tiles around the level, inside the bounds.
func paint_border() -> void:
	if walls == null:
		push_warning("LevelBounds: set the 'walls' TileMapLayer first.")
		return
	var origin := Vector2i((global_position - walls.global_position) / tile_size)
	for x in size_tiles.x:
		for y in size_tiles.y:
			var edge := x < border_thickness or y < border_thickness \
				or x >= size_tiles.x - border_thickness or y >= size_tiles.y - border_thickness
			if edge:
				walls.set_cell(origin + Vector2i(x, y), 0, Vector2i(0, 0))


## Removes painted tiles that ended up outside the level (on the walls layer).
func clear_outside() -> void:
	if walls == null:
		return
	var origin := Vector2i((global_position - walls.global_position) / tile_size)
	var inside := Rect2i(origin, size_tiles)
	for cell in walls.get_used_cells():
		if not inside.has_point(cell):
			walls.erase_cell(cell)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var size := Vector2(size_tiles * tile_size)
	if show_grid:
		var g := Color(1, 1, 1, 0.06)
		for x in range(0, size_tiles.x + 1):
			draw_line(Vector2(x * tile_size, 0), Vector2(x * tile_size, size.y), g, 1.0)
		for y in range(0, size_tiles.y + 1):
			draw_line(Vector2(0, y * tile_size), Vector2(size.x, y * tile_size), g, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.55, 0.2, 0.9), false, 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(6, -8), "Level %d x %d tiles (%d x %d px)" % [size_tiles.x, size_tiles.y, size.x, size.y],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.55, 0.2))
