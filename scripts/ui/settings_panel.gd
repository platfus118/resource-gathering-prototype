## SettingsPanel: Audio / Video / Controls, as one reusable piece. The main
## menu and the pause menu both host it, so the options exist only once.
## Emits `closed` when Back (or Esc) is pressed; the host decides what that means.
##
## Every change applies immediately and is saved, so there's no Apply button.
extends Control

signal closed

const AppSettings = preload("res://scripts/ui/app_settings.gd")
const Controls = preload("res://scripts/game/controls.gd")
const TITLE_COLOR := Color(0.88, 0.55, 0.32)


func _ready() -> void:
	_build()


func _build() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(460, 0)
	center.add_child(vb)

	var title := Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	vb.add_child(title)

	# --- AUDIO ---
	vb.add_child(_section("Audio"))
	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 12)
	vol_row.add_child(_label("Volume", 150))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = AppSettings.volume
	vol.custom_minimum_size = Vector2(260, 30)
	vol.focus_mode = Control.FOCUS_NONE
	vol.value_changed.connect(func(v: float) -> void: AppSettings.set_volume(v))
	vol_row.add_child(vol)
	vb.add_child(vol_row)
	vb.add_child(_check("Mute", AppSettings.muted, func(on: bool) -> void: AppSettings.set_muted(on)))

	# --- VIDEO ---
	vb.add_child(_section("Video"))
	vb.add_child(_check("Fullscreen", _is_fullscreen(), _set_fullscreen))
	var vsync_on := DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	vb.add_child(_check("VSync", vsync_on, func(on: bool) -> void:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)))

	# --- CONTROLS ---
	vb.add_child(_section("Controls"))
	var schemes := HBoxContainer.new()
	schemes.add_theme_constant_override("separation", 12)
	for scheme in Controls.SCHEMES:
		schemes.add_child(_scheme_button(scheme))
	vb.add_child(schemes)

	vb.add_child(_gap(8))
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 44)
	back.add_theme_font_size_override("font_size", 20)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: closed.emit())
	vb.add_child(back)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()


func _is_fullscreen() -> bool:
	var m := get_window().mode
	return m == Window.MODE_FULLSCREEN or m == Window.MODE_EXCLUSIVE_FULLSCREEN


## GameState owns the window modes (it knows the Mac / Windows quirks).
func _set_fullscreen(on: bool) -> void:
	if on:
		GameState._to_fullscreen()
	else:
		GameState._to_window()


## The current scheme's button is pressed in (disabled); switching rebuilds.
func _scheme_button(scheme: String) -> Button:
	var b := Button.new()
	b.text = scheme
	b.custom_minimum_size = Vector2(150, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = Controls.current == scheme
	b.pressed.connect(func() -> void:
		Controls.set_scheme(scheme)
		_rebuild.call_deferred())
	return b


## Rebuild in place (deferred: we're inside a button's own signal).
func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_build()


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
	return l


func _label(text: String, w: int) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(w, 0)
	l.add_theme_font_size_override("font_size", 18)
	return l


func _check(text: String, pressed: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = pressed
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 18)
	c.toggled.connect(cb)
	return c


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
