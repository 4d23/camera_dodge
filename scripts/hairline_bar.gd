class_name HairlineBar
extends Range
## Slim editorial progress meter without Godot ProgressBar's font minimum height.

var track_color := Color("#DDD6C7"):
	set(value):
		track_color = value
		queue_redraw()

var fill_color := Color("#5A9486"):
	set(value):
		fill_color = value
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_changed.connect(func(_v: float): queue_redraw())

func _draw() -> void:
	var radius := size.y * 0.5
	_draw_pill(Rect2(Vector2.ZERO, size), track_color, radius)
	var span := maxf(max_value - min_value, 0.0001)
	var ratio := clampf((value - min_value) / span, 0.0, 1.0)
	if ratio <= 0.001:
		return
	var fill_w := maxf(size.x * ratio, minf(size.y, size.x))
	_draw_pill(Rect2(Vector2.ZERO, Vector2(fill_w, size.y)), fill_color, radius)

func _draw_pill(rect: Rect2, color: Color, radius: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	var r := int(round(radius))
	style.set_corner_radius_all(r)
	draw_style_box(style, rect)
