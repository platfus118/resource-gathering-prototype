## Camp: a safe spot in the tower. Reaching one unlocks it for good.
## Standing in it refills the parachute, and Interact (Up / W / E) opens
## the skill tree (see SkillTree for the branches and costs).
##
## Everything (fire, light, sign, menu) is built in code from the exports,
## so a new camp is just: add an Area2D, give it this script, set camp_id.
class_name Camp
extends Area2D

@export var camp_id: String = "camp"
@export var camp_name: String = "Camp"
## Width of the zone you have to stand in.
@export var width: float = 200.0
@export var light_radius: float = 230.0

var _player: Player = null
var _prompt: Label
var _menu: CanvasLayer
var _panel: PanelContainer
var _tree: Control
var _title: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 90)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -45)
	add_child(cs)
	_build_fire()
	_build_menu()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameState.progress_changed.connect(_refresh_menu)


func _build_fire() -> void:
	for a in [-0.4, 0.4]:
		var wood := Polygon2D.new()
		wood.polygon = PackedVector2Array([Vector2(-16, -3), Vector2(16, -3), Vector2(16, 3), Vector2(-16, 3)])
		wood.color = Color(0.4, 0.26, 0.15)
		wood.rotation = a
		wood.position = Vector2(0, -4)
		add_child(wood)
	var flame := Polygon2D.new()
	flame.polygon = PackedVector2Array([Vector2(-9, -6), Vector2(0, -30), Vector2(9, -6)])
	flame.color = Color(1.0, 0.65, 0.25)
	add_child(flame)
	var t := flame.create_tween().set_loops()
	t.tween_property(flame, "scale", Vector2(1.1, 0.85), 0.25)
	t.tween_property(flame, "scale", Vector2(0.9, 1.15), 0.25)
	var light := PointLight2D.new()
	light.set_script(load("res://scripts/fx/flicker_light.gd"))
	light.color = Color(1.0, 0.75, 0.45)
	light.set("radius", light_radius)
	light.set("base_energy", 1.0)
	light.position = Vector2(0, -20)
	add_child(light)
	var sign_label := Label.new()
	var ls := LabelSettings.new()
	ls.font_size = 14
	ls.outline_size = 4
	ls.outline_color = Color.BLACK
	ls.font_color = Color(1, 0.9, 0.7)
	sign_label.label_settings = ls
	sign_label.text = camp_name
	sign_label.size = Vector2(200, 20)
	sign_label.position = Vector2(-100, -70)
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sign_label)
	_prompt = Label.new()
	_prompt.label_settings = ls
	_prompt.text = "[Up] Skills"
	_prompt.size = Vector2(200, 20)
	_prompt.position = Vector2(-100, -92)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	add_child(_prompt)


func _on_body_entered(body: Node) -> void:
	if not body is Player:
		return
	_player = body
	if not GameState.camps_unlocked.has(camp_id):
		GameState.camps_unlocked[camp_id] = true
		FX.popup_text(global_position + Vector2(0, -120), "Camp reached: %s" % camp_name, Color(1, 0.9, 0.5), 22)
		GameState.notify_progress()
	_player.refill_chute()
	_prompt.visible = true


func _on_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
		_prompt.visible = false
		_menu.visible = false


func _process(_delta: float) -> void:
	if _player == null:
		return
	_player.refill_chute()   # standing at a camp keeps the canopy full
	if Input.is_action_just_pressed("interact"):
		_menu.visible = not _menu.visible
		_refresh_menu()


# ---------------------------------------------------------------- skill tree
# Drawn as a tree that starts from the middle (the camp) and branches out
# to both sides: branch hubs next to the centre, skill nodes on the outside.
# One node per skill line: click it again and again to level it up (1/3...).
const TREE_SIZE := Vector2(900, 400)
const NODE_SIZE := Vector2(190, 100)
const HUB_SIZE := Vector2(120, 34)
## Centre of every piece in the tree area. Hubs are "hub:<branch name>".
const LAYOUT := {
	"root": Vector2(450, 200),
	"hub:Visibility": Vector2(300, 110), "lantern": Vector2(105, 110),
	"hub:Gear": Vector2(300, 290), "chute": Vector2(105, 290),
	"hub:Mine": Vector2(600, 200), "pick": Vector2(795, 110), "mining": Vector2(795, 290),
}
const GOLD := Color(1, 0.85, 0.55)
const GREEN := Color(0.5, 0.95, 0.55)

static var _gem_cache := {}


func _build_menu() -> void:
	_menu = CanvasLayer.new()
	_menu.layer = 30
	_menu.visible = false
	add_child(_menu)
	_panel = PanelContainer.new()
	_menu.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_tree = Control.new()
	_tree.custom_minimum_size = TREE_SIZE
	_tree.draw.connect(_draw_links)
	box.add_child(_tree)
	var hint := Label.new()
	hint.text = "Click a skill to level it up (click again for the next level).  [Up] closes."
	hint.add_theme_font_size_override("font_size", 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)


func _refresh_menu() -> void:
	if _menu == null or not _menu.visible or _player == null:
		return
	_title.text = "%s - skill tree" % camp_name
	for c in _tree.get_children():
		c.queue_free()
	_add_box("root", "[center]%s[/center]" % camp_name, HUB_SIZE + Vector2(20, 6), GOLD)
	for branch in SkillTree.BRANCHES:
		var p := SkillTree.branch_progress(branch)
		_add_box("hub:" + branch.name, "[center]%s  %d/%d[/center]" % [branch.name, p.x, p.y], HUB_SIZE, Color(0.85, 0.8, 0.7))
		for line in branch.lines:
			_tree.add_child(_skill_node(line))
	_tree.queue_redraw()
	# keep the panel centred on screen
	_panel.reset_size()
	_panel.position = ((_panel.get_viewport_rect().size - _panel.size) * 0.5).floor()


## The lines between pieces: centre -> branch hubs -> skills.
## Bright once you own something down that path.
func _draw_links() -> void:
	var dim := Color(1, 1, 1, 0.25)
	for branch in SkillTree.BRANCHES:
		var hub: Vector2 = LAYOUT["hub:" + branch.name]
		var owned := SkillTree.branch_progress(branch).x > 0
		_tree.draw_line(LAYOUT["root"], hub, GOLD if owned else dim, 3.0)
		for line in branch.lines:
			var lit := SkillTree.level(line.id) > 0
			_tree.draw_line(hub, LAYOUT[line.id], GOLD if lit else dim, 3.0)


func _add_box(id: String, bbcode: String, box_size: Vector2, border: Color) -> void:
	var panel := Panel.new()
	panel.size = box_size
	panel.position = LAYOUT[id] - box_size * 0.5
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _box_style(Color(0.12, 0.1, 0.1, 0.95), border))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = bbcode
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.scroll_active = false
	rt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rt.offset_top = 7
	panel.add_child(rt)
	_tree.add_child(panel)


func _skill_node(line: Dictionary) -> Button:
	var owned := SkillTree.level(line.id)
	var total: int = line.levels.size()
	var lvl := SkillTree.next_level(line)
	var maxed := lvl.is_empty()
	var missing := "" if maxed else SkillTree.missing_needs(lvl)
	var affordable := not maxed and missing == "" and SkillTree.can_afford(lvl, _player.inventory)

	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = NODE_SIZE
	b.position = LAYOUT[line.id] - NODE_SIZE * 0.5
	b.disabled = not affordable
	var border := Color(0.45, 0.42, 0.4)
	if maxed:
		border = GREEN
	elif affordable:
		border = GOLD
	var bg := Color(0.14, 0.12, 0.12, 0.97)
	b.add_theme_stylebox_override("normal", _box_style(bg, border))
	b.add_theme_stylebox_override("disabled", _box_style(bg, border))
	b.add_theme_stylebox_override("hover", _box_style(bg.lightened(0.12), border))
	b.add_theme_stylebox_override("pressed", _box_style(bg.lightened(0.2), border))
	if affordable:
		b.pressed.connect(_buy.bind(line))

	var rt := RichTextLabel.new()
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.scroll_active = false
	rt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rt.offset_left = 8
	rt.offset_top = 6
	rt.offset_right = -8
	rt.offset_bottom = -4
	rt.add_theme_font_size_override("normal_font_size", 13)
	if not affordable and not maxed:
		rt.modulate = Color(1, 1, 1, 0.7)   # can't buy yet: a little faded
	b.add_child(rt)
	# Title + how many levels you own
	rt.push_font_size(16)
	rt.push_color(GOLD)
	rt.add_text(line.name)
	rt.pop()
	rt.pop()
	rt.push_color(GREEN if owned > 0 else Color(0.7, 0.7, 0.7))
	rt.add_text("  %d/%d\n" % [owned, total])
	rt.pop()
	if maxed:
		rt.push_color(GREEN)
		rt.add_text("MAXED\n")
		rt.pop()
		rt.push_color(Color(0.75, 0.75, 0.75))
		rt.add_text(line.levels[total - 1].desc)
		rt.pop()
		return b
	rt.push_color(Color(0.85, 0.85, 0.85))
	rt.add_text(lvl.desc + "\n")
	rt.pop()
	# Cost: an ore gem in the ore's colour, then amount + name in that colour.
	for id in lvl.cost:
		var it := SkillTree.item(id)
		var have := _player.inventory.count(it)
		rt.add_image(_gem(it.color), 12, 12)
		rt.push_color(it.color.lightened(0.15))
		rt.add_text(" %d %s" % [lvl.cost[id], it.display_name.trim_suffix(" Ore")])
		rt.pop()
		rt.push_color(Color(0.6, 0.6, 0.6) if have >= lvl.cost[id] else Color(1, 0.45, 0.4))
		rt.add_text(" (have %d)  " % have)
		rt.pop()
	if missing != "":
		rt.push_color(Color(1, 0.55, 0.45))
		rt.add_text("\nneeds " + missing)
		rt.pop()
	return b


func _box_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	return sb


## A little ore gem icon in the ore's colour (made once, then cached).
static func _gem(c: Color) -> Texture2D:
	if _gem_cache.has(c):
		return _gem_cache[c]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			var d := absf(x - 5.5) + absf(y - 5.5)
			if d <= 5.0:
				var shade := c.lightened(0.35) if x + y < 10 else c
				img.set_pixel(x, y, c.darkened(0.45) if d > 4.0 else shade)
	var tex := ImageTexture.create_from_image(img)
	_gem_cache[c] = tex
	return tex


func _buy(line: Dictionary) -> void:
	if SkillTree.buy(line, _player.inventory):
		FX.popup_text(_player.global_position + Vector2(0, -90), "%s %d/%d!" % [line.name, SkillTree.level(line.id), line.levels.size()], Color(0.7, 1, 0.7), 22)
		FX.shake(0.15)
		_player.refill_chute()
	else:
		FX.popup_text(_player.global_position + Vector2(0, -90), "Not enough ore", Color(1, 0.5, 0.4), 16)
	_refresh_menu()
