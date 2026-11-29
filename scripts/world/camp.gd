## Camp: a safe spot in the tower. Reaching one unlocks it for good.
## Standing in it refills the parachute, and Interact (Up / W / E) opens
## the crafting menu (see Recipes for what you can make).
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
	_prompt.text = "[Up] Craft"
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


func _unhandled_input(event: InputEvent) -> void:
	if not _menu.visible or _player == null:
		return
	# 1..9 crafts the matching row
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		var avail := Recipes.available()
		if n >= 0 and n < avail.size():
			_craft(avail[n])
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- menu
func _build_menu() -> void:
	_menu = CanvasLayer.new()
	_menu.layer = 30
	_menu.visible = false
	add_child(_menu)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 170)
	panel.custom_minimum_size = Vector2(430, 0)
	_menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	box.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	box.add_child(_list)
	var hint := Label.new()
	hint.text = "Press 1-9 or click to craft.  [Up] closes."
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)


func _refresh_menu() -> void:
	if _menu == null or not _menu.visible or _player == null:
		return
	_title.text = "%s - craft" % camp_name
	for c in _list.get_children():
		c.queue_free()
	var avail := Recipes.available()
	if avail.is_empty():
		var l := Label.new()
		l.text = "Nothing left to craft (for now)."
		_list.add_child(l)
	for i in avail.size():
		var r: Dictionary = avail[i]
		var parts := []
		for id in r.cost:
			var it := Recipes.item(id)
			parts.append("%d %s (%d)" % [r.cost[id], it.display_name, _player.inventory.count(it)])
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%d. %s  -  %s\n     %s" % [i + 1, r.name, ", ".join(parts), r.desc]
		b.disabled = not Recipes.can_afford(r, _player.inventory)
		b.pressed.connect(_craft.bind(r))
		_list.add_child(b)


func _craft(r: Dictionary) -> void:
	if Recipes.craft(r, _player.inventory):
		FX.popup_text(_player.global_position + Vector2(0, -90), "Crafted %s!" % r.name, Color(0.7, 1, 0.7), 22)
		FX.shake(0.15)
		_player.refill_chute()
	else:
		FX.popup_text(_player.global_position + Vector2(0, -90), "Not enough ore", Color(1, 0.5, 0.4), 16)
	_refresh_menu()
