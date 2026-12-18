class_name SanityVignette
extends Control

const BORDER_BANDS := 9
const BORDER_STEP := 10.0
const BORDER_WIDTH := 14.0

var target_intensity := 0.0
var displayed_intensity := 0.0
var damage_pulse := 0.0
var pulse_phase := 0.0
var _last_drawn_intensity := 0.0

func configure(view_size: Vector2) -> void:
	size = view_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_sanity(current: float, maximum: float, impaired_threshold: float) -> void:
	var lost_ratio := clampf((maximum - current) / maxf(maximum, 1.0), 0.0, 1.0)
	target_intensity = lost_ratio * 0.22
	if current < impaired_threshold:
		target_intensity = maxf(target_intensity, 0.28)

func pulse_damage() -> void:
	damage_pulse = 0.48
	queue_redraw()

func _current_intensity() -> float:
	var low_sanity_pulse := (sin(pulse_phase) * 0.5 + 0.5) * 0.045 if target_intensity >= 0.2 else 0.0
	return clampf(displayed_intensity + damage_pulse + low_sanity_pulse, 0.0, 0.65)

func _process(delta: float) -> void:
	if displayed_intensity <= 0.0001 and target_intensity <= 0.0001 and damage_pulse <= 0.0001:
		if _last_drawn_intensity > 0.0:
			_last_drawn_intensity = 0.0
			queue_redraw()
		return
	displayed_intensity = move_toward(displayed_intensity, target_intensity, delta * 0.6)
	damage_pulse = move_toward(damage_pulse, 0.0, delta * 0.95)
	if target_intensity >= 0.2:
		pulse_phase = fmod(pulse_phase + delta * 3.5, TAU)
	var next_intensity := _current_intensity()
	if absf(next_intensity - _last_drawn_intensity) > 0.002 or (next_intensity <= 0.001 and _last_drawn_intensity > 0.0):
		queue_redraw()

func _draw() -> void:
	var intensity := _current_intensity()
	_last_drawn_intensity = intensity
	if intensity <= 0.001:
		return
	var viewport_rect := Rect2(Vector2.ZERO, size)
	for index in BORDER_BANDS:
		var band_progress := float(index) / BORDER_BANDS
		var color := Color(0.35, 0.01, 0.12, intensity * (1.0 - band_progress))
		draw_rect(
			viewport_rect.grow(-float(index) * BORDER_STEP),
			color,
			false,
			BORDER_WIDTH
		)
