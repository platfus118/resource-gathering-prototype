## LevelBounds: the size of the level, taken from what you PAINT.
##
## HOW IT WORKS (fit_to_tiles on, the default): the level is the rectangle
## around every tile painted on the Walls and Platforms layers. So to make
## the level bigger, just paint further out. The orange outline in the
## editor follows your painting live, and the label shows the size.
## In the game it:
##   * stops the camera at the edges (so you never see past your walls)
##   * sends you back to the spawn point if you fall out
##   * stretches a sibling Polygon2D called "Background" to fill the level
##
## WHY derive it from the tiles: painting is the fun, direct part. A separate
## "size" number you have to keep in sync with the painting is one more
## thing to forget, so the painting IS the size.
##
## Turn fit_to_tiles off to type a fixed size in tiles instead (then the
## node's position is the top-left corner).
@tool
class_name LevelBounds
extends Node2D

## On = the level is exactly as big as what you painted.
@export var fit_to_tiles: bool = true:
	set(v):
		fit_to_tiles = v
		_refresh()
## The tile layers that define the level. Empty = every TileMapLayer in
## the level.
@export var layers: Array[TileMapLayer] = []
## Only used when fit_to_tiles is off: level size in tiles.
@export var size_tiles: Vector2i = Vector2i(80, 40):
	set(v):
		size_tiles = Vector2i(maxi(4, v.x), maxi(4, v.y))
		_refresh()
@export var tile_size: int = 32
## Falling this many px past an edge respawns you.
@export var fall_margin: float = 64.0
## Stop the camera at the level's edges.
@export var clamp_camera: bool = true
## Resize the sibling "Background" Polygon2D to the level.
@export var fit_background: bool = true
## Show a faint tile grid inside the level in the editor.
@export var show_grid: bool = false:
	set(v):
		show_grid = v
		queue_redraw()

## Kept for older scenes that set it; `layers` replaces it.
@export var walls: TileMapLayer

var _rect := Rect2()     # the level in world pixels


func _ready() -> void:
	set_notify_transform(true)
	_refresh()
	if Engine.is_editor_hint():
		return
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and clamp_camera:
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = int(_rect.position.x)
			cam.limit_top = int(_rect.position.y)
			cam.limit_right = int(_rect.end.x)
			cam.limit_bottom = int(_rect.end.y)
			cam.reset_smoothing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_refresh()


func get_rect_px() -> Rect2:
	return _rect


func _get_layers() -> Array[TileMapLayer]:
	var out: Array[TileMapLayer] = []
	for l in layers:
		if l:
			out.append(l)
	# none listed = every tile layer in the level, so a new layer you add
	# (a second wall layer, a background layer...) counts too
	if out.is_empty() and get_parent():
		for l in get_parent().find_children("*", "TileMapLayer", true, false):
			out.append(l)
	if out.is_empty() and walls:
		out.append(walls)
	return out


## Works out the level rectangle (in world pixels) and redraws.
func _refresh() -> void:
	if not is_inside_tree():
		return
	if fit_to_tiles:
		var r := Rect2()
		var first := true
		for l in _get_layers():
			var used := l.get_used_rect()
			if used.size == Vector2i.ZERO:
				continue
			var ts := Vector2(l.tile_set.tile_size) if l.tile_set else Vector2(tile_size, tile_size)
			var px := Rect2(l.to_global(Vector2(used.position) * ts), Vector2(used.size) * ts)
			r = px if first else r.merge(px)
			first = false
		_rect = r
	else:
		_rect = Rect2(global_position, Vector2(size_tiles * tile_size))
	if fit_background:
		var bg := get_parent().get_node_or_null("Background") as Polygon2D if get_parent() else null
		if bg and _rect.size != Vector2.ZERO:
			var a := bg.to_local(_rect.position)
			var b := bg.to_local(_rect.end)
			var poly := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
			if bg.polygon != poly:
				bg.polygon = poly
	queue_redraw()


var _poll := 0.0

## In the editor, check a few times a second whether the painting changed
## (TileMapLayer doesn't send a signal for every painted tile).
func _process(delta: float) -> void:
	if not Engine.is_editor_hint() or not fit_to_tiles:
		return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.2
	_refresh()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _rect.size == Vector2.ZERO:
		return
	var r := _rect.grow(fall_margin)
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("is_dead") and p.is_dead():
			continue   # a dead player flies off screen on purpose; R respawns
		if not r.has_point(p.global_position) and p.has_method("respawn"):
			p.respawn()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var local := Rect2(to_local(_rect.position), _rect.size)
	if _rect.size == Vector2.ZERO:
		draw_string(ThemeDB.fallback_font, Vector2(6, -8), "Level bounds: paint some Walls tiles", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.55, 0.2))
		return
	if show_grid:
		var g := Color(1, 1, 1, 0.06)
		var x := local.position.x
		while x <= local.end.x:
			draw_line(Vector2(x, local.position.y), Vector2(x, local.end.y), g, 1.0)
			x += tile_size
		var y := local.position.y
		while y <= local.end.y:
			draw_line(Vector2(local.position.x, y), Vector2(local.end.x, y), g, 1.0)
			y += tile_size
	draw_rect(local, Color(1.0, 0.55, 0.2, 0.9), false, 3.0)
	var tiles := Vector2i(_rect.size / tile_size)
	draw_string(ThemeDB.fallback_font, local.position + Vector2(6, -8),
		"Level %d x %d tiles  (paint further out to grow it)" % [tiles.x, tiles.y],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.55, 0.2))
