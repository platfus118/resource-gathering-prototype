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

@export_group("HUD")
@export_multiline var help_text: String = "Move: A/D   Jump: Space (hold in the air: parachute)   Down + Jump: drop through a platform\nPick: X / click (hit something in the air to pogo)   Shot: C (hold Up/W to fire up)   Dash: Shift / L\nTuning panel: P   Fullscreen: F (Esc = window)   Post FX: O   Restart: R   Inventory: Tab"


func _ready() -> void:
	GameState.has_parachute = parachute
	GameState.has_dash = dash
	GameState.has_jump_reset = jump_reset
	GameState.pick_tier = pick_tier
	GameState.notify_progress()
	var player := get_tree().get_first_node_in_group("player")
	var spawn := get_tree().get_first_node_in_group("level_spawn") as Node2D
	if player and spawn:
		player.set_spawn_point(spawn.global_position)
		player.respawn()
	elif player:
		player.refill_chute()
