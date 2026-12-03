## CyclopsTuningPanel (B, only when you run from the Godot editor):
## sliders for every value in the boss's CyclopsTuning, plus buttons to
## jump around the fight. Same idea as the movement panel (P).
##
## The boss reads its tuning every time it uses a value, so a slider you
## move changes the fight right away. "Save" writes the values into the
## .tres file, so they're also there in the Inspector next time.
##
## WHY it builds its rows from the resource: add a new @export to
## cyclops_tuning.gd and it shows up here by itself.
class_name CyclopsTuningPanel
extends CanvasLayer

var boss: CyclopsBoss

var _panel: PanelContainer
var _rows: VBoxContainer
var _status: Label


func _ready() -> void:
	layer = 51
	_panel = PanelContainer.new()
	_panel.position = Vector2(8, 60)
	_panel.size = Vector2(380, 620)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.06, 0.1, 0.9)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", bg)
	_panel.visible = false
	add_child(_panel)

	var v := VBoxContainer.new()
	_panel.add_child(v)
	var title := Label.new()
	title.text = "Cyclops tuning (B to hide)"
	v.add_child(title)

	var row1 := HBoxContainer.new()
	v.add_child(row1)
	row1.add_child(_button("Save", _save))
	row1.add_child(_button("Revert", _revert))
	row1.add_child(_button("Restart fight", func(): get_tree().reload_current_scene()))

	var row2 := HBoxContainer.new()
	v.add_child(row2)
	row2.add_child(_button("HP 51%", func(): boss.debug_set_hp_fraction(boss.tuning.phase_2_at + 0.01)))
	row2.add_child(_button("HP 26%", func(): boss.debug_set_hp_fraction(boss.tuning.phase_3_at + 0.01)))
	row2.add_child(_button("Volley", boss.debug_volley))
	row2.add_child(_button("Kill eye", boss.debug_kill_random_eye))

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 11)
	_status.modulate = Color(1, 1, 1, 0.7)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(360, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_build_rows()


## WHY a raw key check (and not an Input Map action): it keeps this test
## tool from adding anything to project.godot.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(cb)
	return b


func _build_rows() -> void:
	for c in _rows.get_children():
		c.queue_free()
	var t: Resource = boss.tuning
	for prop in t.get_property_list():
		if prop.usage & PROPERTY_USAGE_GROUP and prop.name != "Resource":
			var h := Label.new()
			h.text = prop.name
			h.modulate = Color(1.0, 0.6, 0.8)
			_rows.add_child(h)
			continue
		if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		match prop.type:
			TYPE_FLOAT, TYPE_INT:
				_add_slider(prop)
			TYPE_BOOL:
				_add_check(prop.name)


func _add_slider(prop: Dictionary) -> void:
	var t: Resource = boss.tuning
	var key: String = prop.name
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = key.replace("_", " ")
	name_label.custom_minimum_size.x = 180
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.clip_text = true
	name_label.tooltip_text = key
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	var s := HSlider.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	var parts: PackedStringArray = String(prop.hint_string).split(",")
	if prop.hint == PROPERTY_HINT_RANGE and parts.size() >= 2:
		s.min_value = float(parts[0])
		s.max_value = float(parts[1])
		s.step = float(parts[2]) if parts.size() >= 3 else (1.0 if prop.type == TYPE_INT else 0.01)
	else:
		s.min_value = 0.0
		s.max_value = maxf(1.0, float(t.get(key)) * 3.0)
		s.step = 0.01
	s.value = t.get(key)
	row.add_child(s)
	var val := Label.new()
	val.custom_minimum_size.x = 44
	val.add_theme_font_size_override("font_size", 11)
	val.text = str(snappedf(s.value, 0.01))
	row.add_child(val)
	s.value_changed.connect(func(x: float):
		t.set(key, int(x) if prop.type == TYPE_INT else x)
		val.text = str(snappedf(x, 0.01)))
	_rows.add_child(row)


func _add_check(key: String) -> void:
	var t: Resource = boss.tuning
	var c := CheckBox.new()
	c.text = key.replace("_", " ")
	c.add_theme_font_size_override("font_size", 11)
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = t.get(key)
	c.toggled.connect(func(on: bool): t.set(key, on))
	_rows.add_child(c)


func _save() -> void:
	var t: Resource = boss.tuning
	var err := ResourceSaver.save(t, t.resource_path)
	_status.text = ("Saved to " + t.resource_path) if err == OK else "Save failed (error %d)" % err


func _revert() -> void:
	var path: String = boss.tuning.resource_path
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as CyclopsTuning
	_status.text = "Reverted to the saved file. Restart the fight to apply it everywhere."
	# copy values into the live object, so every eye (which shares it) sees them
	for prop in fresh.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			boss.tuning.set(prop.name, fresh.get(prop.name))
	_build_rows()
