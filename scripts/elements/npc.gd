## NPC: someone you can talk to. Walk up, press E (Interact) and read.
##
## THE LINES are typed in the Inspector, one entry per box:
##   * a normal line is said by the NPC (its name shows on top)
##   * a line starting with "*" is NARRATION (no name, grey text), e.g.
##     "*You lock eyes with the diggy doggy."
##   * lines can use BBCode effects, e.g. [wave amp=20 freq=3]...[/wave] or
##     [shake rate=18 level=4]...[/shake] (see dialogue_box.gd for more)
## E goes to the next line; after the last one the text closes. You can
## keep moving while it talks; walk away and it stops. Talk again any time.
##
## LOOK: the art is drawn in code for now (placeholders, like the rest of
## the prototype). `look` picks which one; swap in a Sprite2D later and
## nothing else changes.
##
## WHY it checks distance instead of using an Area2D: an NPC needs just
## "is the player close?", and a distance check has no shapes or layers to
## set up, so you can place one anywhere and it simply works.
@tool
class_name NPC
extends Node2D

enum Look { CRYING_GIRL, DIGGY_DOG, HOODED_FIGURE }

## Name shown on top of the dialogue box.
@export var npc_name: String = "Someone"
## One entry per dialogue box. Start a line with * for narration.
@export_multiline var lines: PackedStringArray = PackedStringArray(["Hello!"])
@export var look: Look = Look.CRYING_GIRL:
	set(v):
		look = v
		queue_redraw()
## Facing: 1 = right, -1 = left.
@export_enum("Left:-1", "Right:1") var facing: int = 1:
	set(v):
		facing = v
		queue_redraw()
## How close (px, sideways) you must stand to talk.
@export var talk_range: float = 90.0

var _player: Node2D
var _box: DialogueBox
var _line := -1
var _t := 0.0
var _talked_once := false   # after the first talk, the girl hides her face


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if _box:
		# walked away (a bit past the talk range, so it doesn't flicker
		# at the edge) or died: the conversation just stops
		if not _in_range(talk_range + 40.0) or _player.is_dead():
			_end()
		elif Input.is_action_just_pressed("interact"):
			if _box.is_typing():
				_box.finish_typing()
			else:
				_next()
	elif _in_range(talk_range) and Input.is_action_just_pressed("interact") and not _player.is_dead():
		_start()


func _in_range(dist: float) -> bool:
	if _player == null:
		return false
	var d := _player.global_position - global_position
	return absf(d.x) < dist and absf(d.y) < 90.0


func _start() -> void:
	if lines.is_empty():
		return
	_box = DialogueBox.new()
	get_tree().root.add_child(_box)
	_player.talking = true
	_face_player()
	_line = -1
	_next()


func _face_player() -> void:
	facing = -1 if _player.global_position.x < global_position.x else 1


func _next() -> void:
	_line += 1
	if _line >= lines.size():
		_end()
		return
	var raw: String = lines[_line].strip_edges()
	var narration := raw.begins_with("*")
	var text := raw.substr(1).strip_edges() if narration else raw
	_box.show_line("" if narration else npc_name, text, _line == lines.size() - 1)


func _end() -> void:
	_box.close()
	_box = null
	if _line >= lines.size():
		_talked_once = true   # only if you heard it all
	if is_instance_valid(_player):
		_player.talking = false


## Leaving the level mid-conversation (N, or a restart): the text is on
## the screen layer, not in the level, so fade it out ourselves.
func _exit_tree() -> void:
	if _box:
		_box.close()
		_box = null


func _draw() -> void:
	match look:
		Look.CRYING_GIRL:
			_draw_girl()
		Look.DIGGY_DOG:
			_draw_dog()
		Look.HOODED_FIGURE:
			_draw_hooded()
	# "E" prompt while you can talk
	if not Engine.is_editor_hint() and _box == null and _in_range(talk_range):
		var p := Vector2(0, -92 + sin(_t * 4.0) * 3.0)
		draw_circle(p, 11, Color(0, 0, 0, 0.6))
		draw_string(ThemeDB.fallback_font, p + Vector2(-5, 5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


## A small girl in a dress, sniffling. After you've talked to her she
## hides her face in her hands, shoulders shaking.
func _draw_girl() -> void:
	var sob := sin(_t * 9.0) * 1.5 if (_talked_once or _box) else sin(_t * 3.0) * 1.0
	var f := float(facing)
	var skin := Color(0.96, 0.8, 0.68)
	var hair := Color(0.45, 0.25, 0.15)
	var dress := Color(0.85, 0.4, 0.5)
	# legs
	draw_rect(Rect2(-7, -14, 5, 14), Color(0.3, 0.25, 0.3))
	draw_rect(Rect2(2, -14, 5, 14), Color(0.3, 0.25, 0.3))
	# dress
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -40 + sob), Vector2(6, -40 + sob), Vector2(14, -12), Vector2(-14, -12)]), dress)
	# head
	var h := Vector2(0, -50 + sob)
	draw_circle(h, 11, skin)
	# hair + pigtails
	draw_arc(h, 11, PI, TAU, 16, hair, 6.0)
	draw_circle(h + Vector2(-12, 2), 4.5, hair)
	draw_circle(h + Vector2(12, 2), 4.5, hair)
	if _talked_once and _box == null:
		# head in her hands
		draw_circle(h + Vector2(-5, 3), 5.0, skin.darkened(0.08))
		draw_circle(h + Vector2(5, 3), 5.0, skin.darkened(0.08))
		draw_line(h + Vector2(-5, 7), Vector2(-9, -34 + sob), skin.darkened(0.08), 3.0)
		draw_line(h + Vector2(5, 7), Vector2(9, -34 + sob), skin.darkened(0.08), 3.0)
	else:
		# shut, crying eyes
		draw_arc(h + Vector2(-4 + f, 0), 2.5, 0, PI, 6, Color.BLACK, 1.5)
		draw_arc(h + Vector2(4 + f, 0), 2.5, 0, PI, 6, Color.BLACK, 1.5)
		draw_arc(h + Vector2(f, 7), 3.0, PI, TAU, 6, Color.BLACK, 1.5)
		draw_line(h + Vector2(-9, -2), Vector2(-14, -38 + sob), skin, 3.0)
		draw_line(h + Vector2(9, -2), Vector2(14, -38 + sob), skin, 3.0)
	# falling tears
	for i in 2:
		var k := fmod(_t * 1.3 + i * 0.5, 1.0)
		var side := -1.0 if i == 0 else 1.0
		draw_circle(h + Vector2(side * 6.0, 4.0 + k * 30.0), 1.8, Color(0.55, 0.8, 1.0, 1.0 - k))


## A little digging dog in a miner's helmet, wagging.
func _draw_dog() -> void:
	var f := float(facing)
	var wag := sin(_t * 14.0) * 0.5
	var bob := absf(sin(_t * 3.0)) * -1.5
	var fur := Color(0.78, 0.6, 0.38)
	var dark := fur.darkened(0.35)
	# legs
	for x in [-11.0, -5.0, 6.0, 12.0]:
		draw_rect(Rect2(x * f - 2, -10, 4, 10), dark)
	# body
	draw_rect(Rect2(-15, -22 + bob, 30, 13), fur)
	# tail
	var tb := Vector2(-15 * f, -18 + bob)
	draw_line(tb, tb + Vector2(-9 * f, -8).rotated(wag * f), fur, 3.5)
	# head
	var h := Vector2(16 * f, -28 + bob)
	draw_circle(h, 9, fur)
	draw_rect(Rect2(h.x + (2 if f > 0 else -12), h.y - 1, 10, 7), fur)   # snout
	draw_circle(h + Vector2(11 * f, 1), 2.2, Color.BLACK)                 # nose
	draw_circle(h + Vector2(3 * f, -2), 1.8, Color.BLACK)                 # eye
	draw_colored_polygon(PackedVector2Array([h + Vector2(-6 * f, -5), h + Vector2(-10 * f, 6), h + Vector2(-3 * f, 2)]), dark)  # ear
	# miner's helmet + lamp
	draw_arc(h + Vector2(0, -3), 9, PI, TAU, 12, Color(0.95, 0.75, 0.15), 5.0)
	draw_circle(h + Vector2(6 * f, -9), 2.5, Color(1.0, 1.0, 0.7))


## A tall cloaked figure, hood up, two small glowing eyes. Sways a little
## and leans in while talking ("pssst").
func _draw_hooded() -> void:
	var f := float(facing)
	var sway := sin(_t * 1.6) * 1.5
	var lean := 4.0 * f if _box else 0.0
	var cloak := Color(0.21, 0.17, 0.27)
	var edge := Color(0.42, 0.35, 0.5)
	var top := Vector2(sway + lean, -78)
	# cloak: a long triangle-ish shape with a ragged hem
	draw_colored_polygon(PackedVector2Array([top + Vector2(-9, 10), top + Vector2(9, 10),
		Vector2(17, -4), Vector2(12, 0), Vector2(6, -3), Vector2(0, 0), Vector2(-6, -3),
		Vector2(-12, 0), Vector2(-17, -4)]), cloak)
	draw_line(top + Vector2(9, 10), Vector2(17, -4), edge, 2.0)
	draw_line(top + Vector2(-9, 10), Vector2(-17, -4), edge, 2.0)
	# hood, pointed at the back
	var hood := top + Vector2(0, 8)
	draw_circle(hood, 13, cloak)
	draw_colored_polygon(PackedVector2Array([hood + Vector2(-6 * f, -12), hood + Vector2(-17 * f, -8),
		hood + Vector2(-9 * f, 2)]), cloak)
	# the dark opening of the hood + glowing eyes (they blink now and then)
	draw_circle(hood + Vector2(4 * f, 2), 8, Color(0.04, 0.03, 0.06))
	var blink := fmod(_t, 3.7) < 0.12
	if not blink:
		var glow := Color(1.0, 0.85, 0.4)
		draw_circle(hood + Vector2(2 * f, 1), 1.6, glow)
		draw_circle(hood + Vector2(7 * f, 1), 1.6, glow)
	# a bony hand poking out, beckoning while talking
	if _box:
		var hand := Vector2(13 * f + lean, -44 + sin(_t * 6.0) * 2.0)
		draw_circle(hand, 3.0, Color(0.75, 0.7, 0.62))
