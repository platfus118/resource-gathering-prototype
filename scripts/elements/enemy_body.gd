## EnemyBody: the part of an enemy that gets hit.
## It's a StaticBody2D on layer 4 ("resources"), the same layer as veins and
## trees, so the pick's swing finds it. The player never collides with
## layer 4, so it doesn't block you: the HazardArea next to it is what hurts.
##
## The two attacks do different things (a hidden mechanic for now):
##   * PICK: the enemy just flashes and keeps going. In the air you get a
##     small hop off it (a knockback), NOT a full pogo, so enemies can't be
##     used as free stepping stones.
##   * SHOT (C): stuns it in place. While it's stunned it's pogo-able like a
##     vein: full bounce, dash and jump refilled.
##
## It just forwards hits to the enemy script on its parent, so the enemy's
## rules (stun time, wiggle...) live in one place.
extends StaticBody2D


func _ready() -> void:
	collision_layer = 8   # layer 4: resources (pick + shot can find it)
	collision_mask = 0


func is_hittable() -> bool:
	return true


## The player asks this before pogoing: full bounce only while stunned.
func is_pogoable() -> bool:
	var p := get_parent()
	return p.has_method("is_stunned") and p.is_stunned()


## Pick hit: no stun, the enemy keeps moving.
func take_hit(hit: HitInfo) -> void:
	if get_parent().has_method("on_pick_hit"):
		get_parent().on_pick_hit(hit.direction)


func take_shot(shot: Node) -> void:
	if get_parent().has_method("on_hit"):
		get_parent().on_hit(signf(shot.direction.x))
