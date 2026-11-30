## HazardArea: "touching this hurts". Spikes, the potato and the fly all
## use one of these, so the rule for getting hurt lives in ONE place.
##
## It sits on physics layer 6 ("hazards") and looks for layer 2 (player).
## WHY check every frame instead of only on body_entered? If you're still
## standing in the spikes when your invincibility runs out, you should get
## hurt again. body_entered would only fire once, when you first touched.
class_name HazardArea
extends Area2D

## Off = harmless (e.g. a stunned enemy).
@export var active: bool = true
## On = touching it KILLS (ground spikes). Off = it only makes you flinch
## (enemies, spike blocks).
@export var kills: bool = false


func _ready() -> void:
	collision_layer = 32   # layer 6: hazards
	collision_mask = 2     # layer 2: player
	monitorable = false


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for body in get_overlapping_bodies():
		if kills and body.has_method("die"):
			body.die()
		elif body.has_method("take_damage"):
			body.take_damage(global_position)
