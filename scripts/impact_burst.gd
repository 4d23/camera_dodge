class_name ImpactBurst
extends Node2D

const LIFETIME := 0.55
const GRAVITY := Vector2(0.0, 180.0)
const PRIMARY_COLOR := Color("#fff4c2")
const SECONDARY_COLOR := Color("#ff4b5c")

var elapsed := 0.0
var _velocities := PackedVector2Array()
var _radii := PackedFloat32Array()

func setup(seed_value: int, particle_count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_velocities.resize(particle_count)
	_radii.resize(particle_count)
	for index in particle_count:
		var direction := Vector2.from_angle(rng.randf_range(0.0, TAU))
		_velocities[index] = direction * rng.randf_range(95.0, 260.0)
		_radii[index] = rng.randf_range(2.5, 6.5)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var progress := clampf(elapsed / LIFETIME, 0.0, 1.0)
	var gravity_offset := GRAVITY * (elapsed * elapsed * 0.5)
	var alpha := (1.0 - progress) * 0.9
	var radius_scale := 1.0 - progress * 0.65
	var primary := Color(PRIMARY_COLOR.r, PRIMARY_COLOR.g, PRIMARY_COLOR.b, alpha)
	var secondary := Color(SECONDARY_COLOR.r, SECONDARY_COLOR.g, SECONDARY_COLOR.b, alpha)
	for index in _velocities.size():
		var pos := _velocities[index] * elapsed + gravity_offset
		draw_circle(pos, _radii[index] * radius_scale, primary if index % 3 == 0 else secondary)
	var ring_color := Color(1.0, 0.9, 0.55, (1.0 - progress) * 0.7)
	draw_arc(Vector2.ZERO, lerpf(12.0, 72.0, progress), 0.0, TAU, 40, ring_color, 4.0)
