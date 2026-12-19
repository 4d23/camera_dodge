@tool
class_name MuseumLocationMarker
extends Node2D

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const STAIRS_UP_TEXTURE := preload("res://assets/scene/props/stairs_up.png")
const STAIRS_DOWN_TEXTURE := preload("res://assets/scene/props/stairwell.png")
const ENTRANCE_COLOR := Color("#5B7D8C")
const EXIT_COLOR := Color("#3F6E57")
const EXIT_LOCKED_COLOR := Color("#8A444F")
const STAIRS_COLOR := Color("#8B6E4E")

@export_enum("Entrance", "Exit", "Stairs") var marker_type := "Stairs":
	set(value):
		marker_type = value
		queue_redraw()
@export_enum("Auto", "Up", "Down") var stair_direction := "Auto":
	set(value):
		stair_direction = value
		queue_redraw()

var theme_id := "louvre"
var exit_locked := false

func set_exit_locked(locked: bool) -> void:
	if exit_locked == locked:
		return
	exit_locked = locked
	queue_redraw()

func _ready() -> void:
	z_as_relative = false
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func marker_color() -> Color:
	match marker_type:
		"Entrance":
			return ENTRANCE_COLOR
		"Exit":
			return EXIT_LOCKED_COLOR if exit_locked else EXIT_COLOR
		_:
			return STAIRS_COLOR

func _draw() -> void:
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	match marker_type:
		"Entrance":
			_draw_pyramid_entrance(font)
		"Exit":
			_draw_gallery_exit(font)
		"Stairs":
			_draw_marble_stairs(font)

func _draw_pyramid_entrance(font: Font) -> void:
	# Crystalline Louvre glass-pyramid skylight motif pointing into the museum (+X).
	var p_top := Vector2(-32.0, -48.0)
	var p_bottom := Vector2(-32.0, 48.0)
	var p_apex := Vector2(36.0, 0.0)
	var shadow := PackedVector2Array([p_top + Vector2(2, 3), p_apex + Vector2(2, 3), p_bottom + Vector2(2, 3)])
	draw_colored_polygon(shadow, Color(0.28, 0.25, 0.20, 0.14))

	# Faceted pale-aqua glass panels.
	var p_center := Vector2(-10.0, 0.0)
	draw_colored_polygon(PackedVector2Array([p_top, p_apex, p_center]), Color("#D7E4E6"))
	draw_colored_polygon(PackedVector2Array([p_center, p_apex, p_bottom]), Color("#C3D5D8"))
	draw_colored_polygon(PackedVector2Array([p_top, p_center, p_bottom]), Color("#E4EEF0"))

	# Delicate steel lattice grid inside the triangle.
	var lattice_color := Color(0.35, 0.45, 0.49, 0.65)
	for frac in [0.25, 0.5, 0.75]:
		var a := p_top.lerp(p_apex, frac)
		var b := p_bottom.lerp(p_apex, frac)
		draw_line(a, b, lattice_color, 1.0)
		var c := p_top.lerp(p_bottom, frac)
		draw_line(c, p_apex.lerp(p_top, 1.0 - frac), Color(0.35, 0.45, 0.49, 0.38), 0.9)
		draw_line(c, p_apex.lerp(p_bottom, frac), Color(0.35, 0.45, 0.49, 0.38), 0.9)
	draw_line(p_center, p_apex, lattice_color, 1.2)
	draw_polyline(PackedVector2Array([p_top, p_apex, p_bottom, p_top]), Color("#63777E"), 1.8)

	# Caption shifted slightly inward so it never clips into the west wall.
	var label := "PYRAMID ENTRANCE"
	if theme_id == "la_modern":
		label = "COURTYARD ENTRANCE"
	elif theme_id == "ny_natural_history":
		label = "ROTUNDA ENTRANCE"
	elif theme_id == "north_pole_ice_cave":
		label = "ICE CAVE AIRLOCK"
	elif theme_id == "hawaii_rainforest":
		label = "BANYAN TRAILHEAD"
	var lsize := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var pill := Rect2(Vector2(-34.0, -70.0), Vector2(lsize.x + 12.0, 17.0))
	draw_rect(pill, Color(0.96, 0.94, 0.89, 0.86), true)
	draw_rect(pill, Color(0.62, 0.60, 0.53, 0.45), false, 1.0)
	draw_string(font, pill.position + Vector2(6.0, 12.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#2E383D"))

func _draw_gallery_exit(font: Font) -> void:
	# Limestone threshold mat + classic green Louvre exit plaque.
	var mat := Rect2(-34.0, -52.0, 68.0, 104.0)
	draw_rect(Rect2(mat.position + Vector2(2, 2.5), mat.size), Color(0.24, 0.21, 0.17, 0.14), true)
	if theme_id == "hawaii_rainforest":
		draw_rect(mat, Color("#A4794E"), true)
		draw_rect(mat, Color("#5A3E24"), false, 1.6)
		draw_rect(mat.grow(-5.0), Color("#C69B6C"), false, 1.0)
	else:
		draw_rect(mat, Color("#D4E8F2") if theme_id == "north_pole_ice_cave" else Color("#E3DDD0"), true)
		draw_rect(mat, Color("#6D97AE") if theme_id == "north_pole_ice_cave" else Color("#9E9585"), false, 1.5)
		draw_rect(mat.grow(-5.0), Color("#B4D4E4") if theme_id == "north_pole_ice_cave" else Color("#CFC7B6"), false, 1.0)
	# Brass threshold bar along the east edge.
	draw_rect(Rect2(mat.end.x - 5.0, mat.position.y + 4.0, 3.0, mat.size.y - 8.0), Color("#B89858"), true)

	# Museum-green (or locked burgundy) exit sign plaque centered on the threshold.
	var sign_rect := Rect2(-31.0, -16.0, 60.0, 32.0)
	draw_rect(Rect2(sign_rect.position + Vector2(1.5, 2.0), sign_rect.size), Color(0.18, 0.16, 0.13, 0.2), true)
	draw_rect(sign_rect, Color("#6E3A44") if exit_locked else Color("#3E6B56"), true)
	draw_rect(sign_rect.grow(-2.0), Color("#D8B98E") if exit_locked else Color("#EAE4D6"), false, 1.1)

	var text := "LOCKED" if exit_locked else "EXIT →"
	var font_sz := 9 if exit_locked else 11
	var tsize := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
	draw_string(
		font,
		Vector2(-tsize.x * 0.5 - 1.0, 3.5 if exit_locked else 4.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_sz,
		Color("#F7EFE2") if exit_locked else Color("#F6F2E8")
	)
	if exit_locked:
		var cap := "SEE ALL ART"
		var csize := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		var pill := Rect2(Vector2(-csize.x * 0.5 - 6.0, -72.0), Vector2(csize.x + 12.0, 16.0))
		draw_rect(pill, Color(0.96, 0.93, 0.89, 0.90), true)
		draw_rect(pill, Color(0.56, 0.30, 0.35, 0.55), false, 1.0)
		draw_string(font, pill.position + Vector2(6.0, 11.5), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#6E2D3A"))

func is_stairs_going_up() -> bool:
	if stair_direction == "Up":
		return true
	if stair_direction == "Down":
		return false
	var cursor := get_parent()
	while cursor != null:
		if "floor_number" in cursor:
			return int(cursor.get("floor_number")) == 0
		cursor = cursor.get_parent()
	return true

func _draw_marble_stairs(font: Font) -> void:
	var going_up := is_stairs_going_up()
	var dest: Rect2
	if going_up:
		var w := 152.0
		var h := w * float(STAIRS_UP_TEXTURE.get_height()) / float(STAIRS_UP_TEXTURE.get_width())
		# Offset slightly right/up so the floor-level bottom steps sit inside the interaction zone.
		dest = Rect2(Vector2(-64.0, -h * 0.56), Vector2(w, h))
		draw_rect(
			Rect2(Vector2(dest.position.x + 3.0, dest.end.y - 3.0), Vector2(dest.size.x - 4.0, 7.0)),
			Color(0.24, 0.20, 0.16, 0.17),
			true
		)
		draw_texture_rect(STAIRS_UP_TEXTURE, dest, false)
	else:
		var w := 136.0
		var h := w * float(STAIRS_DOWN_TEXTURE.get_height()) / float(STAIRS_DOWN_TEXTURE.get_width())
		dest = Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
		var shadow_poly := PackedVector2Array([
			dest.position + Vector2(10.0, 4.0),
			Vector2(dest.end.x - 6.0, dest.position.y + 4.0),
			dest.end + Vector2(1.5, 3.0),
			Vector2(dest.position.x + 2.0, dest.end.y + 3.0),
		])
		draw_colored_polygon(shadow_poly, Color(0.24, 0.20, 0.16, 0.16))
		draw_texture_rect(STAIRS_DOWN_TEXTURE, dest, false)

	var label := "STAIRS UP ↑" if going_up else "STAIRS DOWN ↓"
	var lsize := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var pill_center_x := dest.get_center().x
	var pill := Rect2(Vector2(pill_center_x - lsize.x * 0.5 - 7.0, dest.end.y + 5.0), Vector2(lsize.x + 14.0, 16.0))
	draw_rect(pill, Color(0.96, 0.94, 0.89, 0.88), true)
	draw_rect(pill, Color(0.64, 0.58, 0.49, 0.5), false, 1.0)
	draw_string(font, pill.position + Vector2(7.0, 11.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#3B352D"))
