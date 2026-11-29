## Post-processing overlay (Autoload scene: scenes/post_fx.tscn).
## Open that scene and select "Effect" to tune grain / vignette /
## aberration in the Inspector (Material > Shader Parameters).
## F2 toggles it on/off so you can compare.
extends CanvasLayer


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		$Effect.visible = not $Effect.visible
