## Tiny on-screen helper: controls + a live readout of the player state.
## Handy while tuning; delete or hide it whenever.
extends Label

var player: Player


func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	var s := "Move: A/D or arrows    Jump: Space or C (hold = higher)    Interact: E / W / Up\n"
	s += "Attack: X or J (tap, or HOLD to charge, release on the flash)\n"
	s += "Pick up: Z (hold to vacuum several)    Inventory: Tab    Restart: R\n"
	s += "Inventory: click a tool to wield, drag to move, drag out, right click or Shift+click to drop (Shift+drag drops many).\n"
	s += "Doors: Up/W to enter.  Hit things mid-air to bounce!  F11 fullscreen.  Debug: T plants a tree."
	if player:
		var logs := 0
		for slot in player.inventory.slots:
			if slot != null and slot.item.id == &"log":
				logs += 1
		s += "\n\nspeed %4d, %4d   floor %s   attack %s   logs %d" % [
			player.velocity.x, player.velocity.y, player.is_on_floor(),
			Player.AttackState.keys()[player.attack_state], logs]
	text = s
