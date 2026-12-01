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
@export_multiline var help_text: String = "Move: A/D   Jump: Space (hold in the air: parachute)   Down + Jump: drop through a platform\nPick: X / click (hit something in the air to pogo)   Shot: C (hold Up/W to fire up)   Dash: Shift / L\nTuning panel: P   Fullscreen: F (Esc = window)   Post FX: O   Restart: R   Switch level: N   Inventory: Tab"


func _ready() -> void:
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
