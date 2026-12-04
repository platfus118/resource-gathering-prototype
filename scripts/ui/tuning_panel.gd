## TuningPanel (P): the control scheme picker (WASD / Classic) on top, then
## sliders for every value in the Player's MovementTuning,
## while you play. Changes apply instantly. "Save" writes them into the
## .tres file, so they're still there next time (and in the editor).
##
## WHY it builds itself from the resource: the panel reads the list of
## @export values in movement_tuning.gd (with their ranges) and makes one
## row each. Add a value to that file and it shows up here by itself, so the
## panel never goes out of date.
##
## Presets: every .tres in res://tuning/ shows up in the dropdown. "Save as"
## makes a new preset from the current values.
## (Saving only works when you run from the Godot editor, which is what this
## is for. An exported game can't write into its own files.)
extends CanvasLayer

const PRESET_DIR := "res://tuning/"
## Keyboard schemes. See scripts/game/controls.gd.
const Controls = preload("res://scripts/game/controls.gd")
## Pixel font size. The font is drawn on a 16 px grid, so 16 (or 32, 48..)
## is the only size where every font pixel lands on a screen pixel.
const TEXT_SIZE := 16

var player: Node = null
var _panel: PanelContainer
var _rows: VBoxContainer
var _presets: OptionButton
var _name_edit: LineEdit
var _status: Label
var _scheme: OptionButton
var _scheme_keys: Label
var _editors := {}   # property name -> control, so Revert can refresh them


func _ready() -> void:
	layer = 50
	_build_shell()
	_panel.visible = false
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if player == null or player.tuning == null:
		_status.text = "The Player has no tuning resource."
		return
	_refresh_presets()
	_build_rows()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_tuning"):
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _build_shell() -> void:
	_panel = PanelContainer.new()
	# below the controls card (4 lines at the top left), and ends 8 px above
	# the bottom of the 1280x720 screen; the slider list scrolls inside it
	_panel.position = Vector2(8, 128)
	_panel.size = Vector2(360, 584)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.88)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)

	var v := VBoxContainer.new()
	_panel.add_child(v)
	var title := Label.new()
	title.text = "Controls & movement tuning (P to hide)"
	v.add_child(title)

	# Control scheme. WHY it's not a MovementTuning value: the scheme is the
	# PLAYER's choice (saved in their settings), not a game-feel value that
	# belongs in a preset.
	var crow := HBoxContainer.new()
	v.add_child(crow)
	var cl := Label.new()
	cl.text = "Controls"
	cl.custom_minimum_size.x = 80
	crow.add_child(cl)
	_scheme = OptionButton.new()
	_scheme.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scheme.focus_mode = Control.FOCUS_NONE
	for i in Controls.SCHEMES.size():
		_scheme.add_item(Controls.SCHEMES[i])
		if Controls.SCHEMES[i] == Controls.current:
			_scheme.select(i)
	_scheme.item_selected.connect(_on_scheme_selected)
	crow.add_child(_scheme)
	_scheme_keys = Label.new()
	_scheme_keys.modulate = Color(0.75, 0.8, 0.9)
	_scheme_keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_scheme_keys)
	_show_scheme_keys()

	var top := HBoxContainer.new()
	v.add_child(top)
	_presets = OptionButton.new()
	_presets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_presets.focus_mode = Control.FOCUS_NONE
	_presets.item_selected.connect(_on_preset_selected)
	top.add_child(_presets)
	top.add_child(_button("Save", _save))
	top.add_child(_button("Revert", _revert))

	var top2 := HBoxContainer.new()
	v.add_child(top2)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "new preset name"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(_t): _save_as())
	top2.add_child(_name_edit)
	top2.add_child(_button("Save as", _save_as))

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", TEXT_SIZE)
	_status.modulate = Color(0.7, 0.9, 0.7)
	v.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(340, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)


func _on_scheme_selected(idx: int) -> void:
	Controls.set_scheme(Controls.SCHEMES[idx])
	_show_scheme_keys()
	_status.text = "Controls: %s (saved, also used next time)" % Controls.current


## A one-look summary of the scheme's main keys, read from the live
## Input Map so it's always the truth.
func _show_scheme_keys() -> void:
	_scheme_keys.text = Controls.fill(
		"Move {move}   Jump {jump}\nAttack {attack}   Dash {dash}\nShot {shoot}   Pick up {pickup}   Help {help}")


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


## One row per @export in the tuning resource. Groups become headers.
func _build_rows() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_editors.clear()
	var t: Resource = player.tuning
	for prop in t.get_property_list():
		# ("Resource" is Godot's own group for every resource, skip it)
		if prop.usage & PROPERTY_USAGE_GROUP and prop.name != "Resource":
			var h := Label.new()
			h.text = prop.name
			h.modulate = Color(1.0, 0.75, 0.4)
			_rows.add_child(h)
			continue
		if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var key: String = prop.name
		match prop.type:
			TYPE_FLOAT, TYPE_INT:
				_add_slider(key, prop)
			TYPE_BOOL:
				_add_check(key)
			TYPE_VECTOR2:
				_add_vector(key)


func _add_slider(key: String, prop: Dictionary) -> void:
	var t: Resource = player.tuning
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = key.replace("_", " ")
	name_label.custom_minimum_size.x = 170
	name_label.add_theme_font_size_override("font_size", TEXT_SIZE)
	name_label.clip_text = true
	name_label.tooltip_text = key
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	var s := HSlider.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE   # so arrow keys keep moving the player
	# the range comes from @export_range("min, max, step") in the resource
	var parts: PackedStringArray = String(prop.hint_string).split(",")
	if prop.hint == PROPERTY_HINT_RANGE and parts.size() >= 2:
		s.min_value = float(parts[0])
		s.max_value = float(parts[1])
		s.step = float(parts[2]) if parts.size() >= 3 else 0.01
	else:
		s.min_value = 0.0
		s.max_value = maxf(1.0, float(t.get(key)) * 3.0)
		s.step = 0.01
	s.value = t.get(key)
	row.add_child(s)
	var val := Label.new()
	val.custom_minimum_size.x = 52
	val.add_theme_font_size_override("font_size", TEXT_SIZE)
	val.text = _fmt(s.value)
	row.add_child(val)
	s.value_changed.connect(func(x: float):
		t.set(key, x)
		val.text = _fmt(x)
		player.apply_tuning())
	_editors[key] = s
	_rows.add_child(row)


func _add_check(key: String) -> void:
	var t: Resource = player.tuning
	var c := CheckBox.new()
	c.text = key.replace("_", " ")
	c.add_theme_font_size_override("font_size", TEXT_SIZE)
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = t.get(key)
	c.toggled.connect(func(on: bool):
		t.set(key, on)
		player.apply_tuning())
	_editors[key] = c
	_rows.add_child(c)


func _add_vector(key: String) -> void:
	var t: Resource = player.tuning
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = key.replace("_", " ")
	l.custom_minimum_size.x = 170
	l.add_theme_font_size_override("font_size", TEXT_SIZE)
	row.add_child(l)
	var boxes := []
	for axis in 2:
		var sb := SpinBox.new()
		sb.min_value = -5000
		sb.max_value = 5000
		sb.step = 5
		sb.value = t.get(key)[axis]
		sb.custom_minimum_size.x = 70
		sb.value_changed.connect(func(x: float):
			var vec: Vector2 = t.get(key)
			vec[axis] = x
			t.set(key, vec)
			player.apply_tuning())
		row.add_child(sb)
		boxes.append(sb)
	_editors[key] = boxes
	_rows.add_child(row)


func _fmt(x: float) -> String:
	return str(snappedf(x, 0.01))


func _save() -> void:
	var t: Resource = player.tuning
	var err := ResourceSaver.save(t, t.resource_path)
	_status.text = ("Saved to " + t.resource_path) if err == OK else "Save failed (error %d)" % err


func _save_as() -> void:
	var n := _name_edit.text.strip_edges().to_snake_case()
	if n == "":
		_status.text = "Type a name first."
		return
	var path := PRESET_DIR + n + ".tres"
	var copy: Resource = player.tuning.duplicate()
	var err := ResourceSaver.save(copy, path)
	if err != OK:
		_status.text = "Save failed (error %d)" % err
		return
	copy.take_over_path(path)
	player.tuning = copy
	player.apply_tuning()
	_name_edit.text = ""
	_name_edit.release_focus()
	_refresh_presets()
	_status.text = "Saved new preset " + path + ". Drag it onto the Player to keep using it."
	_build_rows()


## Throws away unsaved slider changes: reloads the file from disk.
func _revert() -> void:
	var path: String = player.tuning.resource_path
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	player.tuning = fresh
	player.apply_tuning()
	_build_rows()
	_status.text = "Reverted to the saved " + path


func _refresh_presets() -> void:
	_presets.clear()
	var current: String = player.tuning.resource_path
	var files := DirAccess.get_files_at(PRESET_DIR)
	var i := 0
	for f in files:
		if not f.ends_with(".tres"):
			continue
		_presets.add_item(f.get_basename())
		_presets.set_item_metadata(i, PRESET_DIR + f)
		if PRESET_DIR + f == current:
			_presets.select(i)
		i += 1


func _on_preset_selected(idx: int) -> void:
	var path: String = _presets.get_item_metadata(idx)
	player.tuning = load(path)
	player.apply_tuning()
	_build_rows()
	_status.text = "Using " + path + " (only for this run; drag it onto the Player to keep it)"
