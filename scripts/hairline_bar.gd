class_name HairlineBar
extends Range
## Slim editorial progress meter without Godot ProgressBar's font minimum height.

var track_color := Color("#DDD6C7"):
	set(value):
		if track_color == value:
			return
		track_color = value
		_track_style.bg_color = value
		queue_redraw()

var fill_color := Color("#5A9486"):
	set(value):
		if fill_color == value:
			return
		fill_color = value
		_fill_style.bg_color = value
		queue_redraw()

var _track_style := StyleBoxFlat.new()
var _fill_style := StyleBoxFlat.new()
var _cached_radius := -1

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_style.bg_color = track_color
	_fill_style.bg_color = fill_color
	value_changed.connect(func(_v: float): queue_redraw())

func _draw() -> void:
	var r := int(round(size.y * 0.5))
	if r != _cached_radius:
		_cached_radius = r
		_track_style.set_corner_radius_all(r)
		_fill_style.set_corner_radius_all(r)
	draw_style_box(_track_style, Rect2(Vector2.ZERO, size))
	var span := maxf(max_value - min_value, 0.0001)
	var ratio := clampf((value - min_value) / span, 0.0, 1.0)
	if ratio <= 0.001:
		return
	var fill_w := maxf(size.x * ratio, minf(size.y, size.x))
	draw_style_box(_fill_style, Rect2(Vector2.ZERO, Vector2(fill_w, size.y)))
