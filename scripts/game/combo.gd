## Combo: counts tree/ore hits and trees felled in a quick chain, and shows a
## grade word in the middle of the screen (Autoload, so every scene has it).
##
## HOW the chain works:
##   * every hit on a tree or ore keeps the combo alive for `combo_window` s
##   * felling a tree is worth a whole level; every `hits_per_level` hits
##     is also worth a level (so mining bounce chains count too)
##   * each time the level goes up, the grade text pops up
##   * stop hitting for `combo_window` seconds = combo over, back to zero
##
## HOW the text gets fancier: it's a RichTextLabel with BBCode, Godot's
## little markup language for text effects. We just build a string like
##   [wave amp=30 freq=5][rainbow freq=1 sat=0.8 val=1]Amazing![/rainbow][/wave]
## and the label animates it. Edit GRADES below to change words and looks.
extends Node

## Seconds without a hit before the combo ends.
@export var combo_window: float = 2.0
## Hits needed for one combo level (felling a tree = 1 level by itself).
@export var hits_per_level: int = 8
## How long the grade text stays on screen.
@export var show_time: float = 1.3
## Outline thickness. Godot counts both sides, so 2 = a 1px ring, 4 = 2px.
## Same for every tier so it always hugs the letters.
@export var outline_size: int = 4

## One row per level. When the level is >= "level", that row is used.
##   size    = font size
##   wave    = how wavy (0 = flat)
##   rainbow = rainbow colors on/off
##   shake   = jittery shake amount (0 = none)
##   pop     = how big it starts before snapping to normal size (the "punch")
##   trees_only = only used if the combo felled at least one tree
## (No fake "bold" any more: Godot's embolden grows the letters but NOT the
## outline, so the outline slid off the glyphs. Size + punch carry the weight.)
## Every row gets bigger and punchier than the last, so each new tier
## feels like a step up.
const GRADES := [
	{"level": 1,  "word": "Nice",        "size": 30,  "wave": 0,  "rainbow": false, "shake": 0,  "pop": 1.3},
	{"level": 2,  "word": "Good!",       "size": 34,  "wave": 8,  "rainbow": false, "shake": 0,  "pop": 1.4},
	{"level": 3,  "word": "Great!",      "size": 38,  "wave": 16, "rainbow": false, "shake": 0,  "pop": 1.5},
	{"level": 4,  "word": "Super!",      "size": 44,  "wave": 24, "rainbow": false, "shake": 0,  "pop": 1.6},
	{"level": 5,  "word": "Awesome!",    "size": 50,  "wave": 30, "rainbow": false, "shake": 2,  "pop": 1.7},
	{"level": 6,  "word": "Amazing!",    "size": 56,  "wave": 36, "rainbow": true,  "shake": 0,  "pop": 1.8},
	{"level": 8,  "word": "Incredible!", "size": 62,  "wave": 42, "rainbow": true,  "shake": 3,  "pop": 1.9},
	{"level": 10, "word": "LEGENDARY!!", "size": 68,  "wave": 48, "rainbow": true,  "shake": 5,  "pop": 2.0},
	{"level": 12, "word": "CUTTHROAT",   "size": 78,  "wave": 54, "rainbow": true,  "shake": 7,  "pop": 2.2},
	{"level": 14, "word": "TIMBERLORD",  "size": 88,  "wave": 60, "rainbow": true,  "shake": 9,  "pop": 2.4},
	{"level": 17, "word": "FORESTICIDE", "size": 98,  "wave": 66, "rainbow": true,  "shake": 12, "pop": 2.6, "trees_only": true},
	{"level": 20, "word": "WHAT ARE YOU DOING?!?!", "size": 76, "wave": 72, "rainbow": true, "shake": 16, "pop": 3.0},
]

## ---- SETS (the tower's combo) -------------------------------------------
## A SET is every hit from leaving the floor until you touch it again.
## Each vein yields ore only ONCE per set: hitting it again still bounces you
## (veins are stairs) but gives no ore and no combo. Touching the floor
## closes the set: the combo resets and every vein recharges.
## The combo = how many NEW veins this set hit; it multiplies the ore.
signal set_closed

## Ore multiplier gained per new vein after the first (0.2 = x1.2, x1.4...).
@export var multiplier_per_vein: float = 0.2
## New veins needed for one grade level (Nice, Good!...).
@export var veins_per_level: int = 2

var set_veins: int = 0
var set_ore: int = 0
var _used_veins := {}

var hits: int = 0
var fells: int = 0
var _timer := 0.0
var _shown_level := 0

var _label: RichTextLabel
var _tween: Tween
var _tier := -1


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Full-width strip at about 28% of the screen height, text centered in it.
	_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_label.anchor_top = 0.22
	_label.anchor_bottom = 0.22
	_label.offset_bottom = 120
	# RichTextLabel clips to its own box by default. [wave] and [shake] move
	# letters OUTSIDE that box, which is what chopped the tops off. Turn it off.
	_label.clip_contents = false
	_label.add_theme_constant_override("outline_size", outline_size)
	_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.1))
	_label.modulate.a = 0.0
	layer.add_child(_label)


func _process(delta: float) -> void:
	if hits == 0 and fells == 0:
		return
	# A set never times out: only touching the floor ends it.
	if set_veins > 0:
		return
	_timer -= delta
	if _timer <= 0.0:
		hits = 0
		fells = 0
		_shown_level = 0
		_tier = -1


## Has this vein already given ore during the current set?
func is_vein_used(vein: Object) -> bool:
	return _used_veins.has(vein.get_instance_id())


## Call when a vein yields ore. Returns false (and changes nothing) if the
## vein was already used this set.
func register_vein(vein: Object) -> bool:
	if is_vein_used(vein):
		return false
	_used_veins[vein.get_instance_id()] = true
	set_veins += 1
	_timer = combo_window
	_check_level()
	return true


## Ore multiplier for the NEXT hit right now (1.0 when nothing is chained).
func multiplier() -> float:
	return 1.0 + multiplier_per_vein * maxf(0.0, set_veins - 1)


func add_set_ore(amount: int) -> void:
	set_ore += amount


## The player touched the floor. Ends the set and recharges every vein.
func close_set() -> void:
	if _used_veins.is_empty() and set_veins == 0:
		return
	_used_veins.clear()
	set_veins = 0
	set_ore = 0
	if fells == 0:
		hits = 0
		_shown_level = 0
		_tier = -1
	set_closed.emit()


## Call on every hit on a resource node (tree, ore).
func register_hit() -> void:
	hits += 1
	_timer = combo_window
	_check_level()


## Call when a tree is felled.
func register_fell() -> void:
	fells += 1
	_timer = combo_window
	_check_level()


func level() -> int:
	return fells + hits / hits_per_level + set_veins / veins_per_level  # integer division on purpose


func _check_level() -> void:
	var lv := level()
	if lv > _shown_level:
		_shown_level = lv
		_show(lv)


func _grade_for(lv: int) -> Dictionary:
	var g: Dictionary = GRADES[0]
	for row in GRADES:
		if lv >= row.level and (fells > 0 or not row.get("trees_only", false)):
			g = row
	return g


func _show(lv: int) -> void:
	var g := _grade_for(lv)
	var tier := GRADES.find(g)
	var new_tier := tier > _tier
	_tier = tier
	var text: String = g.word
	if g.rainbow:
		text = "[rainbow freq=0.6 sat=0.75 val=1.0]%s[/rainbow]" % text
	if g.wave > 0:
		text = "[wave amp=%d freq=6.0 connected=1]%s[/wave]" % [g.wave, text]
	if g.shake > 0:
		text = "[shake rate=20.0 level=%d]%s[/shake]" % [g.shake, text]
	var detail: String
	if set_veins > 0:
		detail = "%d veins  -  x%.1f ore" % [set_veins, multiplier()]
	elif fells > 0:
		detail = "%d tree%s  -  %d hits" % [fells, "s" if fells > 1 else "", hits]
	else:
		detail = "%d hits" % hits
	# The pixel font is only crisp at multiples of 16, so the size from the
	# table is rounded to the nearest one (30 -> 32, 44 -> 48...).
	var crisp := maxi(16, roundi(g.size / 16.0) * 16)
	_label.text = "[center][font_size=%d]%s[/font_size]\n[font_size=16][color=#ffffffcc]%s[/color][/font_size][/center]" % [crisp, text, detail]

	# THE POP: start big and tilted, snap to normal with an elastic wobble.
	# Higher tiers start bigger, tilt more, and kick the camera.
	# A NEW tier gets the full punch; repeating the same tier a softer one.
	if _tween:
		_tween.kill()
	var punch: float = g.pop if new_tier else lerpf(1.0, g.pop, 0.4)
	_label.pivot_offset = Vector2(_label.size.x * 0.5, g.size * 0.6)
	_label.scale = Vector2.ONE * punch
	_label.rotation = deg_to_rad(randf_range(-1.0, 1.0) * (3.0 + tier * 1.5))
	_label.modulate.a = 1.0
	if new_tier and tier >= 7:
		FX.shake(0.15 + (tier - 7) * 0.08)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_label, "scale", Vector2.ONE, 0.45 + tier * 0.02).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_label, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.set_parallel(false)
	_tween.tween_interval(show_time + tier * 0.08)
	_tween.tween_property(_label, "modulate:a", 0.0, 0.35)
