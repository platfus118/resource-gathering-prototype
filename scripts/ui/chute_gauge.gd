## ChuteGauge: the parachute's charge, top-left of the screen.
## A small canopy icon and a bar that drains while you glide.
## Orange = fine, red and blinking = almost empty. Hidden until you own a chute.
extends Control

const ICON_W := 34.0
const BAR_W := 150.0
const BAR_H := 12.0

var player: Player
var _blink := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ICON_W + 10 + BAR_W + 60, 30)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	visible = GameState.has_parachute and player != null
	_blink += delta
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var cap := GameState.chute_capacity
	var t := clampf(player.chute / cap, 0.0, 1.0)
	var low := t < 0.25
	var col := Color(0.95, 0.6, 0.3)
	if low:
		col = Color(1.0, 0.3, 0.25)
		if t > 0.0 and fmod(_blink, 0.4) < 0.2:
			col = col.lightened(0.4)
	if player.chute_open:
		col = col.lightened(0.2)

	# canopy icon: a half dome with three lines down to the rider
	var c := Vector2(ICON_W * 0.5, 14)
	var dome := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		dome.append(c + Vector2(cos(a) * 16.0, sin(a) * 10.0))
	draw_colored_polygon(dome, col if t > 0.0 else Color(0.4, 0.4, 0.4))
	for x in [-14.0, 0.0, 14.0]:
		draw_line(c + Vector2(x, 0), c + Vector2(0, 14), Color(0.9, 0.85, 0.75), 1.0)

	# bar
	var bar := Rect2(ICON_W + 10, 8, BAR_W, BAR_H)
	draw_rect(bar.grow(2), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(BAR_W * t, BAR_H)), col)
	draw_rect(bar, Color(1, 1, 1, 0.35), false, 1.0)
	var font := get_theme_default_font()
	var label := "%.1fs" % player.chute if t > 0.0 else "empty"
	draw_string(font, Vector2(bar.end.x + 8, bar.end.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
