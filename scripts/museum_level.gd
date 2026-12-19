@tool
class_name MuseumLevel
extends Node2D

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const WORLD_RECT := Rect2(Vector2.ZERO, Vector2(2400, 1800))
const FLOOR_RECT := Rect2(80, 110, 2240, 1580)
const WEST_WING := Rect2(80, 110, 610, 1580)
const CENTRAL_HALL := Rect2(722, 110, 738, 1580)
const EAST_WING := Rect2(1492, 110, 828, 1580)

@export var floor_number := 0:
	set(value):
		floor_number = value
		queue_redraw()
@export var plan_style := "":
	set(value):
		plan_style = value
		queue_redraw()

var theme_id := "louvre"
var _cached_wall_rects: Array[Rect2] = []
var _cached_wall_child_count := -1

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
	var walls_node := get_node("Walls")
	var child_count := walls_node.get_child_count()
	if not Engine.is_editor_hint() and is_inside_tree() and child_count == _cached_wall_child_count:
		return _cached_wall_rects
	var result: Array[Rect2] = []
	result.resize(child_count)
	var children := walls_node.get_children()
	for i in child_count:
		result[i] = children[i].world_rect()
	if not Engine.is_editor_hint() and is_inside_tree():
		_cached_wall_rects = result
		_cached_wall_child_count = child_count
	return result

func artwork_nodes() -> Array[MuseumArtwork]:
	var result: Array[MuseumArtwork] = []
	for artwork in get_node("Artworks").get_children():
		result.append(artwork as MuseumArtwork)
	return result

func get_world_size() -> Vector2:
	if plan_style == "hawaii_rainforest_trail":
		return Vector2(4800.0, 900.0)
	return WORLD_RECT.size

func creek_hazard_zones() -> Array[Dictionary]:
	if plan_style != "hawaii_rainforest_trail":
		return []
	return [
		{
			"rect": Rect2(2180.0, 322.0, 480.0, 40.0),
			"respawn": Vector2(2075.0, 450.0),
		},
		{
			"rect": Rect2(2180.0, 538.0, 480.0, 62.0),
			"respawn": Vector2(2075.0, 450.0),
		},
		{
			"rect": Rect2(3130.0, 738.0, 200.0, 56.0),
			"respawn": Vector2(2975.0, 645.0),
		},
		{
			"rect": Rect2(3470.0, 738.0, 200.0, 56.0),
			"respawn": Vector2(2975.0, 645.0),
		},
	]

func _draw() -> void:
	match plan_style:
		"louvre_cour_carree":
			_draw_louvre_cour_carree()
			return
		"louvre_denon":
			_draw_louvre_denon()
			return
		"broad_veil":
			_draw_broad_veil_floor()
			return
		"amnh_ocean":
			_draw_amnh_ocean_floor()
			return
		"amnh_fossil_loop":
			_draw_amnh_fossil_loop_floor()
			return
		"arctic_ice_cave":
			_draw_arctic_ice_cave_floor()
			return
		"hawaii_rainforest_trail":
			_draw_hawaii_rainforest_trail_floor()
			return
	if theme_id == "hawaii_rainforest":
		_draw_hawaii_rainforest_trail_floor()
		return
	if theme_id == "north_pole_ice_cave":
		_draw_arctic_ice_cave_floor()
		return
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

func _draw_floor_inscription(text: String, center: Vector2, col: Color, fsize := 13) -> void:
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	var tsize := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	draw_string(font, center + Vector2(-tsize.x * 0.5, tsize.y * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

func _draw_louvre_cour_carree() -> void:
	draw_rect(WORLD_RECT, Color("#DDD5C5"))
	draw_rect(FLOOR_RECT, Color("#EAE3D4"))
	# Surrounding Egyptian & Mesopotamian honed limestone sculpture halls + East Daru parquet wing.
	_draw_limestone_wing(Rect2(80, 110, 1660, 1580), Color("#F2ECE0"), 150.0)
	_draw_parquet_wing(Rect2(1740, 110, 580, 1580))

	# Central Cour Carrée sunlit stone courtyard (x=760..1560, y=480..1320).
	var cour := Rect2(760, 480, 800, 840)
	draw_rect(cour, Color("#E7DFCA"))
	draw_rect(cour.grow(-22.0), Color("#EFE8D6"))
	draw_rect(cour.grow(-22.0), Color(0.62, 0.56, 0.46, 0.45), false, 2.0)
	draw_rect(cour.grow(-34.0), Color(0.62, 0.56, 0.46, 0.26), false, 1.0)
	# Courtyard compass & fountain octagon medallion around the central kiosk.
	var cc := Vector2(1160.0, 900.0)
	draw_arc(cc, 148.0, 0.0, TAU, 64, Color(0.62, 0.55, 0.44, 0.36), 2.0)
	draw_arc(cc, 108.0, 0.0, TAU, 64, Color(0.62, 0.55, 0.44, 0.28), 1.4)
	_draw_floor_inscription("COUR CARRÉE  ·  ANTIQUITIES", Vector2(1160.0, 710.0), Color(0.46, 0.41, 0.33, 0.55), 13)
	_draw_floor_inscription("DARU VESTIBULE", Vector2(2020.0, 780.0), Color(0.46, 0.39, 0.30, 0.50), 12)

func _draw_louvre_denon() -> void:
	draw_rect(WORLD_RECT, Color("#DDD5C5"))
	draw_rect(FLOOR_RECT, Color("#EAE0CC"))
	# Herringbone parquet across the Grande Galerie & Salle des États, honed limestone on the Daru Landing.
	_draw_parquet_wing(Rect2(80, 110, 1660, 1580))
	_draw_limestone_wing(Rect2(1740, 110, 580, 940), Color("#F2EDE1"), 150.0)
	_draw_parquet_wing(Rect2(1740, 1050, 580, 640))

	# Long Grande Galerie crimson-and-gold runner spine (x=120..1060, y=820..980).
	var runner := Rect2(140.0, 842.0, 900.0, 116.0)
	draw_rect(runner, Color(0.54, 0.22, 0.27, 0.14))
	draw_rect(runner, Color(0.68, 0.55, 0.33, 0.42), false, 1.8)
	draw_rect(runner.grow(-7.0), Color(0.54, 0.22, 0.27, 0.24), false, 1.0)
	_draw_floor_inscription("GRANDE GALERIE", Vector2(450.0, 900.0), Color(0.45, 0.34, 0.26, 0.58), 14)

	# Salle des États royal parquet inlay framing Mona Lisa's central partition.
	var salle := Rect2(1110.0, 300.0, 600.0, 1200.0)
	draw_rect(salle, Color(0.95, 0.91, 0.83, 0.35))
	draw_rect(salle, Color(0.66, 0.53, 0.31, 0.45), false, 2.0)
	_draw_floor_inscription("SALLE DES ÉTATS", Vector2(1410.0, 590.0), Color(0.46, 0.37, 0.26, 0.58), 14)

func _draw_broad_veil_floor() -> void:
	draw_rect(WORLD_RECT, Color("#CFD4D8"))
	draw_rect(FLOOR_RECT, Color("#E4E7E9"))
	_draw_concrete_wing(FLOOR_RECT, Color("#E6E9EB"), 190.0)

	# Signature Broad "Veil" cellular honeycomb skylight light-patches diagonally across the 3rd floor.
	var skylight_col := Color(1.0, 0.995, 0.97, 0.30)
	var skylight_rim := Color(0.70, 0.74, 0.78, 0.22)
	for row in 5:
		for col in 6:
			var cx := 340.0 + col * 290.0 + (row % 2) * 140.0
			var cy := 280.0 + row * 290.0
			# Skip inside the darkened Infinity Mirror Room (1320..1800, 200..640).
			if cx > 1240.0 and cx < 1880.0 and cy < 720.0:
				continue
			var cell := PackedVector2Array([
				Vector2(cx - 56.0, cy - 32.0),
				Vector2(cx + 12.0, cy - 48.0),
				Vector2(cx + 68.0, cy - 8.0),
				Vector2(cx + 48.0, cy + 36.0),
				Vector2(cx - 22.0, cy + 48.0),
				Vector2(cx - 68.0, cy + 12.0),
			])
			draw_colored_polygon(cell, skylight_col)
			var loop := cell.duplicate()
			loop.append(cell[0])
			draw_polyline(loop, skylight_rim, 1.1)

	# SW Sculptural Oculus Escalator Core inlay around entrance arrival (center ~ 390, 1410).
	var oculus_c := Vector2(390.0, 1410.0)
	draw_circle(oculus_c, 155.0, Color("#D7DCE0"))
	draw_arc(oculus_c, 155.0, 0.0, TAU, 64, Color("#9BA3AB"), 2.2)
	draw_circle(oculus_c, 112.0, Color("#ECEFF1"))
	draw_arc(oculus_c, 112.0, 0.0, TAU, 48, Color("#B0B7BF"), 1.4)
	for step_i in range(-3, 4):
		var sy := oculus_c.y + step_i * 18.0
		draw_line(Vector2(oculus_c.x - 68.0, sy), Vector2(oculus_c.x + 68.0, sy), Color(0.54, 0.58, 0.63, 0.40), 2.0)
	_draw_floor_inscription("OCULUS CORE", oculus_c + Vector2(0.0, -126.0), Color(0.35, 0.39, 0.44, 0.62), 11)

	# Central 360° Pop Sculpture Plaza concentric concrete rings.
	var plaza_c := Vector2(1280.0, 920.0)
	draw_arc(plaza_c, 250.0, 0.0, TAU, 72, Color(0.55, 0.59, 0.63, 0.35), 1.8)
	draw_arc(plaza_c, 175.0, 0.0, TAU, 64, Color(0.55, 0.59, 0.63, 0.25), 1.2)
	_draw_floor_inscription("POP SCULPTURE PLAZA", plaza_c + Vector2(0.0, 215.0), Color(0.36, 0.40, 0.45, 0.55), 12)

	# Enclosed darkened Kusama Infinity Mirror Room floor (x=1320..1800, y=200..640).
	var mirror_room := Rect2(1320.0, 200.0, 480.0, 440.0)
	draw_rect(mirror_room, Color("#181B26"))
	draw_rect(mirror_room.grow(-10.0), Color(0.45, 0.42, 0.58, 0.35), false, 1.2)
	# Deterministic starry lantern reflections across the dark mirror floor.
	var lantern_cols := [Color(1.0, 0.84, 0.46, 0.85), Color(1.0, 0.68, 0.52, 0.78), Color(0.92, 0.94, 1.0, 0.72)]
	for i in 46:
		var lx := mirror_room.position.x + 28.0 + fmod(float(i * 97 + 31), mirror_room.size.x - 56.0)
		var ly := mirror_room.position.y + 26.0 + fmod(float(i * 73 + 19), mirror_room.size.y - 52.0)
		var lr := 2.0 + float(i % 3) * 1.1
		var lc: Color = lantern_cols[i % 3]
		draw_circle(Vector2(lx, ly), lr * 2.4, Color(lc.r, lc.g, lc.b, 0.16))
		draw_circle(Vector2(lx, ly), lr, lc)
	_draw_floor_inscription("INFINITY MIRROR ROOM", Vector2(1560.0, 558.0), Color(0.92, 0.86, 0.72, 0.72), 11)

func _draw_amnh_ocean_floor() -> void:
	draw_rect(WORLD_RECT, Color("#C9BDA8"))
	draw_rect(FLOOR_RECT, Color("#E8E0CE"))
	_draw_terrazzo_wing(FLOOR_RECT, Color("#EBE3D3"), 180.0)

	# 1. West Circular Theodore Roosevelt Rotunda (center = 420, 900).
	var rot_c := Vector2(420.0, 900.0)
	draw_circle(rot_c, 265.0, Color("#F1EAD9"))
	draw_arc(rot_c, 265.0, 0.0, TAU, 72, Color("#A68B52"), 2.4)
	draw_arc(rot_c, 245.0, 0.0, TAU, 72, Color(0.65, 0.54, 0.32, 0.45), 1.2)
	draw_arc(rot_c, 110.0, 0.0, TAU, 48, Color(0.65, 0.54, 0.32, 0.42), 1.5)
	_draw_floor_inscription("ROOSEVELT ROTUNDA", rot_c + Vector2(0.0, 175.0), Color(0.42, 0.34, 0.23, 0.62), 13)

	# 2. Recessed North & South Forest Diorama Alcoves (darkened walnut/cedar stealth bays).
	for bay_rect in [
		Rect2(840.0, 110.0, 410.0, 340.0),
		Rect2(1250.0, 110.0, 410.0, 340.0),
		Rect2(840.0, 1350.0, 410.0, 340.0),
		Rect2(1250.0, 1350.0, 410.0, 340.0),
	]:
		draw_rect(bay_rect, Color("#D6CBB8"))
		draw_rect(bay_rect.grow(-8.0), Color(0.44, 0.35, 0.24, 0.35), false, 1.4)

	# 3. Central Milstein Hall of Ocean Life sunken oceanic terrazzo well + overhead Blue Whale silhouette!
	var ocean := Rect2(820.0, 490.0, 880.0, 820.0)
	draw_rect(ocean, Color("#C6D7D8"))
	draw_rect(ocean.grow(-14.0), Color("#BBD0D2"))
	draw_rect(ocean, Color("#8A7648"), false, 2.2)
	draw_rect(ocean.grow(-14.0), Color(0.42, 0.53, 0.56, 0.45), false, 1.2)
	# Subtle 94-foot overhead Blue Whale shadow cast across the Ocean Life floor.
	var wc := Vector2(1260.0, 955.0)
	var whale_shadow := PackedVector2Array([
		wc + Vector2(-310.0, -4.0),
		wc + Vector2(-240.0, -42.0),
		wc + Vector2(-80.0, -56.0),
		wc + Vector2(95.0, -34.0),
		wc + Vector2(235.0, -10.0),
		wc + Vector2(305.0, -54.0),
		wc + Vector2(280.0, -2.0),
		wc + Vector2(305.0, 52.0),
		wc + Vector2(235.0, 12.0),
		wc + Vector2(105.0, 38.0),
		wc + Vector2(-35.0, 92.0),
		wc + Vector2(-75.0, 54.0),
		wc + Vector2(-235.0, 40.0),
	])
	draw_colored_polygon(whale_shadow, Color(0.24, 0.38, 0.44, 0.16))
	_draw_floor_inscription("MILSTEIN HALL OF OCEAN LIFE", Vector2(1260.0, 535.0), Color(0.26, 0.38, 0.42, 0.68), 13)

	# 4. East Mignone Hall of Gems & Meteorites Vault.
	var vault := Rect2(1760.0, 350.0, 540.0, 1100.0)
	draw_rect(vault, Color("#DAD2C2"))
	draw_rect(vault.grow(-10.0), Color("#A68B52"), false, 1.6)
	_draw_floor_inscription("HALL OF GEMS & METEORITES", Vector2(2030.0, 900.0), Color(0.40, 0.34, 0.25, 0.60), 12)

func _draw_amnh_fossil_loop_floor() -> void:
	draw_rect(WORLD_RECT, Color("#C9BDA8"))
	draw_rect(FLOOR_RECT, Color("#E7DFCE"))
	_draw_terrazzo_wing(FLOOR_RECT, Color("#EAE2D1"), 180.0)

	# Outer Oval Racetrack Promenade around the 4th-Floor Fossil Halls.
	var track_outer := Rect2(180.0, 220.0, 2040.0, 1360.0)
	var track_inner := Rect2(540.0, 480.0, 1320.0, 840.0)
	draw_rect(track_outer, Color(0.95, 0.92, 0.85, 0.55))
	draw_rect(track_outer, Color("#A68B52"), false, 2.2)
	draw_rect(track_inner, Color("#E5DCC8"))
	draw_rect(track_inner, Color(0.65, 0.54, 0.32, 0.45), false, 1.5)

	# Two Fossil Island Podiums (West: Saurischian / T. rex; East: Ornithischian / Triceratops).
	var saur_podium := Rect2(646.0, 576.0, 448.0, 560.0)
	var orni_podium := Rect2(1386.0, 576.0, 448.0, 560.0)
	for pod in [saur_podium, orni_podium]:
		draw_rect(pod, Color("#D8CEBA"))
		draw_rect(pod.grow(-10.0), Color("#7D6344"), false, 1.8)
	_draw_floor_inscription("HALL OF SAURISCHIAN DINOSAURS", Vector2(870.0, 625.0), Color(0.38, 0.30, 0.20, 0.65), 11)
	_draw_floor_inscription("HALL OF ORNITHISCHIAN DINOSAURS", Vector2(1610.0, 625.0), Color(0.38, 0.30, 0.20, 0.65), 11)
	_draw_floor_inscription("4F  ·  DINOSAUR FOSSIL LOOP", Vector2(1240.0, 355.0), Color(0.42, 0.34, 0.22, 0.62), 14)

func _draw_arctic_ice_cave_floor() -> void:
	draw_rect(WORLD_RECT, Color("#8EB4C8"))
	draw_rect(FLOOR_RECT, Color("#E0EFF7"))

	# Crystalline glacier slab mosaic with pale frost seams & subsurface fractures.
	var slab := 210.0
	var cols := ceili(FLOOR_RECT.size.x / slab)
	var rows := ceili(FLOOR_RECT.size.y / slab)
	for col in cols:
		for row in rows:
			if (col * 3 + row * 2) % 2 == 1:
				var cell := Rect2(
					FLOOR_RECT.position + Vector2(col * slab, row * slab),
					Vector2(slab, slab)
				).intersection(FLOOR_RECT)
				draw_rect(cell, Color("#D7EAF4"))
	var seam_col := Color(0.44, 0.68, 0.81, 0.34)
	var x := FLOOR_RECT.position.x + slab
	while x < FLOOR_RECT.end.x - 1.0:
		draw_line(Vector2(x, FLOOR_RECT.position.y), Vector2(x, FLOOR_RECT.end.y), seam_col, 1.2)
		x += slab
	var y := FLOOR_RECT.position.y + slab
	while y < FLOOR_RECT.end.y - 1.0:
		draw_line(Vector2(FLOOR_RECT.position.x, y), Vector2(FLOOR_RECT.end.x, y), seam_col, 1.2)
		y += slab

	# Deterministic branching glacier frost cracks across the ice floor.
	for i in 18:
		var cx := 210.0 + fmod(float(i * 257 + 83), 1960.0)
		var cy := 210.0 + fmod(float(i * 193 + 59), 1380.0)
		var a0 := float((i * 47) % 360) * PI / 180.0
		var p0 := Vector2(cx, cy)
		var p1 := p0 + Vector2.from_angle(a0) * 68.0
		var p2 := p1 + Vector2.from_angle(a0 + 0.45) * 48.0
		var p3 := p1 + Vector2.from_angle(a0 - 0.62) * 34.0
		draw_line(p0, p1, Color(0.48, 0.72, 0.84, 0.38), 1.4)
		draw_line(p1, p2, Color(0.48, 0.72, 0.84, 0.32), 1.1)
		draw_line(p1, p3, Color(0.96, 0.995, 1.0, 0.65), 1.1)

	# 1. West Expedition Airlock duckboard threshold mat.
	var airlock := Rect2(105.0, 670.0, 390.0, 460.0)
	draw_rect(airlock, Color("#CFE4EE"))
	draw_rect(airlock.grow(-14.0), Color("#D8CCB4"))
	draw_rect(airlock.grow(-14.0), Color("#8B7253"), false, 1.8)
	var plank_y := airlock.position.y + 26.0
	while plank_y < airlock.end.y - 20.0:
		draw_line(Vector2(airlock.position.x + 18.0, plank_y), Vector2(airlock.end.x - 18.0, plank_y), Color(0.48, 0.38, 0.26, 0.28), 1.1)
		plank_y += 22.0
	_draw_floor_inscription("EXPEDITION AIRLOCK", Vector2(300.0, 1085.0), Color(0.32, 0.40, 0.46, 0.68), 11)

	# 2. North-West Meteorite Crater Vault concentric fractured-ice impact basin.
	var crater_c := Vector2(820.0, 330.0)
	draw_circle(crater_c, 195.0, Color("#CCE2EE"))
	draw_arc(crater_c, 195.0, 0.0, TAU, 64, Color(0.42, 0.65, 0.78, 0.48), 2.0)
	draw_circle(crater_c, 132.0, Color("#B7D6E6"))
	draw_arc(crater_c, 132.0, 0.0, TAU, 48, Color(0.95, 0.99, 1.0, 0.72), 1.5)
	draw_circle(crater_c, 78.0, Color("#96BFD4"))
	_draw_floor_inscription("METEORITE CRATER VAULT", crater_c + Vector2(0.0, 166.0), Color(0.24, 0.42, 0.53, 0.68), 12)

	# 3. South-West Ancient Skeleton Cavern excavated permafrost basin.
	var skel_pit := Rect2(340.0, 1250.0, 580.0, 390.0)
	draw_rect(skel_pit, Color("#C7DFEC"))
	draw_rect(skel_pit.grow(-12.0), Color("#BBD7E6"))
	draw_rect(skel_pit, Color(0.42, 0.65, 0.78, 0.52), false, 1.8)
	_draw_floor_inscription("ANCIENT SKELETON CAVERN", Vector2(630.0, 1608.0), Color(0.24, 0.42, 0.53, 0.66), 12)

	# 4. Central Permafrost Mammoth Rotunda surrounded by ice stalagmite pillars.
	var mam_c := Vector2(1220.0, 900.0)
	draw_circle(mam_c, 305.0, Color("#EAF6FC"))
	draw_arc(mam_c, 305.0, 0.0, TAU, 72, Color("#6F9EB6"), 2.2)
	draw_arc(mam_c, 286.0, 0.0, TAU, 72, Color(0.96, 0.995, 1.0, 0.85), 1.4)
	draw_circle(mam_c, 155.0, Color("#D5EAF5"))
	draw_arc(mam_c, 155.0, 0.0, TAU, 56, Color(0.44, 0.67, 0.80, 0.45), 1.5)
	_draw_floor_inscription("PERMAFROST MAMMOTH ROTUNDA", mam_c + Vector2(0.0, 245.0), Color(0.24, 0.43, 0.54, 0.68), 13)

	# 5. North-East Enclosed Frozen Alien Grotto (single-arch bioluminescent deep-ice chamber: x=1480..2140, y=150..610).
	var grotto := Rect2(1480.0, 150.0, 660.0, 460.0)
	draw_rect(grotto, Color("#1C3347"))
	draw_rect(grotto.grow(-10.0), Color(0.46, 0.84, 0.88, 0.38), false, 1.4)
	var crystal_cols := [Color(0.56, 0.96, 0.86, 0.82), Color(0.68, 0.88, 1.0, 0.80), Color(0.92, 0.99, 1.0, 0.75)]
	for i in 42:
		var gx := grotto.position.x + 28.0 + fmod(float(i * 103 + 29), grotto.size.x - 56.0)
		var gy := grotto.position.y + 26.0 + fmod(float(i * 79 + 17), grotto.size.y - 52.0)
		var gr := 2.0 + float(i % 3) * 1.0
		var gc: Color = crystal_cols[i % 3]
		draw_circle(Vector2(gx, gy), gr * 2.5, Color(gc.r, gc.g, gc.b, 0.16))
		draw_circle(Vector2(gx, gy), gr, gc)
	_draw_floor_inscription("FROZEN ALIEN GROTTO", Vector2(1810.0, 548.0), Color(0.76, 0.96, 0.94, 0.78), 12)

	# 6. East Sub-Glacial Saucer Trench & South-East Abandoned Science Team Camp.
	var saucer_c := Vector2(1980.0, 820.0)
	draw_circle(saucer_c, 165.0, Color("#C3DCEB"))
	draw_circle(saucer_c, 92.0, Color(0.95, 0.82, 0.52, 0.22))
	draw_arc(saucer_c, 165.0, 0.0, TAU, 56, Color(0.38, 0.60, 0.74, 0.45), 1.6)
	_draw_floor_inscription("SUB-GLACIAL ANOMALY", saucer_c + Vector2(0.0, 136.0), Color(0.24, 0.42, 0.53, 0.66), 11)

	var camp := Rect2(1580.0, 1230.0, 580.0, 410.0)
	draw_rect(camp, Color("#CFE4F0"))
	draw_rect(camp.grow(-10.0), Color(0.78, 0.42, 0.24, 0.48), false, 1.8)
	_draw_floor_inscription("ABANDONED SCIENCE TEAM CAMP", Vector2(1870.0, 1608.0), Color(0.26, 0.42, 0.52, 0.68), 12)

	# Soft Aurora Borealis skylight shafts filtering across the glacier floor.
	for beam_x in [460.0, 1090.0, 1690.0]:
		var poly := PackedVector2Array([
			Vector2(beam_x, 120.0),
			Vector2(beam_x + 170.0, 120.0),
			Vector2(beam_x + 310.0, 620.0),
			Vector2(beam_x + 140.0, 620.0),
		])
		draw_colored_polygon(poly, Color(0.64, 0.96, 0.88, 0.12))

func _draw_hawaii_rainforest_trail_floor() -> void:
	var hw_world := Rect2(Vector2.ZERO, Vector2(4800.0, 900.0))
	var hw_floor := Rect2(80.0, 92.0, 4640.0, 716.0)
	draw_rect(hw_world, Color("#2D4F35"))
	draw_rect(hw_floor, Color("#6D8D5B"))

	# Soft mossy rainforest turf texture & fern leaf patches across the jungle floor.
	var moss_patches := [Color("#638451"), Color("#789864"), Color("#5B7B4A")]
	var px := 130.0
	var p_idx := 0
	while px < 4680.0:
		var py := 140.0
		while py < 770.0:
			var jx := fmod(float((p_idx * 43) % 59), 44.0) - 22.0
			var jy := fmod(float((p_idx * 67) % 53), 38.0) - 19.0
			draw_circle(Vector2(px + jx, py + jy), 26.0 + float(p_idx % 3) * 8.0, moss_patches[p_idx % 3])
			py += 135.0
			p_idx += 1
		px += 165.0

	# Main compacted Hawaiian volcanic dirt & sandstone trail ribbon (Zones 1, 2, 5 + connectors).
	var dirt_outer := Color("#B8986C")
	var dirt_inner := Color("#CEB187")
	var trail_segments := [
		Rect2(90.0, 340.0, 1020.0, 260.0),   # Zone 1 Banyan Trailhead main path
		Rect2(470.0, 170.0, 340.0, 210.0),   # Banyan Arch north pocket
		Rect2(1070.0, 315.0, 1070.0, 285.0), # Zone 2 Bamboo & Petroglyph main path
		Rect2(1500.0, 560.0, 480.0, 190.0),  # Petroglyph & Shave Ice clearing
		Rect2(1840.0, 180.0, 260.0, 180.0),  # Coconut Water clearing
		Rect2(2680.0, 185.0, 360.0, 520.0),  # East Ravine junction & Rope Bridge overlook
		Rect2(3760.0, 190.0, 930.0, 535.0),  # Zone 5 Manoa Falls amphitheater
	]
	for seg: Rect2 in trail_segments:
		draw_rect(seg, dirt_outer)
		draw_rect(seg.grow(-10.0), dirt_inner)

	# Stepping flagstones embedded along the dirt trail.
	var sx := 150.0
	var s_idx := 0
	while sx < 2080.0:
		var sy := 455.0 + sin(sx * 0.008) * 38.0
		draw_set_transform(Vector2(sx, sy), 0.0, Vector2(1.35, 0.78))
		draw_circle(Vector2.ZERO, 15.0 + float(s_idx % 3) * 2.5, Color("#988E7E"))
		draw_circle(Vector2(-2.0, -2.0), 11.0, Color("#B0A696"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		sx += 68.0
		s_idx += 1

	# Zone 3 (x=2160..2680): Misty Jungle Ravine Gorge & Single-File Rope Suspension Bridge!
	var ravine := Rect2(2170.0, 92.0, 500.0, 716.0)
	draw_rect(ravine, Color("#2E6F73"))
	draw_rect(ravine.grow(-18.0), Color("#3D8B8E"))
	# Cascading whitewater foam streaks down the gorge.
	var wy := 115.0
	while wy < 785.0:
		var wx := 2240.0 + fmod(wy * 1.7, 340.0)
		draw_line(Vector2(wx, wy), Vector2(wx + 18.0, wy + 34.0), Color(0.86, 0.97, 0.96, 0.48), 2.4)
		draw_arc(Vector2(2420.0, wy), 58.0, 0.15 * PI, 0.85 * PI, 16, Color(0.84, 0.96, 0.95, 0.30), 1.8)
		wy += 64.0

	# Unrailed splash warning ripples just outside the rope bridge deck (y=322..362 & y=538..578).
	for splash_y: float in [342.0, 558.0]:
		var rx := 2220.0
		while rx < 2640.0:
			draw_arc(Vector2(rx, splash_y), 16.0, 0.0, TAU, 20, Color(0.88, 0.98, 0.98, 0.45), 1.3)
			rx += 76.0

	# Wooden Plank & Hemp-Rope Suspension Bridge (x=2155..2685, y=364..536).
	var bridge := Rect2(2155.0, 364.0, 530.0, 172.0)
	draw_rect(Rect2(bridge.position + Vector2(0.0, 10.0), bridge.size), Color(0.11, 0.24, 0.26, 0.36))
	draw_rect(bridge, Color("#7B5738"))
	var plank_x := bridge.position.x + 6.0
	var p_num := 0
	while plank_x < bridge.end.x - 8.0:
		var p_col := Color("#A87C51") if p_num % 2 == 0 else Color("#9A6F46")
		draw_rect(Rect2(plank_x, bridge.position.y + 8.0, 14.0, bridge.size.y - 16.0), p_col)
		plank_x += 18.0
		p_num += 1
	# Thick braided hemp side ropes & anchor posts.
	draw_line(Vector2(bridge.position.x, bridge.position.y + 5.0), Vector2(bridge.end.x, bridge.position.y + 5.0), Color("#CBB07A"), 5.0)
	draw_line(Vector2(bridge.position.x, bridge.end.y - 5.0), Vector2(bridge.end.x, bridge.end.y - 5.0), Color("#CBB07A"), 5.0)
	for post_x: float in [bridge.position.x + 6.0, bridge.end.x - 6.0]:
		for post_y: float in [bridge.position.y + 6.0, bridge.end.y - 6.0]:
			draw_circle(Vector2(post_x, post_y), 8.0, Color("#5A3D24"))
			draw_circle(Vector2(post_x, post_y), 5.0, Color("#B68B59"))

	# Zone 4 (x=3020..3780): Split Upper Wooden Canopy Boardwalk vs Lower Creek Stepping-Stones!
	var boardwalk := Rect2(3020.0, 150.0, 760.0, 210.0)
	draw_rect(Rect2(boardwalk.position + Vector2(0.0, 6.0), boardwalk.size), Color(0.18, 0.28, 0.17, 0.26))
	draw_rect(boardwalk, Color("#8B623F"))
	draw_rect(boardwalk.grow(-8.0), Color("#AD8157"))
	var bw_x := boardwalk.position.x + 14.0
	while bw_x < boardwalk.end.x - 10.0:
		draw_line(Vector2(bw_x, boardwalk.position.y + 8.0), Vector2(bw_x, boardwalk.end.y - 8.0), Color(0.38, 0.25, 0.14, 0.34), 1.4)
		bw_x += 20.0
	draw_rect(boardwalk.grow(-4.0), Color("#6A482B"), false, 3.0)

	# Lower Creek Branch & Giant Basalt Stepping-Stones (x=3020..3780, y=555..796).
	var creek_bed := Rect2(3020.0, 560.0, 760.0, 236.0)
	draw_rect(creek_bed, Color("#4A8F8E"))
	draw_rect(Rect2(3020.0, 560.0, 760.0, 172.0), Color("#92A67D")) # Shallow mossy gravel ford
	draw_rect(Rect2(3020.0, 732.0, 760.0, 64.0), Color("#347D80")) # Deep rushing creek channel along south edge!
	var st_x := 3055.0
	var st_i := 0
	while st_x < 3755.0:
		var st_y := 642.0 + sin(float(st_i) * 1.1) * 26.0
		draw_set_transform(Vector2(st_x, st_y), 0.0, Vector2(1.42, 0.86))
		draw_circle(Vector2(2.0, 3.0), 26.0, Color(0.16, 0.28, 0.25, 0.28))
		draw_circle(Vector2.ZERO, 25.0, Color("#7F857B"))
		draw_circle(Vector2(-3.0, -3.0), 19.0, Color("#9BA196"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		st_x += 74.0
		st_i += 1

	# Zone 5 (x=4150..4520): Mānoa Twin Falls Plunge Lagoon along North Cliff!
	var lagoon := Rect2(4150.0, 104.0, 340.0, 126.0)
	draw_rect(lagoon, Color("#2F7E83"))
	draw_rect(lagoon.grow(-10.0), Color("#46A0A3"))
	for rip_r: float in [42.0, 74.0, 108.0]:
		draw_arc(Vector2(4320.0, 165.0), rip_r, 0.05 * PI, 0.95 * PI, 28, Color(0.88, 0.98, 0.97, 0.45), 1.8)

	# Golden Hawaiian Rainforest Sunbeams filtering diagonally across the trail.
	for beam_x: float in [380.0, 1190.0, 2360.0, 3360.0, 4240.0]:
		var poly := PackedVector2Array([
			Vector2(beam_x, 96.0),
			Vector2(beam_x + 150.0, 96.0),
			Vector2(beam_x + 275.0, 660.0),
			Vector2(beam_x + 125.0, 660.0),
		])
		draw_colored_polygon(poly, Color(0.99, 0.97, 0.76, 0.13))

	_draw_floor_inscription("BANYAN TRAILHEAD", Vector2(285.0, 565.0), Color(0.32, 0.24, 0.15, 0.68), 12)
	_draw_floor_inscription("BAMBOO CATHEDRAL", Vector2(1240.0, 572.0), Color(0.32, 0.24, 0.15, 0.66), 12)
	_draw_floor_inscription("ROPE BRIDGE RAVINE", Vector2(2420.0, 452.0), Color(0.98, 0.95, 0.86, 0.78), 12)
	_draw_floor_inscription("CANOPY BOARDWALK", Vector2(3400.0, 336.0), Color(0.98, 0.94, 0.85, 0.72), 11)
	_draw_floor_inscription("CREEK STEPPING-STONES", Vector2(3400.0, 712.0), Color(0.22, 0.32, 0.24, 0.74), 11)
	_draw_floor_inscription("MĀNOA TWIN FALLS", Vector2(4320.0, 430.0), Color(0.32, 0.24, 0.15, 0.68), 13)
