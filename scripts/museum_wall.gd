@tool
class_name MuseumWall
extends StaticBody2D

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const DESK_TEXTURE := preload("res://assets/scene/props/registration_desk.png")
const KIOSK_TEXTURE := preload("res://assets/scene/props/info_kiosk.png")
const COLUMN_TEXTURE := preload("res://assets/scene/props/column.png")

@export var wall_size := Vector2(200, 30):
	set(value):
		wall_size = value
		_update_static_z_index()
		queue_redraw()
		_update_collision()
@export_enum("wall", "registration_desk", "information_kiosk", "column") var structure_type := "wall":
	set(value):
		structure_type = value
		queue_redraw()
@export var structure_label := "":
	set(value):
		structure_label = value
		queue_redraw()
@export_range(0.0, 200.0, 1.0) var visual_height := 44.0:
	set(value):
		visual_height = maxf(value, 0.0)
		queue_redraw()

var theme_id := "louvre"

func _ready() -> void:
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_update_static_z_index()
	_update_collision()
	queue_redraw()

func _update_static_z_index() -> void:
	# All world objects share the same depth scale. The footprint's bottom edge
	# is the wall or structure's contact point with the floor.
	z_index = int(round(global_position.y + wall_size.y * 0.5))

func _update_collision() -> void:
	if not is_inside_tree():
		return
	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision == null:
		collision = CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		add_child(collision)
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	collision.shape = shape

func world_rect() -> Rect2:
	return Rect2(global_position - wall_size * 0.5, wall_size)

func _draw() -> void:
	var rect := Rect2(-wall_size * 0.5, wall_size)
	match structure_type:
		"registration_desk":
			_draw_prop_with_shadow(DESK_TEXTURE, wall_size.x * 1.06, rect.end.y + 2.0, Vector2(wall_size.x * 0.52, 13.0))
			if structure_label != "":
				_draw_centered_label_at(structure_label, Vector2(0, 6), Color("#F7F2E8"), 10)
		"information_kiosk":
			_draw_prop_with_shadow(KIOSK_TEXTURE, wall_size.x * 1.06, rect.end.y + 2.0, Vector2(wall_size.x * 0.48, 13.0))
			if structure_label != "":
				_draw_centered_label_at(structure_label, Vector2(0, -16), Color("#F7F2E8"), 14)
		"column":
			if theme_id == "north_pole_ice_cave":
				_draw_ice_stalagmite(rect)
			else:
				_draw_prop_with_shadow(COLUMN_TEXTURE, wall_size.x * 1.05, rect.end.y + 3.0, Vector2(wall_size.x * 0.50, 17.0))
		_:
			_draw_gallery_wall(rect, visual_height)

func _draw_ice_stalagmite(rect: Rect2) -> void:
	var base_y := rect.end.y + 2.0
	var hw := wall_size.x * 0.48
	var h := wall_size.x * 1.52
	# Cool glacier contact shadow.
	draw_set_transform(Vector2(2.0, base_y - 2.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, hw * 1.08, Color(0.18, 0.36, 0.48, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var apex := Vector2(-2.0, base_y - h)
	var p_left := Vector2(-hw * 0.92, base_y - 5.0)
	var p_mid_l := Vector2(-hw * 0.22, base_y + 2.0)
	var p_mid_r := Vector2(hw * 0.36, base_y + 1.0)
	var p_right := Vector2(hw * 0.90, base_y - 6.0)
	var ridge_top := Vector2(hw * 0.14, base_y - h * 0.72)

	# Three faceted translucent gouache glacier planes.
	draw_colored_polygon(PackedVector2Array([p_left, Vector2(-hw * 0.62, base_y - h * 0.58), apex, p_mid_l]), Color("#A7CFE3"))
	draw_colored_polygon(PackedVector2Array([p_mid_l, apex, ridge_top, p_mid_r]), Color("#D7EEF9"))
	draw_colored_polygon(PackedVector2Array([p_mid_r, ridge_top, apex, Vector2(hw * 0.58, base_y - h * 0.52), p_right]), Color("#EFFAFE"))

	# Small secondary crystal spur on the lower right.
	var spur_apex := Vector2(hw * 0.74, base_y - h * 0.44)
	draw_colored_polygon(PackedVector2Array([Vector2(hw * 0.22, base_y), spur_apex, p_right]), Color("#C6E4F3"))

	# Crisp crystalline ridge highlights & glacier outline.
	draw_line(apex, p_mid_l, Color(0.98, 1.0, 1.0, 0.85), 1.6)
	draw_line(ridge_top, p_mid_r, Color(0.96, 0.99, 1.0, 0.70), 1.3)
	var outline := PackedVector2Array([p_left, Vector2(-hw * 0.62, base_y - h * 0.58), apex, Vector2(hw * 0.58, base_y - h * 0.52), spur_apex, p_right, p_mid_r, p_mid_l, p_left])
	draw_polyline(outline, Color("#6A97B0"), 1.5)

func _draw_prop_with_shadow(tex: Texture2D, target_width: float, bottom_y: float, shadow_radii: Vector2) -> void:
	draw_set_transform(Vector2(0.0, bottom_y - 3.0), 0.0, Vector2(1.0, shadow_radii.y / maxf(shadow_radii.x, 1.0)))
	draw_circle(Vector2.ZERO, shadow_radii.x, Color(0.26, 0.22, 0.17, 0.17))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex == null:
		return
	var aspect := float(tex.get_height()) / maxf(float(tex.get_width()), 1.0)
	var draw_size := Vector2(target_width, target_width * aspect)
	var dest := Rect2(Vector2(-draw_size.x * 0.5, bottom_y - draw_size.y), draw_size)
	draw_texture_rect(tex, dest, false)

func _draw_gallery_wall(rect: Rect2, height: float) -> void:
	# Soft floor shadow along the south baseboard.
	draw_rect(Rect2(rect.position.x + 2.0, rect.end.y, rect.size.x, 6.0), Color(0.26, 0.23, 0.18, 0.12), true)

	if height <= 0.0:
		draw_rect(rect, Color("#EAE3D5"), true)
		draw_rect(rect, Color("#9B9283"), false, 1.5)
		return

	var raised_rect := Rect2(rect.position - Vector2(0.0, height), rect.size)
	var front_rect := Rect2(Vector2(rect.position.x, raised_rect.end.y), Vector2(rect.size.x, height))

	if theme_id == "north_pole_ice_cave":
		# Sculpted glacial ice-cavern wall with faceted cyan ice front, hanging icicles, and snow crest.
		draw_rect(Rect2(rect.position.x + 2.0, rect.end.y, rect.size.x, 7.0), Color(0.18, 0.36, 0.48, 0.18), true)
		draw_rect(front_rect, Color("#A4CCE0"), true)
		var ice_base_h := minf(height * 0.32, 14.0)
		draw_rect(Rect2(Vector2(front_rect.position.x, front_rect.end.y - ice_base_h), Vector2(front_rect.size.x, ice_base_h)), Color("#78A6BE"), true)
		# Diagonal crystal facet highlights along the ice cliff face.
		var fx := front_rect.position.x + 24.0
		while fx < front_rect.end.x - 28.0:
			draw_colored_polygon(PackedVector2Array([
				Vector2(fx, front_rect.position.y),
				Vector2(fx + 16.0, front_rect.position.y),
				Vector2(fx + 6.0, front_rect.end.y),
				Vector2(fx - 8.0, front_rect.end.y),
			]), Color(0.92, 0.98, 1.0, 0.26))
			fx += 78.0
		# Frosted snow overhang & small icicle teeth along the top edge of the front face.
		var snow_lip_h := minf(5.5, height * 0.22)
		draw_rect(Rect2(front_rect.position, Vector2(front_rect.size.x, snow_lip_h)), Color("#F2FAFE"), true)
		var ix := front_rect.position.x + 12.0
		var tooth_idx := 0
		while ix < front_rect.end.x - 10.0:
			var tooth_len := 7.0 + float((tooth_idx * 5) % 9)
			draw_colored_polygon(PackedVector2Array([
				Vector2(ix - 3.5, front_rect.position.y + snow_lip_h),
				Vector2(ix + 3.5, front_rect.position.y + snow_lip_h),
				Vector2(ix, minf(front_rect.position.y + snow_lip_h + tooth_len, front_rect.end.y - 2.0)),
			]), Color("#EFF9FE"))
			ix += 26.0
			tooth_idx += 1
		draw_line(Vector2(front_rect.position.x, front_rect.end.y), front_rect.end, Color("#57849C"), 2.0)
		draw_line(front_rect.position, Vector2(front_rect.position.x, front_rect.end.y), Color("#6D9AB2"), 1.2)
		draw_line(Vector2(front_rect.end.x, front_rect.position.y), front_rect.end, Color("#6D9AB2"), 1.2)

		draw_rect(raised_rect, Color("#E3F3FA"), true)
		draw_rect(raised_rect, Color("#739EB5"), false, 1.6)
		if raised_rect.size.x > 14.0 and raised_rect.size.y > 14.0:
			draw_rect(raised_rect.grow(-4.5), Color("#F4FCFF"), true)
			draw_rect(raised_rect.grow(-4.5), Color("#B4D6E7"), false, 1.1)
		return

	if theme_id == "la_modern":
		# Crisp gallery-white contemporary walls with a dark charcoal shadow-gap baseboard.
		draw_rect(front_rect, Color("#ECEFED"), true)
		var gap_h := minf(5.0, height * 0.2)
		draw_rect(Rect2(Vector2(front_rect.position.x, front_rect.end.y - gap_h), Vector2(front_rect.size.x, gap_h)), Color("#363B42"), true)
		draw_line(front_rect.position, Vector2(front_rect.position.x, front_rect.end.y), Color("#B8BFC6"), 1.2)
		draw_line(Vector2(front_rect.end.x, front_rect.position.y), front_rect.end, Color("#B8BFC6"), 1.2)
		draw_rect(raised_rect, Color("#F9F9F7"), true)
		draw_rect(raised_rect, Color("#AEB6BE"), false, 1.4)
		return

	if theme_id == "ny_natural_history":
		# Classic Natural History walls with warm plaster top and dark walnut wainscoting.
		draw_rect(front_rect, Color("#E0D6C3"), true)
		var dado_h := minf(height * 0.58, 26.0)
		var dado_rect := Rect2(Vector2(front_rect.position.x, front_rect.end.y - dado_h), Vector2(front_rect.size.x, dado_h))
		draw_rect(dado_rect, Color("#6D4D35"), true)
		draw_line(dado_rect.position, Vector2(dado_rect.end.x, dado_rect.position.y), Color("#B69758"), 1.5)
		draw_line(Vector2(front_rect.position.x, front_rect.end.y), front_rect.end, Color("#3E2A1C"), 2.2)
		draw_line(front_rect.position, Vector2(front_rect.position.x, front_rect.end.y), Color("#7D634A"), 1.2)
		draw_line(Vector2(front_rect.end.x, front_rect.position.y), front_rect.end, Color("#7D634A"), 1.2)
		draw_rect(raised_rect, Color("#E7DEC9"), true)
		draw_rect(raised_rect, Color("#7B6046"), false, 1.6)
		if raised_rect.size.x > 14.0 and raised_rect.size.y > 14.0:
			draw_rect(raised_rect.grow(-4.5), Color("#F3ECDC"), true)
			draw_rect(raised_rect.grow(-4.5), Color("#B59D79"), false, 1.1)
		return

	# Front gallery plaster face (muted pale sage-stone) with cornice and limestone baseboard.
	draw_rect(front_rect, Color("#CBD1C3"), true)
	var cornice_h := minf(5.0, height * 0.2)
	var base_h := minf(7.0, height * 0.25)
	draw_rect(Rect2(front_rect.position, Vector2(front_rect.size.x, cornice_h)), Color("#DED8CA"), true)
	draw_rect(
		Rect2(Vector2(front_rect.position.x, front_rect.end.y - base_h), Vector2(front_rect.size.x, base_h)),
		Color("#B4ABA0"),
		true
	)
	draw_line(
		Vector2(front_rect.position.x, front_rect.end.y - base_h),
		Vector2(front_rect.end.x, front_rect.end.y - base_h),
		Color("#968D80"),
		1.0
	)
	draw_line(
		Vector2(front_rect.position.x, front_rect.end.y),
		front_rect.end,
		Color("#7D7568"),
		2.0
	)
	draw_line(front_rect.position, Vector2(front_rect.position.x, front_rect.end.y), Color("#9B9283"), 1.2)
	draw_line(Vector2(front_rect.end.x, front_rect.position.y), front_rect.end, Color("#9B9283"), 1.2)

	# Architectural wall cap with double-line plan moulding (matches the editorial floor-plan look).
	draw_rect(raised_rect, Color("#ECE5D8"), true)
	draw_rect(raised_rect, Color("#968D7F"), false, 1.6)
	if raised_rect.size.x > 14.0 and raised_rect.size.y > 14.0:
		draw_rect(raised_rect.grow(-4.5), Color("#F7F3EA"), true)
		draw_rect(raised_rect.grow(-4.5), Color("#C7BEB0"), false, 1.1)

func _draw_centered_label_at(
	text: String,
	center: Vector2,
	color: Color,
	font_size := 12
) -> void:
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(
		font,
		center + Vector2(-text_size.x * 0.5, text_size.y * 0.3),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)
