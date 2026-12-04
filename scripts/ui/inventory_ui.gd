## The inventory panel (bottom right). Builds its slots in code because the
## number of slots comes from the Inventory's `size`.
##
## Data flow (one direction, easy to reason about):
##   Inventory changes --signal "changed"--> InventoryUI._refresh() redraws
##   You click a slot  --> InventoryUI asks Inventory/Player to do something
##                     --> Inventory changes --> signal --> redraw ...
## The UI never edits the slot array directly. If the UI breaks, the data
## is still correct.
extends PanelContainer

@export var columns: int = 4

var player: Player
var inventory: Inventory
var _slots: Array[SlotUI] = []
var _hand_slot: SlotUI
var _grid: GridContainer
## Shift-drop "painting": true while shift + left mouse are held down.
var _shift_painting := false
## Slots already dropped during this stroke, so each one drops only once.
var _painted := {}


## Start with the inventory closed (Tab / I opens it).
@export var start_hidden: bool = true


func _ready() -> void:
	if start_hidden:
		visible = false
	# Wait one frame so the Player exists and has run its _ready().
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		push_warning("InventoryUI: no player found")
		return
	inventory = player.inventory
	_build()
	inventory.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible


# SHIFT-DROP (RuneScape style).
# WHY _input and not the slots' own _gui_input: while a mouse button is
# held, Godot sends all mouse events to the control you PRESSED on, so the
# other slots never hear about the mouse passing over them. Here we look at
# the raw mouse position ourselves and check which slot it's over.
func _input(event: InputEvent) -> void:
	if not visible or inventory == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.shift_pressed and get_global_rect().has_point(event.position):
			_shift_painting = true
			_painted.clear()
			_paint_drop(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _shift_painting:
			_shift_painting = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _shift_painting:
		if not event.shift_pressed:
			_shift_painting = false   # let go of shift = stop dropping
			return
		_paint_drop(event.position)
		# Fast mouse moves can skip over a slot, so also check the halfway point.
		_paint_drop(event.position - event.relative * 0.5)


func _paint_drop(mouse_pos: Vector2) -> void:
	var all: Array[SlotUI] = _slots.duplicate()
	all.append(_hand_slot)
	for s in all:
		if s.item != null and not _painted.has(s.index) and s.get_global_rect().has_point(mouse_pos):
			_painted[s.index] = true
			if s.index == -1 and inventory.hand_locked:
				return
			_drop(s.index)
			return


func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var hand_row := HBoxContainer.new()
	var hand_label := Label.new()
	hand_label.text = "Hand"
	hand_label.custom_minimum_size.x = 60
	hand_row.add_child(hand_label)
	_hand_slot = SlotUI.new()
	_hand_slot.is_hand = true
	_hand_slot.index = -1
	_connect_slot(_hand_slot)
	hand_row.add_child(_hand_slot)
	vb.add_child(hand_row)

	var title := Label.new()
	title.text = "Inventory"
	vb.add_child(title)

	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.add_theme_constant_override("h_separation", 3)
	_grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(_grid)
	for i in inventory.size:
		var s := SlotUI.new()
		s.index = i
		_connect_slot(s)
		_grid.add_child(s)
		_slots.append(s)


func _connect_slot(s: SlotUI) -> void:
	s.clicked.connect(_on_slot_clicked)
	s.moved.connect(_on_slot_moved)
	s.dropped_outside.connect(_drop)


# The panel background also accepts drops, so letting go of an item on the
# panel (between slots) cancels instead of throwing it on the ground.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot_from")


func _drop_data(_at_position: Vector2, _data: Variant) -> void:
	pass


func _refresh() -> void:
	for i in _slots.size():
		var data = inventory.slots[i]
		if data == null:
			_slots[i].set_contents(null, 0)
		else:
			_slots[i].set_contents(data.item, data.amount)
	_hand_slot.set_contents(inventory.hand, 1)


func _on_slot_clicked(index: int, button: int) -> void:
	if inventory.hand_locked and (index == -1 or (button == MOUSE_BUTTON_LEFT and inventory.slots[index] != null and inventory.slots[index].item.is_tool)):
		_say("It's still flying!")
		return
	if button == MOUSE_BUTTON_RIGHT:
		_drop(index)
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	if index == -1:
		if inventory.hand and not inventory.unwield():
			_say("Inventory full")
		return
	var data = inventory.slots[index]
	if data != null and data.item.is_tool:
		inventory.wield_from(index)


## A slot was dragged onto another slot. -1 means the hand slot.
func _on_slot_moved(from: int, to: int) -> void:
	if from == to:
		return
	if inventory.hand_locked and (from == -1 or to == -1):
		_say("It's still flying!")
		return
	if from == -1:
		# hand -> grid slot
		if not inventory.unwield_to(to):
			_say("Can't put that there")
	elif to == -1:
		# grid slot -> hand
		if not inventory.wield_from(from):
			_say("Only tools go in the hand")
	else:
		inventory.move(from, to)


func _drop(index: int) -> void:
	if index == -1:
		player.drop_hand()
	else:
		player.drop_slot(index)


func _say(text: String) -> void:
	FX.popup_text(player.global_position + Vector2(0, -70), text, Color(1, 0.4, 0.4))
