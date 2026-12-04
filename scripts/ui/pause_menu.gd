## PauseMenu (Autoload): Esc in any level pauses the game and opens
## Resume / Restart / Settings / Main Menu.
##
## WHY an Autoload: it then works in every level without adding it to each
## scene. It runs with PROCESS_MODE_ALWAYS, so its buttons and Esc still work
## while the rest of the tree is frozen by get_tree().paused.
##
## Esc order: it's an Autoload registered after GameState, so it sees Esc
## first and takes it (in a level, Esc = pause, not "leave fullscreen"; F and
## Settings > Fullscreen still switch). On the main menu it stays out of the way.
extends CanvasLayer

const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const MENU_SCENE := "res://scenes/main_menu.tscn"
const TITLE_COLOR := Color(0.88, 0.55, 0.32)

var _root: Control
var _buttons: VBoxContainer
var _settings: Control


func _ready() -> void:
	layer = 90   # above the game and its UI, below GameState's fade (100)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.72)
	_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 14)
	center.add_child(_buttons)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	_buttons.add_child(title)
	_buttons.add_child(_btn("Resume", close))
	_buttons.add_child(_btn("Restart level", _restart))
	_buttons.add_child(_btn("Settings", _open_settings))
	_buttons.add_child(_btn("Main Menu", _to_menu))


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if _root.visible:
		return
	_root.visible = true
	_buttons.visible = true
	get_tree().paused = true


func close() -> void:
	if not _root.visible:
		return
	_close_settings()
	_root.visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if _on_main_menu():
		return
	# (with Settings open, the panel takes Esc itself and goes Back)
	if _root.visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


func _on_main_menu() -> bool:
	var scene := get_tree().current_scene
	return scene == null or scene.scene_file_path == MENU_SCENE


func _open_settings() -> void:
	if _settings:
		return
	_buttons.visible = false
	_settings = SettingsPanel.new()
	_settings.closed.connect(_close_settings)
	_root.add_child(_settings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _close_settings() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
	_buttons.visible = true


func _restart() -> void:
	close()
	get_tree().reload_current_scene()


func _to_menu() -> void:
	close()   # never leave the tree frozen behind us
	GameState.change_scene(MENU_SCENE)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b
