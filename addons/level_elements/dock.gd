## The Level Elements dock itself (see plugin.gd for the why).
##
## It scans res://elements/ for .tscn files, so making a new element is:
## save a scene in that folder, press Refresh. The button order and labels
## come from the file names (lever_pair.tscn -> "Lever Pair").
@tool
extends VBoxContainer

const ELEMENT_DIR := "res://elements/"
## Scenes there should only ever be one of: the dock moves the existing one.
const UNIQUE := ["spawn_point"]

var plugin: EditorPlugin
var _grid: GridContainer
var _snap: SpinBox
var _hint: Label


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Drag an element into the level, or click it to drop it at the centre of the view."
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(title)

	var snap_row := HBoxContainer.new()
	var sl := Label.new()
	sl.text = "Snap (px)"
	snap_row.add_child(sl)
	_snap = SpinBox.new()
	_snap.min_value = 1
	_snap.max_value = 256
	_snap.value = 16
	_snap.tooltip_text = "Placed elements snap to this grid. 32 = one tile, 16 = half a tile."
	snap_row.add_child(_snap)
	var refresh := Button.new()
	refresh.text = "Refresh"
	refresh.pressed.connect(_rebuild)
	snap_row.add_child(refresh)
	add_child(snap_row)

	var snap_sel := Button.new()
	snap_sel.text = "Snap selected to grid"
	snap_sel.pressed.connect(_snap_selected)
	add_child(snap_sel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint.modulate = Color(1, 1, 1, 0.6)
	add_child(_hint)
	_rebuild()


func _rebuild() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var files := DirAccess.get_files_at(ELEMENT_DIR)
	for f in files:
		# exported builds rename scenes to .tscn.remap; the editor sees .tscn
		if not f.ends_with(".tscn"):
			continue
		var path := ELEMENT_DIR + f
		var b := Button.new()
		b.text = f.get_basename().capitalize()
		b.tooltip_text = path
		b.custom_minimum_size = Vector2(110, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.pressed.connect(_place.bind(path))
		# Dragging a button looks to Godot exactly like dragging the .tscn
		# from the FileSystem dock, so the 2D view drops it where you let go
		# (under the selected node: select "Elements" first to keep it tidy).
		b.set_drag_forwarding(_drag_file.bind(path, b), Callable(), Callable())
		_grid.add_child(b)
		# a thumbnail of the scene, rendered by the editor in the background
		EditorInterface.get_resource_previewer().queue_resource_preview(path, self, "_on_preview", b)
	# The two-part element: a lever already connected to its switch ore.
	var pair := Button.new()
	pair.text = "Lever + Switch Ore"
	pair.tooltip_text = "Places a lever and a switch ore, already connected."
	pair.custom_minimum_size = Vector2(110, 72)
	pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.pressed.connect(_place_pair)
	_grid.add_child(pair)
	_hint.text = "%d elements in %s" % [_grid.get_child_count(), ELEMENT_DIR]


func _drag_file(_at: Vector2, path: String, button: Button) -> Variant:
	var preview := Label.new()
	preview.text = button.text
	button.set_drag_preview(preview)
	return {"type": "files", "files": [path], "from": button}


func _on_preview(_path: String, preview: Texture2D, _thumb: Texture2D, button: Variant) -> void:
	if preview and is_instance_valid(button):
		button.icon = preview


## The world position at the centre of the 2D editor view.
func _view_center() -> Vector2:
	var vp := EditorInterface.get_editor_viewport_2d()
	var screen_center := vp.get_visible_rect().size * 0.5
	return vp.global_canvas_transform.affine_inverse() * screen_center


func _place(path: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_hint.text = "Open a level scene first."
		return
	var step := _snap.value
	var pos := (_view_center()).snapped(Vector2(step, step))
	var undo := plugin.get_undo_redo()

	# Only one spawn point: move the one that's there instead.
	if path.get_file().get_basename() in UNIQUE:
		for n in root.find_children("*", "", true, false):
			if n.scene_file_path == path:
				undo.create_action("Move " + n.name)
				undo.add_do_property(n, "global_position", pos)
				undo.add_undo_property(n, "global_position", n.global_position)
				undo.commit_action()
				_select(n)
				return

	undo.create_action("Place " + path.get_file().get_basename())
	var parent := _elements_parent(root, undo)
	var inst := _add_instance(path, parent, root, pos, undo)
	undo.commit_action()
	_select(inst)


## A lever and a switch ore, placed together and already connected.
## (They're two separate nodes, so you can move each half on its own.)
func _place_pair() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_hint.text = "Open a level scene first."
		return
	var step := _snap.value
	var pos := _view_center().snapped(Vector2(step, step))
	var undo := plugin.get_undo_redo()
	undo.create_action("Place lever + switch ore")
	var parent := _elements_parent(root, undo)
	var lever := _add_instance(ELEMENT_DIR + "lever.tscn", parent, root, pos, undo)
	var ore := _add_instance(ELEMENT_DIR + "switch_ore.tscn", parent, root, pos + Vector2(128, -128), undo)
	# both live under the same parent, so the path is "../<ore name>"
	var link: Array[NodePath] = [NodePath("../" + ore.name)]
	undo.add_do_property(lever, "targets", link)
	undo.commit_action()
	_select(lever)


## The "Elements" node everything goes under (made if it's missing).
func _elements_parent(root: Node, undo: EditorUndoRedoManager) -> Node:
	var parent := root.get_node_or_null("Elements")
	if parent:
		return parent
	parent = Node2D.new()
	parent.name = "Elements"
	undo.add_do_method(root, "add_child", parent)
	undo.add_do_property(parent, "owner", root)
	undo.add_do_reference(parent)
	undo.add_undo_method(root, "remove_child", parent)
	return parent


func _add_instance(path: String, parent: Node, root: Node, pos: Vector2, undo: EditorUndoRedoManager) -> Node:
	var scene := load(path) as PackedScene
	var inst := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	# a free name like Fly, Fly2, Fly3... decided now so the lever link works
	var base := path.get_file().get_basename().to_pascal_case()
	var n := base
	var i := 2
	while parent.has_node(NodePath(n)) or _pending.has(n):
		n = base + str(i)
		i += 1
	_pending[n] = true
	inst.name = n
	undo.add_do_method(parent, "add_child", inst)
	undo.add_do_property(inst, "owner", root)
	undo.add_do_property(inst, "global_position", pos)
	undo.add_do_reference(inst)
	undo.add_undo_method(parent, "remove_child", inst)
	_clear_pending.call_deferred()
	return inst


var _pending := {}


func _clear_pending() -> void:
	_pending.clear()


func _select(n: Node) -> void:
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(n)


func _snap_selected() -> void:
	var step := _snap.value
	var undo := plugin.get_undo_redo()
	undo.create_action("Snap to grid")
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is Node2D:
			undo.add_do_property(n, "global_position", n.global_position.snapped(Vector2(step, step)))
			undo.add_undo_property(n, "global_position", n.global_position)
	undo.commit_action()
