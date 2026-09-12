class_name ImpactBurst
extends Node2D

const LIFETIME := 0.55
const GRAVITY := Vector2(0.0, 180.0)
const PRIMARY_COLOR := Color("#fff4c2")
const SECONDARY_COLOR := Color("#ff4b5c")

var elapsed := 0.0
var particles: Array[Dictionary] = []

func setup(seed_value: int, particle_count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for index in particle_count:
		var direction := Vector2.from_angle(rng.randf_range(0.0, TAU))
		particles.append({
			"velocity": direction * rng.randf_range(95.0, 260.0),
			"radius": rng.randf_range(2.5, 6.5),
			"color": PRIMARY_COLOR if index % 3 == 0 else SECONDARY_COLOR,
		})
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var progress := clampf(elapsed / LIFETIME, 0.0, 1.0)
	for particle in particles:
		var velocity: Vector2 = particle.velocity
		var particle_position := velocity * elapsed + GRAVITY * elapsed * elapsed * 0.5
		var color: Color = particle.color
		color.a = (1.0 - progress) * 0.9
		draw_circle(
			particle_position,
			float(particle.radius) * (1.0 - progress * 0.65),
			color
		)
	var ring_color := Color(1.0, 0.9, 0.55, (1.0 - progress) * 0.7)
	draw_arc(Vector2.ZERO, lerpf(12.0, 72.0, progress), 0.0, TAU, 40, ring_color, 4.0)

