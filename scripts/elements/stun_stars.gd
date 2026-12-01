## StunStars: the little circle of stars over a stunned enemy's head.
## A tiny helper both enemies share, so they look stunned the same way and
## you only change it here. (Static = call it without making a node.)
class_name StunStars
extends RefCounted


static func draw_on(canvas: CanvasItem, center: Vector2, t: float) -> void:
	for i in 3:
		var a := t * 5.0 + TAU * i / 3.0
		var p := center + Vector2(cos(a) * 12.0, sin(a) * 4.0)
		var s := 3.5
		canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.35, -s * 0.35),
			p + Vector2(s, 0), p + Vector2(s * 0.35, s * 0.35), p + Vector2(0, s), p + Vector2(-s * 0.35, s * 0.35),
			p + Vector2(-s, 0), p + Vector2(-s * 0.35, -s * 0.35)]), Color(1.0, 0.92, 0.45))
