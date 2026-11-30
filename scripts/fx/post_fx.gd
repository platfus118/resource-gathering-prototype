## Post-processing overlay (Autoload scene: scenes/post_fx.tscn).
## Open that scene and select "Effect" to tune grain / vignette /
## aberration in the Inspector (Material > Shader Parameters).
## O toggles it on/off so you can compare.
extends CanvasLayer


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_post_fx"):
		$Effect.visible = not $Effect.visible
