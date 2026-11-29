## Inventory: holds the player's items. Lives as a child node of the Player.
##
## WHY a separate node ("component") instead of code inside player.gd?
## - The player script stays about movement & combat.
## - The UI only needs to talk to THIS node, not the whole player.
## - Later a chest, a bank or a shop can reuse the exact same script.
##
## HOW slots work (RuneScape style):
## `slots` is a fixed-size Array. Each entry is either `null` (empty)
## or a Dictionary like { "item": ItemData, "amount": int }.
## - Non-stackable items (logs): every unit takes its own slot, amount = 1.
## - Stackable items (acorns): one slot holds up to item.max_stack.
## The hand slot is separate and holds one tool.
class_name Inventory
extends Node

## Emitted whenever anything changes, so the UI can redraw.
## WHY a signal? The inventory doesn't know (or care) that a UI exists.
## It just announces "I changed", and whoever is listening reacts.
signal changed
signal hand_changed(item: ItemData)

## 28 slots, the classic RuneScape number.
@export var size: int = 28

var slots: Array = []
var hand: ItemData = null
## True while the hand item is away (a thrown boomerang). You can't swap,
## unwield or drop something that's currently flying through the air.
var hand_locked: bool = false


func _ready() -> void:
	# The real data lives in the GameState autoload so it survives scene
	# changes. First time ever: create it. After that: reuse it.
	if not GameState.inventory_initialized:
		GameState.inventory_slots.resize(size)  # fills with nulls
		GameState.inventory_initialized = true
	slots = GameState.inventory_slots        # same array, not a copy
	hand = GameState.hand
	# Whenever anything changes, remember the hand item too (it's not an
	# array, so it has to be copied over by hand).
	changed.connect(func(): GameState.hand = hand)



# ---------------------------------------------------------------- queries

## How many of `amount` could we fit right now? (doesn't change anything)
func space_for(item: ItemData, amount: int = 1) -> int:
	var fits := 0
	if item.stackable:
		for s in slots:
			if s != null and s.item == item:
				fits += item.max_stack - s.amount
			elif s == null:
				fits += item.max_stack
	else:
		for s in slots:
			if s == null:
				fits += 1
	return mini(fits, amount)


func can_add(item: ItemData, amount: int = 1) -> bool:
	return space_for(item, amount) >= amount


func count(item: ItemData) -> int:
	var total := 0
	for s in slots:
		if s != null and s.item == item:
			total += s.amount
	return total


# ---------------------------------------------------------------- changes

## Adds items. Returns how many did NOT fit (0 = all added).
func add(item: ItemData, amount: int = 1) -> int:
	var left := amount
	if item.stackable:
		# 1) top up existing stacks first
		for s in slots:
			if left <= 0:
				break
			if s != null and s.item == item and s.amount < item.max_stack:
				var put := mini(left, item.max_stack - s.amount)
				s.amount += put
				left -= put
		# 2) then open new stacks in empty slots
		for i in slots.size():
			if left <= 0:
				break
			if slots[i] == null:
				var put := mini(left, item.max_stack)
				slots[i] = {"item": item, "amount": put}
				left -= put
	else:
		for i in slots.size():
			if left <= 0:
				break
			if slots[i] == null:
				slots[i] = {"item": item, "amount": 1}
				left -= 1
	if left != amount:
		changed.emit()
	return left


## Removes the whole stack in a slot and returns it (or null).
func take_slot(index: int):
	var s = slots[index]
	slots[index] = null
	if s != null:
		changed.emit()
	return s


## Moves a tool from an inventory slot into the hand.
## Whatever was in the hand goes back into that same slot (a swap).
func wield_from(index: int) -> bool:
	if hand_locked:
		return false
	var s = slots[index]
	if s == null or not s.item.is_tool:
		return false
	var old_hand := hand
	hand = s.item
	slots[index] = {"item": old_hand, "amount": 1} if old_hand else null
	changed.emit()
	hand_changed.emit(hand)
	return true


## Puts the hand item back into the inventory (if there's room).
func unwield() -> bool:
	if hand_locked or hand == null or not can_add(hand):
		return false
	var old := hand
	hand = null
	add(old)
	changed.emit()
	hand_changed.emit(null)
	return true


## Removes ONE item that passes `filter` (a function: ItemData -> bool) and
## returns it, or null if there's none. Searches from the last slot backward,
## so the top of your inventory stays tidy. Used by the furnace.
func take_one(filter: Callable) -> ItemData:
	for i in range(slots.size() - 1, -1, -1):
		var s = slots[i]
		if s != null and filter.call(s.item):
			var item: ItemData = s.item
			s.amount -= 1
			if s.amount <= 0:
				slots[i] = null
			changed.emit()
			return item
	return null


## Removes `amount` of an item (from the last slots first). Returns how
## many were actually removed. Used by camp crafting.
func remove(item: ItemData, amount: int) -> int:
	var left := amount
	for i in range(slots.size() - 1, -1, -1):
		if left <= 0:
			break
		var s = slots[i]
		if s != null and s.item == item:
			var take := mini(left, s.amount)
			s.amount -= take
			left -= take
			if s.amount <= 0:
				slots[i] = null
	if left != amount:
		changed.emit()
	return amount - left


## Drag & drop inside the grid. Swaps the two slots; if both hold the same
## stackable item, merges them instead (like RuneScape banks do).
func move(from: int, to: int) -> void:
	if from == to:
		return
	var a = slots[from]
	var b = slots[to]
	if a != null and b != null and a.item == b.item and a.item.stackable:
		var put := mini(a.amount, a.item.max_stack - b.amount)
		b.amount += put
		a.amount -= put
		if a.amount <= 0:
			slots[from] = null
	else:
		slots[from] = b
		slots[to] = a
	changed.emit()


## Dragging the hand item onto a specific slot. If that slot holds another
## tool, they swap. If it holds a non-tool, nothing happens.
func unwield_to(index: int) -> bool:
	if hand_locked or hand == null:
		return false
	var s = slots[index]
	if s == null:
		slots[index] = {"item": hand, "amount": 1}
		hand = null
		changed.emit()
		hand_changed.emit(null)
		return true
	if s.item.is_tool:
		return wield_from(index)   # a swap
	return false


## Removes the hand item and returns it (for dropping on the ground).
func take_hand() -> ItemData:
	if hand_locked:
		return null
	var old := hand
	if old:
		hand = null
		changed.emit()
		hand_changed.emit(null)
	return old


## Directly equip (used for the starting tool).
func set_hand(item: ItemData) -> void:
	hand = item
	changed.emit()
	hand_changed.emit(hand)
