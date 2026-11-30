## Level Elements editor plugin.
##
## WHAT IT DOES: adds the "Elements Shelf" (a panel under the Inspector)
## that lists every scene in res://elements/. DRAG one into the 2D view to
## drop it where you let go, or CLICK it to place it at the centre of the
## view. Clicked ones are snapped to the grid and go under a node called
## "Elements" (made for you if it's missing).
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
	# Its own panel under the Inspector (not a tab hidden behind it).
	_dock.name = "Elements Shelf"
	_dock.plugin = self
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, _dock)


func _exit_tree() -> void:
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
