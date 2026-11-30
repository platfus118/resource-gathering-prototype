## Level Elements editor plugin.
##
## WHAT IT DOES: adds a dock (a panel in the editor, next to the Inspector)
## that lists every scene in res://elements/. Click one and it's placed in
## the level you have open, at the centre of the 2D view, snapped to the grid,
## under a node called "Elements" (made for you if it's missing).
## Ctrl+Z undoes it like any other edit.
##
## WHY a plugin and not just dragging from the FileSystem dock? Dragging works
## too! The dock just keeps the level parts in one place with big buttons,
## puts them under the right parent, snaps them, and handles the special
## cases (only one spawn point; a lever comes pre-connected to its ore).
##
## Turn it on/off in Project > Project Settings > Plugins.
@tool
extends EditorPlugin

var _dock: Control


func _enter_tree() -> void:
	_dock = preload("res://addons/level_elements/dock.gd").new()
	_dock.name = "Level Elements"
	_dock.plugin = self
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
