## FX: global "juice" helpers. Registered as an Autoload (Project Settings >
## Globals), so ANY script can call FX.shake(0.3), FX.hitstop(0.05), etc.
##
## WHY an autoload?
## Juice is requested from everywhere (trees, player, items...). Instead of
## every object needing a reference to the camera, they all call one global
## helper, and the helper finds the camera. One place to tune feel.
extends Node

## Multiplies every shake request. Set to 0 to turn screenshake off.
var shake_scale: float = 1.0
## Turn hitstop (tiny freeze on impact) on/off.
var hitstop_enabled: bool = true

var _hitstop_end := 0.0


## Adds "trauma" to the camera (0..1). Small hits ~0.15, big ones ~0.5.
func shake(amount: float) -> void:
	var cam := get_tree().get_first_node_in_group("shake_camera")
	if cam and cam.has_method("add_trauma"):
		cam.add_trauma(amount * shake_scale)


## Freezes (almost) time for a few hundredths of a second.
## WHY: this is the single biggest trick for making hits feel heavy.
## Fighting games and Maple Story-likes all do it.
## If a hitstop is already running, a longer request extends it (so a
## tree-felling freeze isn't cut short by the normal hit freeze).
func hitstop(duration: float, time_scale: float = 0.05) -> void:
	if not hitstop_enabled or duration <= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_hitstop_end = maxf(_hitstop_end, now + duration)
	Engine.time_scale = minf(Engine.time_scale, time_scale)


func _process(_delta: float) -> void:
	# Uses real clock time, because hitstop itself slows game time.
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() / 1000.0 >= _hitstop_end:
		Engine.time_scale = 1.0


## Maple Story style floating number.
func damage_number(world_pos: Vector2, amount: int, crit: bool = false, perfect: bool = false) -> void:
	var text := str(amount)
	var color := Color(1.0, 0.55, 0.2)          # normal: orange
	var font_size := 26
	if crit:
		color = Color(1.0, 0.9, 0.2)            # crit: yellow, bigger
		font_size = 38
		text += "!"
	if perfect:
		color = Color(0.5, 1.0, 1.0)            # perfect release: cyan
	_float_text(world_pos, text, color, font_size, crit)


## Generic floating text, e.g. "Inventory full", "+1 Log".
func popup_text(world_pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 18) -> void:
	_float_text(world_pos, text, color, font_size, false)


## Floating text lives on its own layer that follows the camera, so a dark
## CanvasModulate (like in the mine) doesn't dim the numbers.
var _text_layer: CanvasLayer


func _ready() -> void:
	_text_layer = CanvasLayer.new()
	_text_layer.layer = 5
	_text_layer.follow_viewport_enabled = true
	add_child(_text_layer)


func _float_text(world_pos: Vector2, text: String, color: Color, font_size: int, punch: bool) -> void:
	var scene := _text_layer
	var label := Label.new()
	var ls := LabelSettings.new()
	ls.font_size = font_size
	ls.font_color = color
	ls.outline_size = 4  # Godot counts both sides: 4 = a 2px ring
	ls.outline_color = Color(0.15, 0.05, 0.0)
	label.label_settings = ls
	label.text = text
	label.z_index = 100
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scene.add_child(label)
	# center the label on the point (size is known after text is set)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	label.global_position = world_pos - label.size * 0.5 + Vector2(randf_range(-10, 10), 0)

	# Animation: pop in, float up, fade out. Tweens are like keyframes in code.
	var t := label.create_tween()
	label.scale = Vector2.ONE * (1.8 if punch else 1.3)
	t.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(label, "position:y", label.position.y - 50, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.5)
	t.tween_callback(label.queue_free)
