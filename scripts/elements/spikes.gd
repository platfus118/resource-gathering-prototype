## Spikes: a strip of spikes you stick on a platform, wall or ceiling.
## Set its length in TILES and which way the points face; it redraws in the
## editor while you change the numbers.
##
## Spikes don't block you (they aren't solid): put them ON a platform tile.
## Touching them = flinch (see Player.take_damage).
@tool
class_name Spikes
extends Node2D

enum Facing { UP, DOWN, LEFT, RIGHT }

## How many tiles long the strip is.
@export_range(1, 64) var length_tiles: int = 3:
	set(v):
		length_tiles = v
		_rebuild()
## Which way the points face. UP = sitting on top of a floor.
@export var facing: Facing = Facing.UP:
	set(v):
		facing = v
		_rebuild()
## Size of one tile in px. 0 = automatic: matches the level's Walls layer.
@export var tile_size: int = 0:
	set(v):
		tile_size = v
		_rebuild()
## Spike height in pixels.
@export_range(4, 32) var spike_height: int = 14:
	set(v):
		spike_height = v
		_rebuild()
@export var color: Color = Color(0.85, 0.85, 0.9):
	set(v):
		color = v
		queue_redraw()

var _area: HazardArea
var _shape: CollisionShape2D


func _ready() -> void:
	_rebuild()


## The node's position is the CORNER where the strip starts (top-left of the
## first tile), so it lines up with the tile grid when snapped.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _area == null:
		_area = HazardArea.new()
		_area.kills = true   # ground spikes kill; spike blocks and enemies only stagger
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		_area.add_child(_shape)
		add_child(_area)   # not owned by the scene = rebuilt each time, never saved
	var r := _strip_rect()
	# the hurt box is a bit smaller than the drawing (forgiving)
	(_shape.shape as RectangleShape2D).size = r.size - Vector2(6, 6).min(r.size * 0.5)
	_shape.position = r.get_center()
	queue_redraw()


## The rectangle the spikes occupy, in local pixels.
func _strip_rect() -> Rect2:
	var L := float(length_tiles * _ts())
	var h := float(spike_height)
	var t := float(_ts())
	match facing:
		Facing.UP:    return Rect2(0, t - h, L, h)
		Facing.DOWN:  return Rect2(0, 0, L, h)
		Facing.LEFT:  return Rect2(t - h, 0, h, L)
		_:            return Rect2(0, 0, h, L)


func _draw() -> void:
	var r := _strip_rect()
	var n := length_tiles * 2   # two points per tile
	var horizontal := facing == Facing.UP or facing == Facing.DOWN
	var step := (r.size.x if horizontal else r.size.y) / n
	for i in n:
		var a: Vector2
		var b: Vector2
		var tip: Vector2
		match facing:
			Facing.UP:
				a = Vector2(r.position.x + i * step, r.end.y)
				b = a + Vector2(step, 0)
				tip = Vector2(a.x + step * 0.5, r.position.y)
			Facing.DOWN:
				a = Vector2(r.position.x + i * step, r.position.y)
				b = a + Vector2(step, 0)
				tip = Vector2(a.x + step * 0.5, r.end.y)
			Facing.LEFT:
				a = Vector2(r.end.x, r.position.y + i * step)
				b = a + Vector2(0, step)
				tip = Vector2(r.position.x, a.y + step * 0.5)
			_:
				a = Vector2(r.position.x, r.position.y + i * step)
				b = a + Vector2(0, step)
				tip = Vector2(r.end.x, a.y + step * 0.5)
		draw_colored_polygon(PackedVector2Array([a, tip, b]), color)
		draw_polyline(PackedVector2Array([a, tip, b]), color.darkened(0.45), 1.0)


## The tile size in use: the Inspector value, or the level's Walls tiles.
func _ts() -> int:
	if tile_size > 0:
		return tile_size
	var walls := owner.get_node_or_null("Walls") as TileMapLayer if owner else null
	if walls and walls.tile_set:
		return walls.tile_set.tile_size.x
	return 32
