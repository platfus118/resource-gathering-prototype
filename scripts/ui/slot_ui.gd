## One square in the inventory grid (or the hand slot). Draws whatever is in
## its slot and reports what the mouse did. It never changes the inventory
## itself: it emits signals and InventoryUI decides what that means.
##
## Drag & drop uses Godot's built-in system, three functions on any Control:
##   _get_drag_data()  -> "I'm being dragged, here's what I carry"
##   _can_drop_data()  -> "can this thing be dropped on me?"
##   _drop_data()      -> "it was dropped on me"
## If a drag ends and NOBODY accepted it, the item was dropped outside the
## inventory window = drop it on the ground.
class_name SlotUI
extends Control

signal clicked(index: int, button: int)
signal moved(from: int, to: int)
signal dropped_outside(index: int)

var index: int = 0          # -1 = the hand slot
var item: ItemData = null
var amount: int = 0
var is_hand: bool = false
var _hover := false
var _dragging := false


func _ready() -> void:
	custom_minimum_size = Vector2(42, 42)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func set_contents(p_item: ItemData, p_amount: int) -> void:
	item = p_item
	amount = p_amount
	tooltip_text = ""
	if item:
		tooltip_text = "%s\n%s\n" % [item.display_name, item.description]
		if is_hand:
			tooltip_text += "\n[Click] unwield"
		elif item.is_tool:
			tooltip_text += "\n[Click] wield"
		tooltip_text += "\n[Drag] move   [Drag out / Right click / Shift+click] drop"
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Act on RELEASE, not press: a press might be the start of a drag.
	# Shift + click is handled by InventoryUI (shift-drop), so ignore it here.
	if Input.is_key_pressed(KEY_SHIFT):
		return
	if event is InputEventMouseButton and not event.pressed and not _dragging:
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			clicked.emit(index, event.button_index)
			accept_event()


# ------------------------------------------------------------ drag source
func _get_drag_data(_at_position: Vector2) -> Variant:
	# Holding shift = "paint-drop" mode, never pick the item up to move it.
	if item == null or Input.is_key_pressed(KEY_SHIFT):
		return null
	_dragging = true
	# The preview that follows the mouse: just another SlotUI.
	var preview := SlotUI.new()
	preview.set_contents(item, amount)
	preview.size = size
	preview.modulate.a = 0.8
	var holder := Control.new()      # lets us center the preview on the mouse
	holder.add_child(preview)
	preview.position = -size * 0.5
	set_drag_preview(holder)
	modulate.a = 0.35                # ghost the original slot while dragging
	return {"slot_from": index}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging:
		_dragging = false
		modulate.a = 1.0
		if not get_viewport().gui_is_drag_successful():
			dropped_outside.emit(index)


# ------------------------------------------------------------ drop target
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot_from")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	moved.emit(data.slot_from, index)


# ------------------------------------------------------------ drawing
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := Color(0.28, 0.24, 0.19, 0.9) if not is_hand else Color(0.32, 0.27, 0.16, 0.95)
	if _hover:
		bg = bg.lightened(0.15)
	draw_rect(r, bg)
	draw_rect(r, Color(0.12, 0.1, 0.08), false, 2.0)
	if item == null:
		if is_hand:
			draw_string(get_theme_default_font(), Vector2(6, size.y - 8), "hand", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.3))
		return
	if item.icon:
		draw_texture_rect(item.icon, r.grow(-5), false)
	else:
		# placeholder icon: the item's rectangle, scaled to fit the slot
		var fit := minf((size.x - 12) / item.world_size.x, (size.y - 12) / item.world_size.y)
		fit = minf(fit, 1.6)
		var s := item.world_size * fit
		var ir := Rect2((size - s) * 0.5, s)
		draw_rect(ir.grow(1.5), item.color.darkened(0.55))
		draw_rect(ir, item.color)
	# RuneScape style yellow amount in the top-left corner for stacks
	if item.stackable:
		draw_string(get_theme_default_font(), Vector2(3, 15), str(amount), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 0.2))
