## BossTitle: the big Souls-style name card when a boss shows itself,
## e.g.  THE BLIND CYCLOPS
##
## A dark band fades in across the middle of the screen, the name fades in
## on it while its letters slowly drift apart, it holds, then everything
## fades away and the node removes itself.
##
## WHY the letters drift apart: a still title reads like a label; slow
## movement during the hold makes it feel like a moment (the same reason
## the level title fades slowly).
##
## HOW: the name isn't a Label. A Label (even with a FontVariation's extra
## letter spacing) can only space letters by WHOLE pixels, so a slow drift
## moves in visible 1-px jumps (that was the choppy first version). Here
## each letter is drawn by hand at its own position, and positions can be
## fractions of a pixel, so the drift is perfectly smooth.
##
## Usage (from any script):  BossTitle.show_title(get_tree(), "The Blind Cyclops")
class_name BossTitle
extends CanvasLayer

const FADE_IN := 1.2
const HOLD := 2.6
const FADE_OUT := 1.4
## Letter spacing at the start and at the end (px between letters).
const SPACING_FROM := 2.0
const SPACING_TO := 12.0
const FONT_SIZE := 48   # pixel font: 16, 32, 48 stay crisp
const OUTLINE := 8
const TEXT_COLOR := Color(0.93, 0.84, 0.66)

var _root: Control
var _font: Font
var _letters: Control
var _text := ""
var _spacing := SPACING_FROM


static func show_title(tree: SceneTree, title: String, subtitle: String = "") -> void:
	for n in tree.root.get_children():
		if n is BossTitle:
			n.queue_free()
	var t := BossTitle.new()
	t._build(title, subtitle)
	tree.root.add_child.call_deferred(t)


func _build(title: String, subtitle: String) -> void:
	layer = 31
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# the dark band: black in the middle, fading out above and below
	var band := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0))
	g.add_point(0.5, Color(0, 0, 0, 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	band.texture = gt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 0.62
	band.anchor_bottom = 0.62
	band.offset_top = -90
	band.offset_bottom = 90
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(band)

	var col := VBoxContainer.new()
	col.anchor_left = 0.0
	col.anchor_right = 1.0
	col.anchor_top = 0.62
	col.anchor_bottom = 0.62
	col.offset_top = -50
	col.offset_bottom = 50
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)

	# the project's pixel font
	var path: String = ProjectSettings.get_setting("gui/theme/custom_font", "")
	var base: Font = load(path) as Font if path != "" else null
	_font = base if base else ThemeDB.fallback_font
	_text = title.to_upper()

	# the name: a blank Control that draws its letters itself (_draw_letters)
	_letters = Control.new()
	_letters.custom_minimum_size = Vector2(0, _font.get_height(FONT_SIZE) + 8)
	_letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letters.draw.connect(_draw_letters)
	col.add_child(_letters)

	# thin line under the name, brightest in the middle
	var line := Control.new()
	line.custom_minimum_size = Vector2(0, 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		var c := line.size.x * 0.5
		var w := 360.0
		for i in 32:
			var a := float(i) / 32.0
			var x0 := c - w + a * w * 2.0
			var x1 := c - w + (a + 1.0 / 32.0) * w * 2.0
			var alpha := 1.0 - absf(a * 2.0 - 1.0)
			line.draw_line(Vector2(x0, 4), Vector2(x1, 4), Color(TEXT_COLOR, 0.75 * alpha), 2.0))
	col.add_child(line)

	if subtitle != "":
		var small := Label.new()
		small.text = subtitle
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		small.add_theme_font_size_override("font_size", 16)
		small.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.8))
		small.add_theme_constant_override("outline_size", 4)
		small.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		col.add_child(small)

	_root.modulate.a = 0.0


func _ready() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(HOLD)
	tw.tween_property(_root, "modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)
	# the letters drift apart over the whole time it's on screen
	var sp := create_tween()
	sp.tween_method(func(v: float):
		_spacing = v
		_letters.queue_redraw(),
		SPACING_FROM, SPACING_TO, FADE_IN + HOLD + FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Draws the name centred, letter by letter, `_spacing` px apart (a
## fraction of a pixel is fine). All outlines first, then all letters, so
## one letter's outline never covers its neighbour.
func _draw_letters() -> void:
	var widths := PackedFloat32Array()
	var total := 0.0
	for ch in _text:
		var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		widths.append(cw)
		total += cw
	total += _spacing * maxf(_text.length() - 1, 0)
	var y := (_letters.size.y - _font.get_height(FONT_SIZE)) * 0.5 + _font.get_ascent(FONT_SIZE)
	for pass_i in 2:
		var x := (_letters.size.x - total) * 0.5
		for i in _text.length():
			var pos := Vector2(x, y)
			if pass_i == 0:
				_letters.draw_char_outline(_font, pos, _text[i], FONT_SIZE, OUTLINE, Color(0, 0, 0, 0.8))
			else:
				_letters.draw_char(_font, pos, _text[i], FONT_SIZE, TEXT_COLOR)
			x += widths[i] + _spacing
