## Tiny on-screen helper: controls + a live readout of your tower progress.
## Handy while tuning; delete or hide it whenever.
extends Label

var player: Player


func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	# A level can bring its own help text (the test level does).
	var custom = get_tree().current_scene.get("help_text") if get_tree().current_scene else null
	if custom is String:
		text = custom
		return
	var s := "Move: A/D   Jump: Space (in air: hold to glide, on a ledge: S/Down + jump drops through)   Attack: X / Left click   Pick up: Z (hold)\n"
	s += "Hit a vein in mid-air to pogo up. Each vein gives ore ONCE per set; touching the floor ends the set.\n"
	s += "Camp: Up/W for the skill tree.   Inventory: Tab   Restart: R   F11 fullscreen"
	if GameState.has_dash:
		s += "   Dash: Shift / L"
	if player:
		s += "\n\nPick: tier %d    Light: %d/3    Mining: %d%%" % [GameState.pick_tier, GameState.light_level, roundi(GameState.mining_multiplier() * 100)]
		if not GameState.has_parachute:
			s += "    Chute: buy it at a camp"
		var tech := []
		if GameState.has_jump_reset:
			tech.append("jump reset")
		if GameState.has_dash:
			tech.append("dash")
		if not tech.is_empty():
			s += "    Tech: " + ", ".join(tech)
		if Combo.set_veins > 0:
			s += "\nSet: %d veins   x%.1f ore   %d ore knocked loose" % [Combo.set_veins, Combo.multiplier(), Combo.set_ore]
	text = s
