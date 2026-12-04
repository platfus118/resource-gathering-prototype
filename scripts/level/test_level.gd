## TestLevel: the root of a test level. It gives the player the baseline
## abilities (no skill tree, no buying) and puts them on the SpawnPoint.
##
## WHY the abilities are switches here: GameState is where the tower keeps
## what you've unlocked. Setting them from the level means the tower's
## upgrade system keeps working untouched, and in a test level you can
## switch an ability off to try a challenge without it.
extends Node2D

@export_group("Baseline abilities")
@export var parachute: bool = true
@export var dash: bool = true
@export var jump_reset: bool = true
## 1 = copper pick. Higher lets the pick mine tin (2) and iron (3) veins.
@export_range(1, 3) var pick_tier: int = 1

@export_group("Level")
## Shown small on the title card, e.g. "Level 1". Empty = no title card.
@export var level_number: String = ""
## Shown big on the title card, e.g. "Baby's First Steps".
@export var level_title: String = ""
## The level the Switch Level key (N) goes to. Point two levels at each
## other and the key toggles between them.
@export_file("*.tscn") var next_level: String = ""

@export_group("Player look")
## The character's colour in test levels. (Set here, not in player.tscn, so
## Tal's mine keeps its own character.)
@export var player_color: Color = Color(0.32, 0.56, 0.95)
## The pick you hold. The test pick is iron-silver and a bit bigger; it
## mines exactly like the normal one (only the look differs).
@export var pick_item: ItemData = preload("res://items/test_pickaxe.tres")

@export_group("HUD")
## The controls card (top left). It fades out after `help_visible_time`
## seconds; the help key brings it back (and hides it again).
## Words in {braces} are filled with the CURRENT keys (see
## scripts/game/controls.gd), so the card is right in WASD and Classic:
## {move} {jump} {attack} {dash} {shoot} {interact} {down} {up} {help},
## or any action name from the Input Map, like {reset_level}.
@export_multiline var help_text: String = "Move  {move}        Jump  {jump}  (hold in the air: parachute)        Drop through  {down} + {jump}\nPick  {attack}  (hit things in mid-air to pogo)        Shot  {shoot}  (hold {up} to aim up)        Dash  {dash}\nTalk  {interact}        Restart  {reset_level}        Next level  {switch_level}        Fullscreen  {toggle_fullscreen}        Pause  Esc        Controls  {help}"
## Extra line shown only when you run from the Godot editor (dev keys).
@export_multiline var dev_help_text: String = "Dev (editor only):  P tuning panel   Tab inventory   O post FX"
## Seconds the controls card stays before fading. 0 = always visible.
@export var help_visible_time: float = 10.0

@export_group("Build")
## Off = in an exported build the dev keys (P tuning, Tab inventory,
## T debug tree) do nothing and the tuning panel is gone. In the editor
## they always work, so you keep your tools while you make levels.
@export var dev_tools_in_build: bool = false


func _ready() -> void:
	# WHY OS.has_feature("editor"): it's true only when you press Play in
	# Godot. An exported game (what your friend runs) doesn't have it, so
	# this is how the same level knows "dev" from "player".
	var in_editor := OS.has_feature("editor")
	if in_editor:
		help_text += "\n" + dev_help_text
	elif not dev_tools_in_build:
		_strip_dev_tools()
	_add_build_label()
	GameState.has_parachute = parachute
	GameState.has_dash = dash
	GameState.has_jump_reset = jump_reset
	GameState.pick_tier = pick_tier
	GameState.notify_progress()
	# The title card shows when you ARRIVE in a level, not on every restart
	# (R reloads the level; seeing the card after each try gets old fast).
	if level_title != "" and GameState.get_meta("last_titled_level", "") != scene_file_path:
		GameState.set_meta("last_titled_level", scene_file_path)
		LevelTitle.show_title(get_tree(), level_number, level_title)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		_dress_player(player)
	var spawn := get_tree().get_first_node_in_group("level_spawn") as Node2D
	if player and spawn:
		player.set_spawn_point(spawn.global_position)
		player.respawn()
	elif player:
		player.refill_chute()


func _dress_player(player: Node) -> void:
	var body := player.get_node_or_null("Visual/Flip/Body") as Polygon2D
	if body:
		body.color = player_color
	var fist := player.get_node_or_null("Visual/Flip/ToolPivot/Fist") as Polygon2D
	if fist:
		fist.color = player_color.darkened(0.15)
	if pick_item and player.inventory:
		player.inventory.set_hand(pick_item)


## N = go to `next_level`. (R already restarts THIS level: it reloads the
## scene you're in, so you always restart where you are.)
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_level") and next_level != "":
		get_viewport().set_input_as_handled()
		GameState.change_scene(next_level)


## Removes the dev keys for the build: their actions simply stop having
## keys, so nothing that listens for them can fire. The tuning panel
## (whose Save can't work in a build anyway) is removed.
func _strip_dev_tools() -> void:
	for action in ["toggle_tuning", "toggle_inventory", "debug_spawn_tree"]:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
	var panel := get_node_or_null("TuningPanel")
	if panel:
		panel.queue_free()


## A small "Diggy Doggy  build 0.1" in the bottom right corner, so feedback
## can say which build it was about. The name and number come from Project
## Settings > Application > Config (Name, Version).
func _add_build_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	var l := Label.new()
	l.text = "%s  build %s" % [ProjectSettings.get_setting("application/config/name", ""),
		ProjectSettings.get_setting("application/config/version", "0")]
	l.add_theme_font_size_override("font_size", 16)   # pixel font: only 16, 32, 48.. are crisp (README: UI text)
	l.modulate = Color(1, 1, 1, 0.45)
	l.anchor_left = 1.0
	l.anchor_right = 1.0
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = -300
	l.offset_right = -10
	l.offset_top = -26
	l.offset_bottom = -6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(l)
	add_child(layer)
