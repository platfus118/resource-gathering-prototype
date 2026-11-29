## Furnace: burn logs as fuel, smelt 5 ores into 1 bar.
##
## Two sides, like two machines glued together:
##   LEFT  = ore hopper   (stand there, press Interact: throws an ore in)
##   RIGHT = log hopper   (stand there, press Interact: throws a log in)
## Tap = one item. Hold = keeps throwing them in, one every repeat_interval.
## HIT the furnace with any tool to light it, hit again to put it out.
##
## While lit: logs burn one by one (seconds_per_log each). If there are at
## least ores_per_bar of one ore type, the progress bar fills and a bar pops
## out. Out of logs = the fire goes out by itself.
##
## WHY a StaticBody2D on the "resources" layer? That's the layer the player's
## attack looks at, so hitting it "just works" through the same take_hit()
## every tree and rock uses. The player still walks in front of it.
class_name Furnace
extends StaticBody2D

@export_group("Capacity")
@export var max_logs: int = 50
@export var max_ores: int = 50

@export_group("Burning & smelting")
## How long one log keeps the fire going.
@export var seconds_per_log: float = 8.0
@export var ores_per_bar: int = 5
## Seconds of burning to finish one bar.
@export var smelt_time: float = 6.0

@export_group("Interaction")
## Hold Interact this long before it starts auto-repeating.
@export var hold_delay: float = 0.25
## Seconds between items while holding.
@export var repeat_interval: float = 0.08
## How long an item takes to fly from the player into the hopper.
@export var fly_time: float = 0.3
## Hits closer together than this don't toggle twice (e.g. a boomerang).
@export var toggle_cooldown: float = 0.35
## Trees can't be planted closer than this (pixels, horizontal).
@export var no_tree_radius: float = 170.0

var logs: int = 0
var ore_counts := {}          # ItemData -> int
var lit: bool = false

var _burn_left := 0.0         # seconds left on the log currently burning
var _progress := 0.0          # 0..1 toward the next bar
var _player: Node2D = null    # set while the player stands in the zone
var _hold_t := 0.0
var _repeat_t := 0.0
var _toggle_t := 0.0
var _flicker := 0.0

@onready var log_mouth: Marker2D = $LogMouth
@onready var ore_mouth: Marker2D = $OreMouth
@onready var log_hopper: Node2D = $Visual/LogHopper
@onready var ore_hopper: Node2D = $Visual/OreHopper
@onready var glow: Polygon2D = $Visual/Glow
@onready var flames: CPUParticles2D = $Flames
@onready var smoke: CPUParticles2D = $Smoke
@onready var prompt: Label = $Prompt
@onready var status: Label = $Status
@onready var dynamic: Node2D = $Dynamic


func _ready() -> void:
	add_to_group("no_tree_zone")
	$InteractArea.body_entered.connect(_on_body_entered)
	$InteractArea.body_exited.connect(_on_body_exited)
	dynamic.draw.connect(_draw_dynamic)
	_load_state()
	_update_fire_visuals()


func _exit_tree() -> void:
	_save_state()


# ======================================================================
#  INTERACTION (adding logs / ores)
# ======================================================================
func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player = body


func _on_body_exited(body: Node) -> void:
	if body == _player:
		_player = null


## Which side is the player on? Left = ores, right = logs.
func _side() -> String:
	if _player == null:
		return ""
	return "ores" if _player.global_position.x < global_position.x else "logs"


func _process(delta: float) -> void:
	_toggle_t -= delta
	var side := _side()
	_update_prompt(side)

	# Tap = one, hold = repeat. Polling the input here (not in the player)
	# keeps all furnace rules inside the furnace.
	if side != "":
		if Input.is_action_just_pressed("interact"):
			_try_add(side)
			_hold_t = 0.0
			_repeat_t = 0.0
		elif Input.is_action_pressed("interact"):
			_hold_t += delta
			if _hold_t >= hold_delay:
				_repeat_t -= delta
				if _repeat_t <= 0.0:
					_try_add(side)
					_repeat_t = repeat_interval

	_update_burning(delta)
	_flicker += delta
	dynamic.queue_redraw()


func _try_add(side: String) -> void:
	var inv: Inventory = _player.inventory
	if side == "logs":
		if logs >= max_logs:
			_say("Log hopper is full", log_mouth)
			return
		var item := inv.take_one(func(it: ItemData): return it.is_fuel)
		if item == null:
			_say("No logs to add", log_mouth)
			return
		logs += 1
		_fly(item, log_mouth, log_hopper)
	else:
		if _total_ores() >= max_ores:
			_say("Ore hopper is full", ore_mouth)
			return
		var item := inv.take_one(func(it: ItemData): return it.smelts_into != null)
		if item == null:
			_say("No ores to add", ore_mouth)
			return
		ore_counts[item] = ore_counts.get(item, 0) + 1
		_fly(item, ore_mouth, ore_hopper)


## The little throw animation. The count already went up (no delay on the
## action), this is purely visual: a copy of the item arcs into the hopper.
func _fly(item: ItemData, mouth: Node2D, hopper: Node2D) -> void:
	var piece := Polygon2D.new()
	var h := item.world_size * 0.5
	piece.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	piece.color = item.color
	piece.z_index = 20
	get_parent().add_child(piece)
	var from := _player.global_position + Vector2(0, -34)
	var to := mouth.global_position
	var height := 60.0 + absf(to.x - from.x) * 0.2
	piece.global_position = from
	var spin := randf_range(-10.0, 10.0)
	var t := piece.create_tween()
	# tween_method calls _fly_step with k going 0 -> 1: we place the piece
	# on a parabola (straight line + a sine "hump").
	t.tween_method(_fly_step.bind(piece, from, to, height, spin), 0.0, 1.0, fly_time)
	t.tween_callback(piece.queue_free)
	t.tween_callback(_bump.bind(hopper))


func _fly_step(k: float, piece: Node2D, from: Vector2, to: Vector2, height: float, spin: float) -> void:
	piece.global_position = from.lerp(to, k) + Vector2(0, -sin(k * PI) * height)
	piece.rotation = spin * k


func _bump(node: Node2D) -> void:
	var t := node.create_tween()
	node.scale = Vector2(1.08, 0.92)
	t.tween_property(node, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_prompt(side: String) -> void:
	prompt.visible = side != ""
	if side == "logs":
		prompt.text = "[E / Up] Add logs to furnace  %d/%d" % [logs, max_logs]
		prompt.position.x = log_mouth.position.x - prompt.size.x * 0.5
	elif side == "ores":
		prompt.text = "[E / Up] Add ores to furnace  %d/%d" % [_total_ores(), max_ores]
		prompt.position.x = ore_mouth.position.x - prompt.size.x * 0.5
	var ores := _total_ores()
	status.text = ("BURNING" if lit else "cold") + "   logs %d   ores %d" % [logs, ores]


# ======================================================================
#  LIGHTING: hit it to toggle
# ======================================================================
func is_hittable() -> bool:
	return true


func take_hit(hit: HitInfo) -> void:
	if _toggle_t > 0.0:
		return
	_toggle_t = toggle_cooldown
	if lit:
		_set_lit(false)
		_say("Fire out", self)
	elif logs > 0 or _burn_left > 0.0:
		_set_lit(true)
		_say("Lit!", self, Color(1, 0.75, 0.3))
	else:
		_say("Needs logs to light", self)
	FX.shake(0.12)
	_bump($Visual)


func _set_lit(on: bool) -> void:
	lit = on
	_update_fire_visuals()


func _update_fire_visuals() -> void:
	flames.emitting = lit
	smoke.emitting = lit
	glow.visible = lit


func _update_burning(delta: float) -> void:
	if not lit:
		return
	# Fuel
	_burn_left -= delta
	if _burn_left <= 0.0:
		if logs > 0:
			logs -= 1
			_burn_left += seconds_per_log
		else:
			_burn_left = 0.0
			_set_lit(false)
			_say("Out of fuel", self)
			return
	# Smelting: only if some ore type has enough for a bar
	var ore := _smeltable_ore()
	if ore == null:
		return
	_progress += delta / smelt_time
	if _progress >= 1.0:
		_progress = 0.0
		ore_counts[ore] -= ores_per_bar
		if ore_counts[ore] <= 0:
			ore_counts.erase(ore)
		_eject(ore.smelts_into)


func _smeltable_ore() -> ItemData:
	for ore in ore_counts:
		if ore_counts[ore] >= ores_per_bar:
			return ore
	return null


func _total_ores() -> int:
	var n := 0
	for ore in ore_counts:
		n += ore_counts[ore]
	return n


func _eject(bar: ItemData) -> void:
	var vel := Vector2(randf_range(-180, 180), randf_range(-380, -300))
	WorldItem.spawn(bar, 1, global_position + Vector2(0, -30), get_parent(), vel)
	FX.shake(0.15)
	_say("+1 " + bar.display_name, self, Color(1, 0.85, 0.5))
	_bump($Visual)


func _say(text: String, at: Node2D, color: Color = Color(0.9, 0.9, 0.9)) -> void:
	FX.popup_text(at.global_position + Vector2(0, -40), text, color, 15)


# ======================================================================
#  DRAWING the dynamic bits: log pile, ore pile, fire logs, progress bar
# ======================================================================
## Drawn on the "Dynamic" child node, so it appears IN FRONT of the furnace
## shapes (a node's own _draw always sits behind its children).
func _draw_dynamic() -> void:
	var c := dynamic
	# Logs stacked in the right hopper (2 per row, up to 14 visible)
	var lb := log_hopper.position
	for i in mini(logs, 14):
		var row := i / 2  # integer division on purpose
		var col := i % 2
		var r := Rect2(lb + Vector2(-24 + col * 24, -12 - row * 8), Vector2(22, 7))
		c.draw_rect(r, Color(0.55, 0.33, 0.17))
		c.draw_rect(r, Color(0.3, 0.18, 0.08), false, 1.0)
	# Ores piled in the left funnel (up to 15 visible)
	var ob := ore_hopper.position
	var drawn := 0
	for ore in ore_counts:
		for _j in mini(ore_counts[ore], 15 - drawn):
			var x := float((drawn % 5) * 9 - 18)
			var y := float(-8 - (drawn / 5) * 7)  # integer division on purpose
			c.draw_circle(ob + Vector2(x, y), 4.5, ore.color)
			drawn += 1
	# Logs burning in the hearth
	if _burn_left > 0.0 or (lit and logs > 0):
		var fire := Color(0.35, 0.18, 0.08).lerp(Color(1.0, 0.45, 0.15), 0.5 + 0.5 * sin(_flicker * 9.0)) if lit else Color(0.3, 0.2, 0.12)
		c.draw_rect(Rect2(Vector2(-18, -16), Vector2(36, 7)), fire)
		c.draw_rect(Rect2(Vector2(-12, -22), Vector2(26, 6)), fire.darkened(0.15))
	# Glow flicker
	if lit:
		glow.modulate.a = 0.75 + 0.25 * sin(_flicker * 13.0) * sin(_flicker * 7.3)
	# Smelting progress bar (only when there's something to smelt)
	if _smeltable_ore() != null:
		var w := 90.0
		var bar := Rect2(Vector2(-w * 0.5, -206), Vector2(w, 8))
		c.draw_rect(bar.grow(2), Color(0.08, 0.05, 0.04))
		c.draw_rect(Rect2(bar.position, Vector2(w * _progress, bar.size.y)), Color(1.0, 0.6, 0.2) if lit else Color(0.5, 0.4, 0.3))


# ======================================================================
#  SAVE / LOAD (so contents survive going to the mine and back)
# ======================================================================
func _key() -> String:
	return str(get_path())


func _save_state() -> void:
	var ores := {}
	for ore in ore_counts:
		ores[ore.resource_path] = ore_counts[ore]
	GameState.furnace_data[_key()] = {"logs": logs, "ores": ores, "lit": lit, "burn": _burn_left, "progress": _progress}


func _load_state() -> void:
	var d = GameState.furnace_data.get(_key())
	if d == null:
		return
	logs = d.logs
	lit = d.lit
	_burn_left = d.burn
	_progress = d.progress
	for path in d.ores:
		ore_counts[load(path)] = d.ores[path]
