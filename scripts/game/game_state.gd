## GameState: data that must SURVIVE changing scenes (Autoload).
##
## WHY? When Godot changes scene, every node in the old scene is deleted,
## including the Player and its Inventory node. Autoloads are never deleted,
## so we keep the inventory's DATA here. The Inventory node in each scene
## just points at these arrays instead of owning its own copy.
## (Arrays are passed "by reference" in GDScript: both names point at the
## same array, so changing one changes the other.)
##
## It also handles the scene switch itself (with a quick fade to black).
extends Node

## Inventory data (shared with every scene's Inventory node).
var inventory_slots: Array = []
var hand: ItemData = null
var inventory_initialized := false
## The starting tool is given only once per play session.
var starting_items_given := false

## Which spawn point (Marker2D name) the player should appear at after
## a scene change. Empty = wherever the Player is placed in the scene.
var next_spawn: String = ""

## Unique pickups already taken (so the greataxe doesn't respawn every time
## you come back to the forest). Filled by WorldItem.persistent_id.
var collected_pickups := {}

## Saved state of furnaces (keyed by node path), so the logs and ores
## you put in are still there when you come back from the mine.
var furnace_data := {}

@export var fade_time: float = 0.25

var _fade: ColorRect
var _changing := false


func _ready() -> void:
	# A full-screen black rectangle on top of everything, for fades.
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


## Fade out, swap scene, fade in. `spawn` = name of a Marker2D in the
## "spawn_points" group of the new scene.
func change_scene(scene_path: String, spawn: String = "") -> void:
	if _changing:
		return
	_changing = true
	next_spawn = spawn
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, fade_time)
	await t.finished
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	t = create_tween()
	t.tween_property(_fade, "color:a", 0.0, fade_time)
	_changing = false
