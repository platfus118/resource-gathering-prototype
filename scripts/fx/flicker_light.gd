## A PointLight2D that breathes and flickers a little, like a small flame.
## Used for the player's light in the mine.
##
## WHY a light + CanvasModulate: the mine's CanvasModulate tints the whole
## scene almost black. A PointLight2D ADDS light back on top of that, but
## only inside its texture (a soft round blob). So everything near the
## player is lit and the rest stays dark, with no extra work per object.
extends PointLight2D

## Average brightness.
@export var base_energy: float = 1.1
## Radius of the light in pixels (the texture is scaled to this).
@export var radius: float = 150.0
## How much the brightness wobbles (0 = steady).
@export var flicker_amount: float = 0.12
## How fast it wobbles.
@export var flicker_speed: float = 7.0

var _t := 0.0


func _ready() -> void:
	# Build the soft round light texture in code: white in the middle fading
	# to nothing at the edge. The curve (several stops) keeps the very
	# center gentle instead of a hot white dot.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.75, 0.75, 0.75, 1), Color(0.25, 0.25, 0.25, 1), Color(0, 0, 0, 1)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	texture = tex
	texture_scale = radius * 2.0 / 256.0
	_t = randf() * 10.0


## Grow/shrink the light smoothly (light upgrades).
func set_radius(r: float) -> void:
	if not is_inside_tree():
		radius = r
		return
	var t := create_tween()
	t.tween_property(self, "radius", r, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	texture_scale = radius * 2.0 / 256.0
	_t += delta * flicker_speed
	# Two sine waves at odd ratios = irregular, flame-like wobble.
	var wobble := sin(_t) * 0.6 + sin(_t * 2.37 + 1.3) * 0.4
	energy = base_energy * (1.0 + wobble * flicker_amount)
