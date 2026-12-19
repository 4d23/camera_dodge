@tool
class_name MuseumArtwork
extends Node2D

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const SERIF_ITALIC_FONT := preload("res://assets/fonts/LibreBaskerville-Italic.ttf")
const ART_FRAME := Rect2(-43, -56, 86, 112)
const ART_IMAGE := Rect2(-35, -48, 70, 96)
const ICE_ART_FRAME := Rect2(-58, -42, 116, 84)
const ICE_ART_IMAGE := Rect2(-50, -34, 100, 68)
const ARTWORK_Z_INDEX := 2

@export var artwork_name := "Artwork":
	set(value):
		artwork_name = value
		queue_redraw()
@export var room_name := "Room":
	set(value):
		room_name = value
		queue_redraw()
@export var artwork_texture: Texture2D:
	set(value):
		artwork_texture = value
		queue_redraw()

var visited := false
var view_progress := 0.0
var seconds_remaining := 0.0
var theme_id := "louvre"
var _carpet_node: Polygon2D
var _carpet_local_aabb := Rect2()
var _carpet_aabb_valid := false

func _ready() -> void:
	z_as_relative = false
	_update_static_z_index()
	_hide_legacy_carpet_texture()
	add_to_group("museum_artworks")
	queue_redraw()

func _update_static_z_index() -> void:
	# Artwork is floor-level scenery: above its carpet (z=1), but always below
	# the player and tourists, whose depth indices follow their world Y position.
	z_index = ARTWORK_Z_INDEX

func _carpet() -> Polygon2D:
	if _carpet_node == null or not is_instance_valid(_carpet_node):
		_carpet_node = get_node_or_null("Carpet") as Polygon2D
		_carpet_aabb_valid = false
	return _carpet_node

func _ensure_carpet_bounds(carpet: Polygon2D) -> void:
	if _carpet_aabb_valid and not Engine.is_editor_hint():
		return
	var poly := carpet.polygon
	if poly.is_empty():
		_carpet_local_aabb = Rect2()
		_carpet_aabb_valid = true
		return
	var min_pt := poly[0]
	var max_pt := poly[0]
	for i in range(1, poly.size()):
		var p := poly[i]
		min_pt.x = minf(min_pt.x, p.x)
		min_pt.y = minf(min_pt.y, p.y)
		max_pt.x = maxf(max_pt.x, p.x)
		max_pt.y = maxf(max_pt.y, p.y)
	_carpet_local_aabb = Rect2(min_pt, max_pt - min_pt).grow(1.0)
	_carpet_aabb_valid = true

func _hide_legacy_carpet_texture() -> void:
	var carpet := _carpet()
	if carpet != null:
		carpet.self_modulate = Color(1.0, 1.0, 1.0, 0.0)

func set_visited(value: bool) -> void:
	if visited == value:
		return
	visited = value
	queue_redraw()

func contains_world_point(point: Vector2) -> bool:
	var carpet := _carpet()
	if carpet == null:
		return false
	_ensure_carpet_bounds(carpet)
	var local_pt := carpet.to_local(point)
	if not _carpet_local_aabb.has_point(local_pt):
		return false
	return Geometry2D.is_point_in_polygon(local_pt, carpet.polygon)

func viewing_position() -> Vector2:
	var carpet := _carpet()
	if carpet == null or carpet.polygon.is_empty():
		return global_position
	var center := Vector2.ZERO
	for point in carpet.polygon:
		center += point
	return carpet.to_global(center / carpet.polygon.size())

func set_view_progress(progress: float, remaining: float) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	if is_equal_approx(view_progress, clamped) and is_equal_approx(seconds_remaining, remaining):
		return
	view_progress = clamped
	seconds_remaining = remaining
	queue_redraw()

func _local_carpet_polygon() -> PackedVector2Array:
	var carpet := get_node_or_null("Carpet") as Polygon2D
	var pts := PackedVector2Array()
	if carpet == null or carpet.polygon.size() < 3:
		return pts
	carpet.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	for p in carpet.polygon:
		pts.append(carpet.transform * p)
	return pts

func _frame_rect() -> Rect2:
	return ICE_ART_FRAME if theme_id in ["north_pole_ice_cave", "hawaii_rainforest"] else ART_FRAME

func _image_rect() -> Rect2:
	return ICE_ART_IMAGE if theme_id in ["north_pole_ice_cave", "hawaii_rainforest"] else ART_IMAGE

func _draw() -> void:
	var frame_r := _frame_rect()
	var image_r := _image_rect()
	var rug_poly := _local_carpet_polygon()
	var rug_center := Vector2(0.0, 92.0)
	if not rug_poly.is_empty():
		rug_center = _draw_viewing_rug(rug_poly)
		if theme_id not in ["la_modern", "hawaii_rainforest"]:
			_draw_velvet_stanchions(rug_center)

	# Soft contact shadow behind the frame.
	var shadow_tint := Color(0.16, 0.32, 0.42, 0.22) if theme_id == "north_pole_ice_cave" else Color(0.20, 0.17, 0.14, 0.18)
	draw_rect(Rect2(frame_r.position + Vector2(2.5, 4.0), frame_r.size), shadow_tint, true)

	if theme_id == "north_pole_ice_cave":
		# Sculpted crystalline glacier-ice block vitrine with frosty cyan bevels.
		draw_rect(frame_r, Color("#4D7B93"), true)
		draw_rect(frame_r.grow(-2.0), Color("#C2E4F2") if not visited else Color("#AEE0D6"), true)
		draw_rect(frame_r.grow(-4.8), Color("#7FAAC0"), true)
		draw_rect(frame_r.grow(-6.2), Color("#EFFAFE"), true)
	elif theme_id == "hawaii_rainforest":
		# Carved Hawaiian koa-wood & golden-bamboo trail viewpoint signboard.
		draw_rect(frame_r, Color("#4A321F"), true)
		draw_rect(frame_r.grow(-2.2), Color("#C39B58") if not visited else Color("#588E68"), true)
		draw_rect(frame_r.grow(-4.6), Color("#6B492D"), true)
		draw_rect(frame_r.grow(-6.2), Color("#F4EDE0"), true)
	elif theme_id == "la_modern":
		# Contemporary shadow-box float frame.
		draw_rect(frame_r, Color("#2A2E35"), true)
		draw_rect(frame_r.grow(-2.5), Color("#FAFAFA"), true)
	elif theme_id == "ny_natural_history":
		# Dark walnut & brass specimen vitrine frame.
		draw_rect(frame_r, Color("#493220"), true)
		draw_rect(frame_r.grow(-2.2), Color("#B89655"), true)
		draw_rect(frame_r.grow(-4.5), Color("#5E412B"), true)
		draw_rect(frame_r.grow(-6.0), Color("#EFE7D6"), true)
	else:
		# Gilt-bronze & walnut museum frame with linen mat.
		draw_rect(frame_r, Color("#5A4730"), true)
		draw_rect(frame_r.grow(-1.8), Color("#C2A262") if visited else Color("#B39356"), true)
		draw_rect(frame_r.grow(-4.5), Color("#7A6136"), true)
		draw_rect(frame_r.grow(-6.0), Color("#F2ECE0"), true)

	if artwork_texture:
		draw_texture_rect(artwork_texture, image_r, false)
	draw_rect(image_r, Color(0.16, 0.14, 0.11, 0.28), false, 1.0)
	if theme_id == "north_pole_ice_cave":
		draw_line(image_r.position + Vector2(4.0, 14.0), image_r.position + Vector2(18.0, 4.0), Color(1.0, 1.0, 1.0, 0.55), 1.6)
		draw_line(image_r.position + Vector2(10.0, 18.0), image_r.position + Vector2(26.0, 6.0), Color(1.0, 1.0, 1.0, 0.35), 1.1)

	# Small brass gallery placard beside or beneath the frame.
	var placard := (
		Rect2(frame_r.end.x + 6.0, frame_r.end.y - 24.0, 16.0, 11.0)
		if absf(rug_center.x) < 40.0
		else Rect2(-8.0, frame_r.end.y + 5.0, 16.0, 11.0)
	)
	draw_rect(Rect2(placard.position + Vector2(1.0, 1.5), placard.size), Color(0.2, 0.17, 0.13, 0.16), true)
	draw_rect(placard, Color("#CBB077"), true)
	draw_rect(placard, Color("#8D7344"), false, 1.0)
	draw_line(placard.position + Vector2(3.0, 4.0), placard.position + Vector2(13.0, 4.0), Color("#6E5831"), 1.0)
	draw_line(placard.position + Vector2(3.0, 7.0), placard.position + Vector2(10.0, 7.0), Color("#6E5831"), 1.0)

	_draw_caption(rug_center)

	if visited:
		var seal_pos := Vector2(frame_r.end.x - 3.0, frame_r.position.y + 5.0)
		draw_circle(seal_pos + Vector2(1.0, 1.5), 11.5, Color(0.15, 0.13, 0.11, 0.22))
		draw_circle(seal_pos, 11.5, Color("#3E6B56"))
		draw_arc(seal_pos, 9.5, 0.0, TAU, 24, Color("#EFE8D8"), 1.3)
		draw_polyline(
			PackedVector2Array([
				seal_pos + Vector2(-4.5, 0.3),
				seal_pos + Vector2(-1.2, 3.8),
				seal_pos + Vector2(5.0, -3.6),
			]),
			Color("#F7F2E7"),
			2.1
		)
	elif view_progress > 0.0:
		var bar_rect := Rect2(-46.0, frame_r.end.y + 8.0, 92.0, 7.0)
		if absf(rug_center.x) >= 40.0:
			bar_rect.position.y = frame_r.end.y + 16.0
		draw_rect(bar_rect.grow(1.5), Color(0.96, 0.94, 0.89, 0.92), true)
		draw_rect(bar_rect, Color("#D6CEBE"), true)
		draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * view_progress, bar_rect.size.y)), Color("#8C3B4A"), true)
		draw_rect(bar_rect.grow(1.5), Color("#8B7E6A"), false, 1.0)
		var timer_text := "%.1fs" % seconds_remaining
		var timer_size := SERIF_ITALIC_FONT.get_string_size(timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(
			SERIF_ITALIC_FONT,
			Vector2(-timer_size.x * 0.5, bar_rect.end.y + 14.0),
			timer_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color("#3A352F")
		)

func _draw_viewing_rug(poly: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for p in poly:
		center += p
	center /= float(poly.size())

	var shadow_poly := PackedVector2Array()
	var inner_poly := PackedVector2Array()
	var core_poly := PackedVector2Array()
	for p in poly:
		shadow_poly.append(p + Vector2(2.0, 2.5))
		var offset := p - center
		inner_poly.append(center + offset * Vector2(0.89, 0.82))
		core_poly.append(center + offset * Vector2(0.80, 0.68))

	if theme_id == "hawaii_rainforest":
		draw_colored_polygon(shadow_poly, Color(0.14, 0.22, 0.13, 0.22))
		draw_colored_polygon(poly, Color("#9C734B") if not visited else Color("#6C8D6B"))
		var hw_outer := poly.duplicate()
		hw_outer.append(poly[0])
		draw_polyline(hw_outer, Color("#5A3E24") if not visited else Color("#386647"), 2.0)
		var hw_inner := inner_poly.duplicate()
		hw_inner.append(inner_poly[0])
		draw_polyline(hw_inner, Color(0.95, 0.88, 0.74, 0.52), 1.2)
		return center

	if theme_id == "north_pole_ice_cave":
		# Frosted expedition snow-and-ice viewing zone with braided polar rope border.
		draw_colored_polygon(shadow_poly, Color(0.18, 0.35, 0.46, 0.16))
		draw_colored_polygon(poly, Color("#C3DFEE") if not visited else Color("#B3DCD3"))
		var np_outer := poly.duplicate()
		np_outer.append(poly[0])
		draw_polyline(np_outer, Color("#56849C") if not visited else Color("#3E6B56"), 1.8)
		var np_inner := inner_poly.duplicate()
		np_inner.append(inner_poly[0])
		draw_polyline(np_inner, Color(0.95, 0.99, 1.0, 0.78), 1.3)
		return center

	if theme_id == "la_modern":
		# Minimalist contemporary floor-tape viewing zone on polished concrete.
		draw_colored_polygon(poly, Color("#D6DCE0") if not visited else Color("#CBD8D3"))
		var tape_outer := poly.duplicate()
		tape_outer.append(poly[0])
		draw_polyline(tape_outer, Color("#343941") if not visited else Color("#3E6B56"), 2.2)
		var tape_inner := inner_poly.duplicate()
		tape_inner.append(inner_poly[0])
		draw_polyline(tape_inner, Color(0.30, 0.34, 0.39, 0.35), 1.0)
		return center

	if theme_id == "ny_natural_history":
		# Olive-sage natural history specimen viewing mat with brass border.
		draw_colored_polygon(shadow_poly, Color(0.24, 0.20, 0.16, 0.15))
		draw_colored_polygon(poly, Color("#5D6C57") if not visited else Color("#4C6653"))
		var ny_outer := poly.duplicate()
		ny_outer.append(poly[0])
		draw_polyline(ny_outer, Color("#3E493A"), 1.6)
		var ny_inner := inner_poly.duplicate()
		ny_inner.append(inner_poly[0])
		draw_polyline(ny_inner, Color("#C9AA68"), 1.4)
		return center

	draw_colored_polygon(shadow_poly, Color(0.24, 0.20, 0.16, 0.15))
	draw_colored_polygon(poly, Color("#7A3F4B") if not visited else Color("#6B4650"))
	var closed_outer := poly.duplicate()
	closed_outer.append(poly[0])
	draw_polyline(closed_outer, Color("#562A34"), 1.6)

	var closed_inner := inner_poly.duplicate()
	closed_inner.append(inner_poly[0])
	draw_polyline(closed_inner, Color("#D8BA7C") if visited else Color("#C59E9A"), 1.3)

	var closed_core := core_poly.duplicate()
	closed_core.append(core_poly[0])
	draw_polyline(closed_core, Color(0.92, 0.85, 0.76, 0.35), 1.0)
	return center

func _draw_velvet_stanchions(rug_center: Vector2) -> void:
	var frame_r := _frame_rect()
	var post_a: Vector2
	var post_b: Vector2
	var sag := Vector2(0.0, 5.5)
	if absf(rug_center.x) < 40.0:
		var y := frame_r.end.y + 8.5 if rug_center.y >= 0.0 else frame_r.position.y - 8.5
		post_a = Vector2(-36.0, y)
		post_b = Vector2(36.0, y)
	elif rug_center.x > 0.0:
		var x := frame_r.end.x + 6.0
		post_a = Vector2(x, -32.0)
		post_b = Vector2(x, 32.0)
		sag = Vector2(3.5, 4.0)
	else:
		var x := frame_r.position.x - 7.0
		post_a = Vector2(x, -32.0)
		post_b = Vector2(x, 32.0)
		sag = Vector2(-3.5, 4.0)

	var rope_pts := PackedVector2Array()
	var steps := 10
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := post_a.lerp(post_b, t) + Vector2(0.0, -5.0) + sag * sin(t * PI)
		rope_pts.append(pt)
	draw_polyline(rope_pts, Color(0.20, 0.16, 0.13, 0.18), 3.0)
	var rope_col := Color("#C86438") if theme_id == "north_pole_ice_cave" else Color("#7D3240")
	draw_polyline(rope_pts, rope_col, 2.2)

	for post in [post_a, post_b]:
		draw_circle(post + Vector2(0.8, 1.2), 3.4, Color(0.20, 0.17, 0.13, 0.22))
		draw_circle(post, 3.2, Color("#B99755"))
		draw_line(post, post + Vector2(0.0, -6.5), Color("#D6B874"), 1.8)
		draw_circle(post + Vector2(0.0, -7.0), 2.0, Color("#E5CA8A"))

func _draw_caption(rug_center: Vector2) -> void:
	var frame_r := _frame_rect()
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	var room_size := font.get_string_size(room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	var title_size := font.get_string_size(artwork_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var pill_w := maxf(room_size.x, title_size.x) + 14.0
	var pill_x := -pill_w * 0.5
	# Shift side-wall captions slightly away from outer boundary walls.
	if rug_center.x > 40.0:
		pill_x = maxf(pill_x, frame_r.position.x - 4.0)
	elif rug_center.x < -40.0:
		pill_x = minf(pill_x, frame_r.end.x + 4.0 - pill_w)
	var pill_rect := Rect2(pill_x, frame_r.position.y - 31.0, pill_w, 25.0)
	var center_x := pill_rect.get_center().x
	draw_rect(pill_rect, Color(0.96, 0.94, 0.89, 0.88), true)
	draw_rect(pill_rect, Color(0.68, 0.62, 0.53, 0.45), false, 1.0)
	draw_string(
		font,
		Vector2(center_x - room_size.x * 0.5, pill_rect.position.y + 10.0),
		room_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color("#726A5C")
	)
	draw_string(
		font,
		Vector2(center_x - title_size.x * 0.5, pill_rect.position.y + 21.0),
		artwork_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color("#2A2C34")
	)
