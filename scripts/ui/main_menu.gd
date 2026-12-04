## Main menu: Play, Levels, Settings, Quit. The game's start screen.
## Built in code (same as Bean Boy / Boomer Shooter), so there's no .tscn
## layout to fight: the scene is just a Control with this script.
##
## To add a level to the Levels list, add a row to LEVELS.
extends Control

const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")

## Play starts here.
const FIRST_LEVEL := "res://scenes/easy_test_level.tscn"
## [button text, scene] for the Levels screen.
const LEVELS := [
	["Baby's First Steps", "res://scenes/easy_test_level.tscn"],
	["My Dear Dog Schlongus", "res://scenes/dean_test_level.tscn"],
	["My precious eyes (boss)", "res://scenes/boss/cyclops_boss_level.tscn"],
	["The Mine (pogo slice)", "res://scenes/mine.tscn"],
]

const TITLE_COLOR := Color(0.88, 0.55, 0.32)    # copper
const SUB_COLOR := Color(0.62, 0.58, 0.55)

var _main: VBoxContainer
var _levels: VBoxContainer
var _settings: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.08)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_gems()

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	center.add_child(stack)

	# --- main page
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 14)
	_main.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(_main)
	var title := Label.new()
	title.text = "DIGGY DOGGY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.04))
	_main.add_child(title)
	var sub := Label.new()
	sub.text = "dig, pogo, don't plop"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", SUB_COLOR)
	_main.add_child(sub)
	_main.add_child(_gap(20))
	_main.add_child(_button("Play", _go.bind(FIRST_LEVEL)))
	_main.add_child(_button("Levels", _show.bind("levels")))
	_main.add_child(_button("Settings", _show.bind("settings")))
	if OS.get_name() != "Web":
		_main.add_child(_button("Quit", get_tree().quit))

	# --- levels page
	_levels = VBoxContainer.new()
	_levels.add_theme_constant_override("separation", 12)
	_levels.visible = false
	stack.add_child(_levels)
	var lt := Label.new()
	lt.text = "Levels"
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lt.add_theme_font_size_override("font_size", 36)
	lt.add_theme_color_override("font_color", TITLE_COLOR)
	_levels.add_child(lt)
	for row in LEVELS:
		var b := _button(row[0], _go.bind(row[1]))
		b.custom_minimum_size.x = 320
		if not ResourceLoader.exists(row[1]):
			b.disabled = true
		_levels.add_child(b)
	_levels.add_child(_gap(8))
	_levels.add_child(_button("Back", _show.bind("main")))


func _unhandled_input(event: InputEvent) -> void:
	# Esc backs out of Levels (Settings handles its own Esc).
	if _levels.visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_ESCAPE:
		_show("main")
		get_viewport().set_input_as_handled()


func _show(page: String) -> void:
	_main.visible = page == "main"
	_levels.visible = page == "levels"
	if page == "settings":
		_settings = SettingsPanel.new()
		_settings.closed.connect(_show.bind("main"))
		add_child(_settings)
		_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif _settings:
		_settings.queue_free()
		_settings = null


func _go(scene: String) -> void:
	GameState.change_scene(scene)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 50)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## A few ore gems glinting in the dark background, so it reads as a mine.
func _add_gems() -> void:
	var colors := [Color(0.85, 0.5, 0.3), Color(0.8, 0.84, 0.82), Color(0.7, 0.78, 0.92)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7   # same layout every time
	for i in 22:
		var gem := Polygon2D.new()
		var r := rng.randf_range(5.0, 11.0)
		gem.polygon = PackedVector2Array([Vector2(0, -r), Vector2(r * 0.8, 0), Vector2(0, r), Vector2(-r * 0.8, 0)])
		gem.color = colors[i % colors.size()]
		gem.position = Vector2(rng.randf_range(40, 1240), rng.randf_range(30, 690))
		gem.modulate.a = 0.25
		add_child(gem)
		var t := gem.create_tween().set_loops()
		t.tween_interval(rng.randf_range(0.0, 3.0))
		t.tween_property(gem, "modulate:a", 0.8, 0.5)
		t.tween_property(gem, "modulate:a", 0.25, 1.2)
