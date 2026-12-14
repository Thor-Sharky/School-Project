extends PointLight2D
## Torch-style flicker: small random energy jitter, eased so it never strobes.

@export var base_energy: float = 1.0
@export var flicker_amount: float = 0.12
@export var flicker_rate: float = 9.0

var _target: float = 1.0
var _timer: float = 0.0


func _ready() -> void:
	energy = base_energy
	_target = base_energy
	_timer = randf() / flicker_rate


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 1.0 / flicker_rate
		_target = base_energy + randf_range(-flicker_amount, flicker_amount)
	energy = lerpf(energy, _target, clampf(delta * 14.0, 0.0, 1.0))
