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

# ---------------------------------------------------------------- tower progress
# Everything the player has unlocked in the tower (pick tier, light, parachute,
# movement tech, camps). Lives here so it survives scene changes and resets.
# Anything that looks different after an upgrade (vein locks, the light)
# listens to `progress_changed` and redraws itself.
signal progress_changed

## Everything below is SET by the skill tree (SkillTree.buy), read by the game.
## 1 = starting pick. Pick N mines ore level N (1 copper, 2 tin, 3 iron).
var pick_tier: int = 1
## Visibility branch level, index into LIGHT_RADII. Small steps on purpose.
var light_level: int = 0
const LIGHT_RADII := [95.0, 125.0, 160.0, 200.0]
## Mining branch level. Each level adds MINING_STEP to your base ore.
var mining_level: int = 0
const MINING_STEP := 0.25
## How much each ore level cuts your base ore (index = ore level).
## Copper 0%, tin -40%, iron -70%. Stacked with mining like this:
##   base ore = mining% x (1 - reduction)   e.g. 150% on iron = 1.5 x 0.3 = 0.45
## so each new ore is hard again even after a few mining upgrades.
const ORE_LEVEL_REDUCTION := [0.0, 0.0, 0.4, 0.7]
## The parachute is the first thing you craft.
var has_parachute: bool = false
## Seconds of glide in a full canopy.
var chute_capacity: float = 2.2
## Movement tech, found lying in the tower.
var has_jump_reset: bool = false
var has_dash: bool = false
## camp_id -> true once you've reached that camp.
var camps_unlocked := {}
## skill line id -> level bought (see SkillTree).
var skill_levels := {}
## gate_id -> true once broken, so it stays broken.
var broken_gates := {}


func light_radius() -> float:
	return LIGHT_RADII[clampi(light_level, 0, LIGHT_RADII.size() - 1)]


## 1.0 = 100%. Mining I = 1.25, Mining II = 1.5 ...
func mining_multiplier() -> float:
	return 1.0 + MINING_STEP * mining_level


## Base ore per vein hit for an ore of this level, before the combo.
func base_ore_factor(ore_level: int) -> float:
	var red: float = ORE_LEVEL_REDUCTION[clampi(ore_level, 0, ORE_LEVEL_REDUCTION.size() - 1)]
	return mining_multiplier() * (1.0 - red)


func notify_progress() -> void:
	progress_changed.emit()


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
	# F = fullscreen, Escape = back to a normal window.
	# (Escape only does this while fullscreen, so it stays free for a pause
	# menu or closing panels later.)
	if event.is_action_pressed("toggle_fullscreen"):
		_to_fullscreen()
	elif event.is_action_pressed("exit_fullscreen") and _is_fullscreen():
		_to_window()
		get_viewport().set_input_as_handled()


func _is_fullscreen() -> bool:
	var m := get_window().mode
	return m == Window.MODE_FULLSCREEN or m == Window.MODE_EXCLUSIVE_FULLSCREEN


func _to_fullscreen() -> void:
	var w := get_window()
	# crisp whole-number pixel scaling in fullscreen (the project setting)
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	w.mode = Window.MODE_FULLSCREEN


## A normal, movable, resizable window: 2/3 of the screen, centred.
##
## WHY it waits two frames: on Windows, leaving fullscreen is not instant.
## The OS first puts the window back to the size it had BEFORE fullscreen,
## and the game started fullscreen, so that "before" size is the project's
## 4K override, i.e. as big as the screen. If we set our size in the same
## frame, Windows' restore lands after it and wins, which left a
## screen-sized window. Waiting lets the restore finish, then ours sticks.
##
## WHY the scaling switches to fractional: the project scales the 1280x720
## game by whole numbers only (x1, x2, x3) to keep pixels crisp. In a window
## that's, say, 1700 px wide, the biggest whole number that fits is x1, so
## the game drew at 1280x720 with black bars around it. Fractional scaling
## fills the window. F switches back to whole-number scaling.
func _to_window() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	await get_tree().process_frame
	await get_tree().process_frame
	if w.mode != Window.MODE_WINDOWED:   # e.g. Windows restored it maximized
		w.mode = Window.MODE_WINDOWED
	w.borderless = false
	w.unresizable = false
	var screen := DisplayServer.screen_get_usable_rect(w.current_screen)
	var size := Vector2i(screen.size * 2 / 3)
	w.size = size
	w.position = screen.position + (screen.size - size) / 2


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
