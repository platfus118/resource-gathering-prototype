## Stump: left behind by a fallen tree. You can stand on it.
## After regrow_time seconds it grows a new tree and removes itself.
extends StaticBody2D

var regrow_time: float = 15.0
var tree_scene: PackedScene


func _ready() -> void:
	if regrow_time > 0.0 and tree_scene:
		await get_tree().create_timer(regrow_time).timeout
		var t := tree_scene.instantiate()
		t.position = position
		get_parent().add_child(t)
		if t.has_method("play_grow_in"):
			t.play_grow_in()
		queue_free()
