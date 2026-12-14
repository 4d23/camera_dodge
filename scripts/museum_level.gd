@tool
class_name MuseumLevel
extends Node2D

const WORLD_RECT := Rect2(Vector2.ZERO, Vector2(2400, 1800))
const FLOOR_RECT := Rect2(80, 110, 2240, 1580)
const WEST_WING := Rect2(80, 110, 610, 1580)
const CENTRAL_HALL := Rect2(722, 110, 738, 1580)
const EAST_WING := Rect2(1492, 110, 828, 1580)

@export var floor_number := 0:
	set(value):
		floor_number = value
		queue_redraw()

func set_active(value: bool) -> void:
	visible = value
	process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	for wall in get_node("Walls").get_children():
		wall.collision_layer = 1 if value else 0

func wall_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for wall in get_node("Walls").get_children():
		result.append(wall.world_rect())
	return result

func artwork_nodes() -> Array[MuseumArtwork]:
	var result: Array[MuseumArtwork] = []
	for artwork in get_node("Artworks").get_children():
		result.append(artwork as MuseumArtwork)
	return result

func _draw() -> void:
	# Exterior architectural surround and continuous threshold stone base.
	draw_rect(WORLD_RECT, Color("#DDD5C5"))
	draw_rect(FLOOR_RECT, Color("#EAE3D4"))

	if floor_number == 0:
		# Ground floor (Sculpture & Antiquities): honed limestone in West & Central,
		# pale herringbone parquet in the East gallery.
		_draw_limestone_wing(WEST_WING, Color("#F3EEE3"), 160.0)
		_draw_limestone_wing(CENTRAL_HALL, Color("#EFE9DC"), 160.0)
		_draw_parquet_wing(EAST_WING)
	else:
		# Upper floor (Grand Painting Galleries): herringbone oak in the painting
		# wings, honed limestone in the central Daru staircase hall.
		_draw_parquet_wing(WEST_WING)
		_draw_limestone_wing(CENTRAL_HALL, Color("#F2EDE1"), 160.0)
		_draw_parquet_wing(EAST_WING)

	# Polished limestone threshold strips between the three wings.
	for threshold_x in [690.0, 1460.0]:
		var strip := Rect2(threshold_x, FLOOR_RECT.position.y, 32.0, FLOOR_RECT.size.y)
		draw_rect(strip, Color("#E5DDD0"))
		draw_line(strip.position, Vector2(strip.position.x, strip.end.y), Color(0.66, 0.61, 0.53, 0.45), 1.5)
		draw_line(Vector2(strip.end.x, strip.position.y), strip.end, Color(0.66, 0.61, 0.53, 0.45), 1.5)

func _draw_limestone_wing(wing: Rect2, base_color: Color, tile_size: float) -> void:
	draw_rect(wing, base_color)
	var subtle_alt := base_color.darkened(0.018)
	var cols := ceili(wing.size.x / tile_size)
	var rows := ceili(wing.size.y / tile_size)
	for col in cols:
		for row in rows:
			if (col + row) % 2 == 1:
				var cell := Rect2(
					wing.position + Vector2(col * tile_size, row * tile_size),
					Vector2(tile_size, tile_size)
				).intersection(wing)
				if cell.size.x > 0.0 and cell.size.y > 0.0:
					draw_rect(cell, subtle_alt)
	var joint_color := Color(0.73, 0.68, 0.60, 0.30)
	var x := wing.position.x + tile_size
	while x < wing.end.x - 1.0:
		draw_line(Vector2(x, wing.position.y), Vector2(x, wing.end.y), joint_color, 1.2)
		x += tile_size
	var y := wing.position.y + tile_size
	while y < wing.end.y - 1.0:
		draw_line(Vector2(wing.position.x, y), Vector2(wing.end.x, y), joint_color, 1.2)
		y += tile_size
	draw_rect(wing.grow(-10.0), Color(0.68, 0.63, 0.55, 0.22), false, 1.5)

func _draw_parquet_wing(wing: Rect2) -> void:
	var base := Color("#EAE0CC")
	var warm_band := Color("#E4D8C1")
	var light_band := Color("#EFE6D4")
	var line_color := Color(0.68, 0.60, 0.49, 0.28)
	draw_rect(wing, base)

	var inset := wing.grow(-18.0)
	var col_w := 44.0
	var row_h := 22.0
	var cols := int(inset.size.x / col_w)
	var rows := int(inset.size.y / row_h) - 1
	var origin := inset.position + Vector2((inset.size.x - cols * col_w) * 0.5, 8.0)

	for col in cols:
		var x0 := origin.x + col * col_w
		var xm := x0 + col_w * 0.5
		var x1 := x0 + col_w
		for row in rows:
			var y0 := origin.y + row * row_h
			var y1 := y0 + row_h
			var y2 := y1 + row_h
			var left_plank := PackedVector2Array([
				Vector2(x0, y1),
				Vector2(xm, y0),
				Vector2(xm, y1),
				Vector2(x0, y2),
			])
			var right_plank := PackedVector2Array([
				Vector2(xm, y0),
				Vector2(x1, y1),
				Vector2(x1, y2),
				Vector2(xm, y1),
			])
			draw_colored_polygon(left_plank, light_band if (row + col) % 2 == 0 else base)
			draw_colored_polygon(right_plank, warm_band if (row + col) % 2 == 0 else base.darkened(0.02))
			draw_line(Vector2(x0, y1), Vector2(xm, y0), line_color, 1.1)
			draw_line(Vector2(xm, y0), Vector2(x1, y1), line_color, 1.1)
		draw_line(Vector2(x0, origin.y + row_h), Vector2(x0, origin.y + rows * row_h + row_h), Color(0.66, 0.58, 0.47, 0.18), 1.0)

	# Classic parquet border strip around the room.
	draw_rect(inset.grow(4.0), Color(0.66, 0.58, 0.47, 0.34), false, 1.5)
	draw_rect(inset, Color(0.76, 0.69, 0.58, 0.25), false, 1.0)
