## Debug helper: press T to plant a tree right where the player stands.
## Great for testing clumps of trees with the greataxe.
## Lives in main.tscn as the "DebugSpawner" node; delete it to remove.
extends Node

@export var tree_scene: PackedScene = preload("res://scenes/tree.tscn")
## Where new trees get added (the Level node, so they sit with the others).
@export var spawn_parent: Node2D


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_spawn_tree"):
		_spawn_tree_at_player()


func _spawn_tree_at_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or tree_scene == null:
		return
	# Find the ground under the player with a ray, so it works mid-jump too.
	var space := player.get_world_2d().direct_space_state
	var from := player.global_position + Vector2(0, -10)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 2000), 1)  # mask 1 = world
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	# No trees on or right next to the furnace (or anything else in the
	# "no_tree_zone" group that has a no_tree_radius).
	for blocker in get_tree().get_nodes_in_group("no_tree_zone"):
		if absf(blocker.global_position.x - hit.position.x) < blocker.no_tree_radius:
			FX.popup_text(player.global_position + Vector2(0, -70), "Too close to the furnace", Color(1, 0.5, 0.4), 14)
			return
	var tree := tree_scene.instantiate()
	var parent := spawn_parent if spawn_parent else player.get_parent()
	parent.add_child(tree)
	tree.global_position = hit.position
	if tree.has_method("play_grow_in"):
		tree.play_grow_in()
