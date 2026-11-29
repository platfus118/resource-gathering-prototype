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
var _list: VBoxContainer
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
# One column per branch (Visibility / Mine / Gear). A branch with several
# lines (Mine: Pick + Mining) gets a sub-column per line. Each line shows
# all its levels top to bottom: owned, the next one (buy it), then locked.
func _build_menu() -> void:
	_menu = CanvasLayer.new()
	_menu.layer = 30
	_menu.visible = false
	add_child(_menu)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 150)
	_menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	box.add_child(_title)
	_list = VBoxContainer.new()
	box.add_child(_list)
	var hint := Label.new()
	hint.text = "Click a skill to buy it.  [Up] closes."
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)


func _refresh_menu() -> void:
	if _menu == null or not _menu.visible or _player == null:
		return
	_title.text = "%s - skill tree" % camp_name
	for c in _list.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_list.add_child(row)
	for branch in SkillTree.BRANCHES:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)
		var p := SkillTree.branch_progress(branch)
		var head := Label.new()
		head.text = "%s  %d/%d" % [branch.name, p.x, p.y]
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Color(1, 0.85, 0.55))
		col.add_child(head)
		var lines_row := HBoxContainer.new()
		lines_row.add_theme_constant_override("separation", 8)
		col.add_child(lines_row)
		for line in branch.lines:
			lines_row.add_child(_line_column(line))


func _line_column(line: Dictionary) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var owned := SkillTree.level(line.id)
	var name_label := Label.new()
	name_label.text = "%s  %d/%d" % [line.name, owned, line.levels.size()]
	name_label.add_theme_font_size_override("font_size", 14)
	col.add_child(name_label)
	for i in line.levels.size():
		var lvl: Dictionary = line.levels[i]
		if i > 0:
			var link := Label.new()
			link.text = "|"
			link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			link.modulate = Color(1, 1, 1, 0.8 if i <= owned else 0.3)
			col.add_child(link)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(190, 0)
		b.add_theme_font_size_override("font_size", 13)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var text := "%s %d
%s" % [line.name, i + 1, lvl.desc]
		if i < owned:
			b.text = text + "
OWNED"
			b.disabled = true
			b.modulate = Color(0.6, 1.0, 0.65)
		else:
			b.text = text + "
" + _cost_text(lvl)
			var missing := SkillTree.missing_needs(lvl)
			if i == owned and missing == "":
				b.disabled = not SkillTree.can_afford(lvl, _player.inventory)
				b.pressed.connect(_buy.bind(line))
			else:
				b.disabled = true
				b.modulate = Color(1, 1, 1, 0.45)
				if missing != "":
					b.text += "
needs " + missing
		col.add_child(b)
	return col


func _cost_text(lvl: Dictionary) -> String:
	var parts := []
	for id in lvl.cost:
		var it := SkillTree.item(id)
		parts.append("%d %s (have %d)" % [lvl.cost[id], it.display_name, _player.inventory.count(it)])
	return ", ".join(parts)


func _buy(line: Dictionary) -> void:
	if SkillTree.buy(line, _player.inventory):
		FX.popup_text(_player.global_position + Vector2(0, -90), "%s %d!" % [line.name, SkillTree.level(line.id)], Color(0.7, 1, 0.7), 22)
		FX.shake(0.15)
		_player.refill_chute()
	else:
		FX.popup_text(_player.global_position + Vector2(0, -90), "Not enough ore", Color(1, 0.5, 0.4), 16)
	_refresh_menu()
