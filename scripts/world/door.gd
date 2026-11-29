## Door: stand in it and press Interact (Up / W / E) to go to another scene.
## The inventory survives because it lives in the GameState autoload.
extends Area2D

## Scene to load, e.g. res://scenes/mine.tscn
@export_file("*.tscn") var target_scene: String
## Name of the Marker2D (in group "spawn_points") to appear at over there.
@export var target_spawn: String = ""
@export var label_text: String = "Enter"

var _player_inside := false

@onready var prompt: Label = $Prompt


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt.text = "[Up] " + label_text
	prompt.visible = false


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_inside = true


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_inside = false


func _process(_delta: float) -> void:
	prompt.visible = _player_inside
	if _player_inside and Input.is_action_just_pressed("interact") and target_scene != "":
		GameState.change_scene(target_scene, target_spawn)
