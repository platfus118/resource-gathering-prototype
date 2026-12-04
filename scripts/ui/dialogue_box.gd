## DialogueBox: the talking text at the bottom middle of the screen.
##
## No window: a big speaker name, the line typing itself in underneath, on
## a dark gradient that rises from the bottom edge. When the line is fully
## typed, a small "E" continue prompt appears.
##
## The text is BBCode (RichTextLabel), so a line can use effects, e.g.
##   [wave amp=20 freq=3]stuck up there[/wave]    (gentle wobble)
##   [shake rate=18 level=4](sniff)[/shake]        (small tremble)
##   [color=#ffcc66]word[/color], [b]bold[/b], [i]italic[/i]
##
## An NPC makes one when you talk to it, feeds it lines and frees it at the
## end, so there's nothing to set up in a level.
##
## WHY its own CanvasLayer (layer 20): CanvasLayers are drawn on top of the
## game world and don't move with the camera, and 20 is above the HUD (10)
## and the post FX, so the text stays sharp and readable.
class_name DialogueBox
extends CanvasLayer

## Letters per second for the typewriter.
const TYPE_SPEED := 40.0
## Pixel font: only multiples of 16 land every font pixel on a screen pixel
## (other sizes squash some pixels and stretch others = crunchy text).
const NAME_SIZE := 48
const TEXT_SIZE := 32

var _root: Control
var _name: Label
var _text: RichTextLabel
var _hint: Label
var _tween: Tween
var _t := 0.0


func _init() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# dark gradient rising from the bottom edge
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.0))
	grad.set_color(1, Color(0, 0, 0, 0.85))
	grad.add_point(0.45, Color(0, 0, 0, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 128
	var shade := TextureRect.new()
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_top = -270
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)

	# the text column, bottom middle
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -460
	col.offset_right = 460
	col.offset_top = -260
	col.offset_bottom = -18
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_END   # text sits at the bottom
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)

	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", NAME_SIZE)
	_name.add_theme_color_override("font_color", Color(1.0, 0.84, 0.55))
	_name.add_theme_constant_override("outline_size", 6)
	_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	col.add_child(_name)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", TEXT_SIZE)
	_text.add_theme_font_size_override("italics_font_size", TEXT_SIZE)
	_text.add_theme_font_size_override("bold_font_size", TEXT_SIZE)
	_text.add_theme_constant_override("outline_size", 5)
	_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	_text.add_theme_constant_override("line_separation", 4)
	# the default font has no italic version, so we slant it ourselves
	var slanted := FontVariation.new()
	slanted.base_font = ThemeDB.fallback_font
	slanted.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	_text.add_theme_font_override("italics_font", slanted)
	col.add_child(_text)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_constant_override("outline_size", 4)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	col.add_child(_hint)

	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)


func _process(delta: float) -> void:
	_t += delta
	# the continue prompt only shows once the line is fully typed, and bobs
	_hint.modulate.a = 0.0 if is_typing() else 0.6 + 0.4 * sin(_t * 5.0)


## speaker = "" for narration (grey, slanted, no name).
func show_line(speaker: String, bbcode: String, is_last: bool) -> void:
	_name.text = speaker
	_name.visible = speaker != ""
	if speaker == "":
		_text.text = "[center][i][color=#c4c8d8]" + bbcode + "[/color][/i][/center]"
	else:
		_text.text = "[center]" + bbcode + "[/center]"
	_hint.text = "E  ■" if is_last else "E  ▸"
	_text.visible_ratio = 0.0
	if _tween:
		_tween.kill()
	var letters := _text.get_parsed_text().length()
	_tween = create_tween()
	_tween.tween_property(_text, "visible_ratio", 1.0, maxf(0.05, letters / TYPE_SPEED))


func is_typing() -> bool:
	return _text.visible_ratio < 1.0


func finish_typing() -> void:
	if _tween:
		_tween.kill()
	_text.visible_ratio = 1.0


## Fades out, then removes itself.
func close() -> void:
	if _tween:
		_tween.kill()
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 0.0, 0.18)
	t.tween_callback(queue_free)
