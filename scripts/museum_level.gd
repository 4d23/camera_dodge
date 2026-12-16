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

var theme_id := "louvre"

func set_theme(new_theme: String) -> void:
	theme_id = new_theme
	for wall in get_node("Walls").get_children():
		if "theme_id" in wall:
			wall.theme_id = new_theme
			wall.queue_redraw()
	for artwork in get_node("Artworks").get_children():
		if "theme_id" in artwork:
			artwork.theme_id = new_theme
			artwork.queue_redraw()
	if has_node("Markers"):
		for marker in get_node("Markers").get_children():
			if "theme_id" in marker:
				marker.theme_id = new_theme
				marker.queue_redraw()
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
	if theme_id == "la_modern":
		_draw_la_modern_floor()
		return
	if theme_id == "ny_natural_history":
		_draw_ny_history_floor()
		return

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

func _draw_la_modern_floor() -> void:
	draw_rect(WORLD_RECT, Color("#CFD4D8"))
	draw_rect(FLOOR_RECT, Color("#E3E6E8"))
	# Smooth polished architectural concrete in West & Central galleries.
	_draw_concrete_wing(WEST_WING, Color("#E6E9EB"), 200.0)
	_draw_concrete_wing(CENTRAL_HALL, Color("#E1E5E8"), 200.0)
	# Warm California white-oak wide-plank gallery in East wing.
	_draw_oak_plank_wing(EAST_WING)
	for threshold_x in [690.0, 1460.0]:
		var strip := Rect2(threshold_x, FLOOR_RECT.position.y, 32.0, FLOOR_RECT.size.y)
		draw_rect(strip, Color("#D5D9DD"))
		draw_line(strip.position, Vector2(strip.position.x, strip.end.y), Color(0.45, 0.49, 0.53, 0.45), 1.4)
		draw_line(Vector2(strip.end.x, strip.position.y), strip.end, Color(0.45, 0.49, 0.53, 0.45), 1.4)

func _draw_concrete_wing(wing: Rect2, base_color: Color, slab_size: float) -> void:
	draw_rect(wing, base_color)
	var alt := base_color.darkened(0.015)
	var cols := ceili(wing.size.x / slab_size)
	var rows := ceili(wing.size.y / slab_size)
	for col in cols:
		for row in rows:
			if (col * 3 + row) % 2 == 1:
				var cell := Rect2(wing.position + Vector2(col * slab_size, row * slab_size), Vector2(slab_size, slab_size)).intersection(wing)
				draw_rect(cell, alt)
	var joint := Color(0.56, 0.60, 0.64, 0.32)
	var x := wing.position.x + slab_size
	while x < wing.end.x - 1.0:
		draw_line(Vector2(x, wing.position.y), Vector2(x, wing.end.y), joint, 1.2)
		x += slab_size
	var y := wing.position.y + slab_size
	while y < wing.end.y - 1.0:
		draw_line(Vector2(wing.position.x, y), Vector2(wing.end.x, y), joint, 1.2)
		y += slab_size
	# Subtle California skylight sunbeam patches.
	for beam_y in [260.0, 860.0, 1380.0]:
		var b0 := Vector2(wing.position.x + 50.0, beam_y)
		var poly := PackedVector2Array([
			b0,
			b0 + Vector2(180.0, 0.0),
			b0 + Vector2(250.0, 130.0),
			b0 + Vector2(70.0, 130.0),
		])
		draw_colored_polygon(poly, Color(1.0, 0.99, 0.95, 0.22))

func _draw_oak_plank_wing(wing: Rect2) -> void:
	var base := Color("#E5D5B7")
	draw_rect(wing, base)
	var plank_h := 26.0
	var rows := int(wing.size.y / plank_h)
	for row in rows:
		var y := wing.position.y + row * plank_h
		if row % 2 == 0:
			draw_rect(Rect2(wing.position.x, y, wing.size.x, plank_h), Color("#EADBC0"))
		draw_line(Vector2(wing.position.x, y), Vector2(wing.end.x, y), Color(0.68, 0.57, 0.43, 0.26), 1.0)
	draw_rect(wing.grow(-12.0), Color(0.56, 0.48, 0.37, 0.30), false, 1.5)

func _draw_ny_history_floor() -> void:
	draw_rect(WORLD_RECT, Color("#C9BDA8"))
	draw_rect(FLOOR_RECT, Color("#E7DFCE"))
	_draw_terrazzo_wing(WEST_WING, Color("#ECE5D5"), 180.0)
	_draw_terrazzo_wing(CENTRAL_HALL, Color("#E8E0CE"), 180.0)
	_draw_terrazzo_wing(EAST_WING, Color("#EFE8D8"), 180.0)
	for threshold_x in [690.0, 1460.0]:
		var strip := Rect2(threshold_x, FLOOR_RECT.position.y, 32.0, FLOOR_RECT.size.y)
		draw_rect(strip, Color("#D6CBB7"))
		draw_line(strip.position, Vector2(strip.position.x, strip.end.y), Color("#A68B52"), 1.6)
		draw_line(Vector2(strip.end.x, strip.position.y), strip.end, Color("#A68B52"), 1.6)

func _draw_terrazzo_wing(wing: Rect2, base_color: Color, bay_size: float) -> void:
	draw_rect(wing, base_color)
	# Subtle mineral aggregate terrazzo flecks (deterministic pattern).
	var fleck_colors := [Color(0.63, 0.67, 0.58, 0.32), Color(0.74, 0.58, 0.48, 0.28), Color(0.58, 0.53, 0.45, 0.26)]
	var fx := wing.position.x + 28.0
	var idx := 0
	while fx < wing.end.x - 20.0:
		var fy := wing.position.y + 24.0
		while fy < wing.end.y - 20.0:
			var jx := fmod(float((idx * 37) % 29), 24.0) - 12.0
			var jy := fmod(float((idx * 53) % 31), 24.0) - 12.0
			draw_circle(Vector2(fx + jx, fy + jy), 1.7, fleck_colors[idx % 3])
			fy += 56.0
			idx += 1
		fx += 56.0
	# Warm antique-brass terrazzo divider grid strips.
	var brass := Color(0.70, 0.58, 0.34, 0.42)
	var x := wing.position.x + bay_size
	while x < wing.end.x - 1.0:
		draw_line(Vector2(x, wing.position.y), Vector2(x, wing.end.y), brass, 1.4)
		x += bay_size
	var y := wing.position.y + bay_size
	while y < wing.end.y - 1.0:
		draw_line(Vector2(wing.position.x, y), Vector2(wing.end.x, y), brass, 1.4)
		y += bay_size
	draw_rect(wing.grow(-12.0), Color("#A88D54"), false, 1.6)
