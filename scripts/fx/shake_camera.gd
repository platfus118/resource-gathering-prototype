## Camera with "trauma"-based screenshake.
##
## WHY trauma? Instead of "shake for X seconds", hits ADD trauma (0..1) and
## it decays over time. The actual shake is trauma squared, so small hits
## barely move the camera, big hits really kick, and several quick hits
## stack naturally. (Idea from Squirrel Eiserloh's GDC talk on juice.)
extends Camera2D

@export var max_offset: Vector2 = Vector2(18, 12)
@export var max_roll_degrees: float = 2.0
## How fast trauma fades (per second).
@export var decay: float = 1.6
## How "buzzy" the shake is. Higher = faster jitter.
@export var noise_speed: float = 40.0

var trauma: float = 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	add_to_group("shake_camera")
	_noise.seed = randi()
	_noise.frequency = 0.5


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta * noise_speed
	if trauma > 0.0:
		trauma = maxf(trauma - decay * delta, 0.0)
		var power := trauma * trauma
		offset.x = max_offset.x * power * _noise.get_noise_2d(_t, 0.0)
		offset.y = max_offset.y * power * _noise.get_noise_2d(0.0, _t)
		rotation = deg_to_rad(max_roll_degrees) * power * _noise.get_noise_2d(_t, _t)
	else:
		offset = Vector2.ZERO
		rotation = 0.0
