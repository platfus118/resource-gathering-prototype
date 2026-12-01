## Tiny on-screen helper: controls + a live readout of your tower progress.
## Handy while tuning; delete or hide it whenever.
extends Label

var player: Player


func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")


var _help_t := 0.0
var _help_shown := true


## H shows / hides the controls card (in levels that have one).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help_shown = not _help_shown
		_help_t = 0.0


func _process(delta: float) -> void:
	# A level can bring its own help text (the test level does). It fades
	# out after the level's help_visible_time; H brings it back.
	var scene := get_tree().current_scene
	var custom = scene.get("help_text") if scene else null
	if custom is String:
		if text != custom:
			add_theme_font_size_override("font_size", 13)
		text = custom
		_help_t += delta
		var keep = scene.get("help_visible_time")
		if _help_shown and keep is float and keep > 0.0 and _help_t > keep:
			_help_shown = false
		var goal := 1.0 if _help_shown else 0.0
		modulate.a = move_toward(modulate.a, goal, delta * 1.5)
		return
	var s := "Move: A/D   Jump: Space (in air: hold to glide, on a ledge: S/Down + jump drops through)   Attack: X / Left click   Pick up: Z (hold)\n"
	s += "Hit a vein in mid-air to pogo up. Each vein gives ore ONCE per set; touching the floor ends the set.\n"
	s += "Camp: Up/W for the skill tree.   Inventory: Tab   Restart: R   F: fullscreen"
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
