## LevelTitle: the big "arriving somewhere" title when a level starts,
## e.g.  LEVEL 1  /  Baby's First Steps
##
## It fades in slowly, holds, and fades out, with a gentle wave on the
## name and thin lines either side, so it feels like an event and not a
## popup. Then it removes itself.
##
## WHY slow fades: a fast pop reads as a notification; a slow fade in and a
## longer fade out read as a moment (the Souls-style "new area" feeling).
class_name LevelTitle
extends CanvasLayer

const FADE_IN := 1.0
const HOLD := 2.2
const FADE_OUT := 1.6


## Shows "number" small on top and "title" big underneath.
static func show_title(tree: SceneTree, number: String, title: String) -> void:
	# a quick switch shouldn't stack two titles on top of each other
	for n in tree.root.get_children():
		if n is LevelTitle:
			n.queue_free()
	var t := LevelTitle.new()
	t._build(number, title)
	# call_deferred: at game start the level's _ready runs while Godot is
	# still adding the first scene to the root, and the root refuses new
	# children at that moment (that's why the very first title never showed).
	# Deferred = "do it at the end of this frame", when the root is free.
	tree.root.add_child.call_deferred(t)


func _build(number: String, title: String) -> void:
	layer = 30
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var col := VBoxContainer.new()
	col.anchor_left = 0.0
	col.anchor_right = 1.0
	col.anchor_top = 0.28
	col.anchor_bottom = 0.28
	col.offset_bottom = 160
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)

	var small := Label.new()
	small.text = " ".join(number.to_upper().split(""))   # spaced-out letters
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.add_theme_font_size_override("font_size", 16)   # pixel font: 16, 32, 48.. stay crisp
	small.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7, 0.85))
	small.add_theme_constant_override("outline_size", 6)
	small.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	col.add_child(small)

	var big := RichTextLabel.new()
	big.bbcode_enabled = true
	big.fit_content = true
	big.scroll_active = false
	big.autowrap_mode = TextServer.AUTOWRAP_OFF
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.add_theme_font_size_override("normal_font_size", 48)
	big.add_theme_constant_override("outline_size", 10)
	big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	big.text = "[center][color=#f3e6c8][wave amp=22 freq=1.6]" + title + "[/wave][/color][/center]"
	col.add_child(big)

	# a thin line under the name, wider in the middle (drawn, not a texture)
	var line := Control.new()
	line.custom_minimum_size = Vector2(0, 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		var c := line.size.x * 0.5
		var w := 300.0
		for i in 24:
			var a := float(i) / 24.0
			var x0 := c - w + a * w * 2.0
			var x1 := c - w + (a + 1.0 / 24.0) * w * 2.0
			var alpha := 1.0 - absf(a * 2.0 - 1.0)
			line.draw_line(Vector2(x0, 6), Vector2(x1, 6), Color(0.95, 0.88, 0.7, 0.8 * alpha), 2.0))
	col.add_child(line)

	root.modulate.a = 0.0
	_root = root


var _root: Control


func _ready() -> void:
	var root := _root
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(HOLD)
	tw.tween_property(root, "modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)
