## Darkness: the CanvasModulate that makes a level dark (the mine's look).
##
## WHY this script: a CanvasModulate tints EVERYTHING, and Godot also applies
## it inside the editor, so a dark level is a black screen while you're
## building it. With this script it's hidden in the editor and only switched
## on when the game runs. The mechanic is untouched: it's just hidden while
## you edit.
@tool
extends CanvasModulate

## Off = the level is fully lit in the game too (handy while testing).
@export var dark_in_game: bool = true


func _ready() -> void:
	visible = dark_in_game and not Engine.is_editor_hint()
