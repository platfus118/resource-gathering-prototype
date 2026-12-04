## Tiny on-screen helper: controls + a live readout of your tower progress.
## Handy while tuning; delete or hide it whenever.
extends Label

## Fills {jump}, {attack}... in the text with the current scheme's keys.
const Controls = preload("res://scripts/game/controls.gd")

var player: Player


func _ready() -> void:
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")


var _help_t := 0.0
var _help_shown := true


## The help key (H in Classic, ? in WASD) shows / hides the controls card (in levels that have one).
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
		# filled every frame (cheap, it's a few lines) so switching scheme in
		# the tuning panel updates the card at once
		custom = Controls.fill(custom)
		if text != custom:
			add_theme_font_size_override("font_size", 16)
		text = custom
		_help_t += delta
		var keep = scene.get("help_visible_time")
		if _help_shown and keep is float and keep > 0.0 and _help_t > keep:
			_help_shown = false
		var goal := 1.0 if _help_shown else 0.0
		modulate.a = move_toward(modulate.a, goal, delta * 1.5)
		return
	var s := Controls.fill("Move: {move}   Jump: {jump} (in air: hold to glide, on a ledge: {down} + jump drops through)   Attack: {attack}   Pick up: {pickup} (hold)\n")
	s += "Hit a vein in mid-air to pogo up. Each vein gives ore ONCE per set; touching the floor ends the set.\n"
	s += Controls.fill("Camp: {interact} for the skill tree.   Inventory: {toggle_inventory}   Restart: {reset_level}   Fullscreen: {toggle_fullscreen}")
	if GameState.has_dash:
		s += Controls.fill("   Dash: {dash}")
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
