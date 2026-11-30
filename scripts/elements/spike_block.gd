## SpikeBlock: a solid block covered in spikes on every side. You can't walk
## through it, and touching it from any side = flinch.
## Size is in tiles; the node's position is the block's top-left corner.
@tool
class_name SpikeBlock
extends StaticBody2D

@export var size_tiles: Vector2i = Vector2i(1, 1):
	set(v):
		size_tiles = Vector2i(maxi(1, v.x), maxi(1, v.y))
		_rebuild()
## Size of one tile in px. 0 = automatic: matches the level's Walls layer.
@export var tile_size: int = 0:
	set(v):
		tile_size = v
		_rebuild()
@export var block_color: Color = Color(0.32, 0.28, 0.33)
@export var spike_color: Color = Color(0.85, 0.85, 0.9)
## How far the hurt zone reaches past the block's edge (px).
@export_range(0, 16) var hurt_margin: int = 5:
	set(v):
		hurt_margin = v
		_rebuild()

var _body_shape: CollisionShape2D
var _area: HazardArea
var _area_shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 1   # world: solid like a wall
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _body_shape == null:
		_body_shape = CollisionShape2D.new()
		_body_shape.shape = RectangleShape2D.new()
		add_child(_body_shape)
		_area = HazardArea.new()
		_area_shape = CollisionShape2D.new()
		_area_shape.shape = RectangleShape2D.new()
		_area.add_child(_area_shape)
		add_child(_area)
	var size := Vector2(size_tiles * _ts())
	(_body_shape.shape as RectangleShape2D).size = size
	_body_shape.position = size * 0.5
	(_area_shape.shape as RectangleShape2D).size = size + Vector2.ONE * hurt_margin * 2
	_area_shape.position = size * 0.5
	queue_redraw()


func _draw() -> void:
	var size := Vector2(size_tiles * _ts())
	draw_rect(Rect2(Vector2.ZERO, size), block_color)
	var h := 8.0
	var step := _ts() * 0.5
	# points along all four edges
	for i in int(size.x / step):
		var x := i * step
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + step * 0.5, -h), Vector2(x + step, 0)]), spike_color)
		draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x + step * 0.5, size.y + h), Vector2(x + step, size.y)]), spike_color)
	for i in int(size.y / step):
		var y := i * step
		draw_colored_polygon(PackedVector2Array([Vector2(0, y), Vector2(-h, y + step * 0.5), Vector2(0, y + step)]), spike_color)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x, y), Vector2(size.x + h, y + step * 0.5), Vector2(size.x, y + step)]), spike_color)


## The tile size in use: the Inspector value, or the level's Walls tiles.
func _ts() -> int:
	if tile_size > 0:
		return tile_size
	var walls := owner.get_node_or_null("Walls") as TileMapLayer if owner else null
	if walls and walls.tile_set:
		return walls.tile_set.tile_size.x
	return 32
