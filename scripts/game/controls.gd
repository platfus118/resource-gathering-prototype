## Controls: the keyboard schemes (WASD and Classic) and switching between them.
##
## WHY schemes are code and not two Input Maps: Godot has only ONE Input Map
## (Project Settings > Input Map). The game never asks "is X pressed?", it asks
## "is the `jump` action pressed?". So to change controls we just swap which
## keys belong to each action while the game runs. Player code doesn't know or
## care which scheme is on.
##
## Classic = exactly what is in Project Settings > Input Map. Edit keys there
## and Classic follows. WASD = the table below, laid on top of Classic: only
## the actions it lists change; the rest (Tab inventory, R restart, F
## fullscreen, P tuning, N next level...) stay the same in both schemes.
##
## The choice is saved in user://settings.cfg, a small file in the player's
## own app-data folder (not in the project), so it survives restarts and also
## works in an exported build, which can't write into its own res:// files.
##
## Used through `preload` (GameState, TuningPanel, HUD) instead of a
## class_name, so it works without the editor having to rescan anything first.
extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_SCHEME := "WASD"
## Shown in this order in the tuning panel dropdown.
const SCHEMES := ["WASD", "Classic"]

## The WASD scheme: action -> keys (physical keys, so it's the same spot on
## every keyboard layout). Keys only: the mouse click on `attack` comes from
## the Input Map and is kept in both schemes.
const WASD := {
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"move_down": [KEY_S],
	"aim_up": [KEY_W],
	"interact": [KEY_E, KEY_W],
	"attack": [KEY_G],
	"jump": [KEY_H],
	"dash": [KEY_SHIFT],   # Dean: Shift like Classic
	"shoot": [KEY_K, KEY_X],
	# Not in Dean's list; L sits on the right hand's row (G H .. L).
	"pickup": [KEY_L],
	# H and G are taken by jump and attack here, so the help card and the
	# stats readout move to the ? key and the ` key (left of 1 / Z).
	"toggle_help": [KEY_SLASH],
	"toggle_stats": [KEY_QUOTELEFT],
}

static var current := ""
## Copies of the Input Map's original events, so Classic can be put back
## after WASD replaced them. Filled the first time a scheme is applied.
static var _classic := {}


## Called once at startup (GameState._ready): applies the saved scheme.
static func load_saved() -> void:
	var cfg := ConfigFile.new()
	var scheme := DEFAULT_SCHEME
	if cfg.load(SETTINGS_PATH) == OK:
		scheme = cfg.get_value("controls", "scheme", DEFAULT_SCHEME)
	apply(scheme)


## Switches scheme and remembers it for next time.
static func set_scheme(scheme: String) -> void:
	apply(scheme)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)   # keep any other settings already in the file
	cfg.set_value("controls", "scheme", current)
	cfg.save(SETTINGS_PATH)


static func apply(scheme: String) -> void:
	if not scheme in SCHEMES:
		scheme = DEFAULT_SCHEME
	_remember_classic()
	for action in WASD:
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		if scheme == "WASD":
			for key in WASD[action]:
				var k := InputEventKey.new()
				k.physical_keycode = key
				InputMap.action_add_event(action, k)
		for e in _classic[action]:
			# WASD swaps only the keys: non-key events (the mouse click on
			# attack) come along unchanged.
			if scheme == "Classic" or not e is InputEventKey:
				InputMap.action_add_event(action, e)
	current = scheme


static func _remember_classic() -> void:
	if not _classic.is_empty():
		return
	for action in WASD:
		if InputMap.has_action(action):
			_classic[action] = InputMap.action_get_events(action).duplicate()


# ------------------------------------------------------------ key names for text

## "A / Left" style name of the keys on an action, read from the live Input
## Map. WHY read them instead of typing them: the help text can never
## disagree with the real keys, whatever scheme is on.
static func keys(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	var names := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			names.append(_key_name(code))
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			names.append("click")
	return " / ".join(names) if not names.is_empty() else "-"


static func _key_name(code: int) -> String:
	match code:
		KEY_SLASH: return "?"
		KEY_QUOTELEFT: return "`"
		KEY_LEFT: return "Left"
		KEY_RIGHT: return "Right"
	return OS.get_keycode_string(code)


## Fills {jump}, {attack}, {move}... in a text with the current keys.
## Any action name works: {dash}, {shoot}, {interact}, {toggle_help}...
## {move} is special: left and right in pairs, like "A / D".
static func fill(text: String) -> String:
	if not "{" in text:
		return text
	var d := {}
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_"):
			d[action] = keys(action)
	d["move"] = _move_keys()
	d["help"] = keys("toggle_help")
	d["down"] = keys("move_down")
	d["up"] = keys("aim_up")
	return text.format(d)


static func _move_keys() -> String:
	var l := InputMap.action_get_events("move_left") if InputMap.has_action("move_left") else []
	var r := InputMap.action_get_events("move_right") if InputMap.has_action("move_right") else []
	var pairs := []
	for i in mini(l.size(), r.size()):
		if l[i] is InputEventKey and r[i] is InputEventKey:
			pairs.append("%s / %s" % [_key_name(l[i].physical_keycode), _key_name(r[i].physical_keycode)])
	return "  or  ".join(pairs)
