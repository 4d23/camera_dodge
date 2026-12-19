class_name MuseumMinimap
extends Control

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const WORLD_SIZE := Vector2(2400, 1800)
const CARD_BG := Color(0.965, 0.949, 0.914, 0.92)
const CARD_BORDER := Color("#BEB5A5")
const PLAN_BG := Color(0.945, 0.925, 0.882, 0.96)
const WALL_INK := Color("#333840")
const REGISTRATION_COLOR := Color("#8E6842")
const KIOSK_COLOR := Color("#5B6770")
const SHOP_WATER_COLOR := Color("#5B8089")
const SHOP_CREAM_COLOR := Color("#C97C84")

var player: CharacterBody2D
var level: MuseumLevel
var floor_number := 0
var world_size := WORLD_SIZE

var _cached_walls: Array[Dictionary] = []
var _cached_artworks: Array[MuseumArtwork] = []
var _cached_markers: Array[MuseumLocationMarker] = []
var _last_player_pos := Vector2.INF
var _last_visited_mask := -1

func configure(player_node: CharacterBody2D, level_node: MuseumLevel, floor: int) -> void:
	player = player_node
	set_level(level_node, floor)

func set_level(level_node: MuseumLevel, floor: int) -> void:
	level = level_node
	floor_number = floor
	world_size = level.get_world_size() if (level != null and level.has_method("get_world_size")) else WORLD_SIZE
	_rebuild_level_cache()
	_last_player_pos = Vector2.INF
	_last_visited_mask = -1
	queue_redraw()

func _rebuild_level_cache() -> void:
	_cached_walls.clear()
	_cached_artworks.clear()
	_cached_markers.clear()
	if level == null:
		return
	var walls_root := level.get_node_or_null("Walls")
	if walls_root != null:
		for wall in walls_root.get_children():
			var raw_stype: Variant = wall.get("structure_type")
			_cached_walls.append({
				"rect": wall.world_rect(),
				"type": String(raw_stype) if raw_stype != null else "",
			})
	_cached_artworks = level.artwork_nodes()
	for marker_path in ["Markers/Stairs", "Markers/Entrance", "Markers/Exit"]:
		var marker := level.get_node_or_null(marker_path) as MuseumLocationMarker
		if marker != null:
			_cached_markers.append(marker)

func _visited_bitmask() -> int:
	var mask := 0
	for i in _cached_artworks.size():
		var art := _cached_artworks[i]
		if is_instance_valid(art) and art.visited:
			mask |= (1 << i)
	return mask

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or player == null or level == null:
		return
	var mask := _visited_bitmask()
	if player.global_position.distance_squared_to(_last_player_pos) > 0.25 or mask != _last_visited_mask:
		queue_redraw()

func _draw() -> void:
	if player == null or level == null:
		return
	_last_player_pos = player.global_position
	_last_visited_mask = _visited_bitmask()

	var card_rect := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(card_rect.position + Vector2(2, 3), card_rect.size), Color(0.18, 0.16, 0.13, 0.10), true)
	draw_rect(card_rect, CARD_BG, true)
	draw_rect(card_rect, CARD_BORDER, false, 1.2)

	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	var plan_title := "TRAIL MAP · MĀNOA" if (level != null and level.plan_style == "hawaii_rainforest_trail") else ("FLOOR PLAN · L%d" % floor_number)
	draw_string(
		font,
		Vector2(10.0, 15.0),
		plan_title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		9,
		Color("#6B6356")
	)

	var available_rect := Rect2(Vector2(10.0, 21.0), size - Vector2(20.0, 29.0))
	var scale_factor := minf(
		available_rect.size.x / world_size.x,
		available_rect.size.y / world_size.y
	)
	var map_size := world_size * scale_factor
	var map_rect := Rect2(available_rect.position + (available_rect.size - map_size) * 0.5, map_size)
	draw_rect(map_rect, PLAN_BG, true)

	var viewport_size := get_viewport_rect().size
	var half_view := viewport_size * 0.5
	var camera_center := Vector2(
		clampf(player.global_position.x, half_view.x, maxf(world_size.x - half_view.x, half_view.x)),
		clampf(player.global_position.y, half_view.y, maxf(world_size.y - half_view.y, half_view.y))
	)
	var visible_world_rect := Rect2(camera_center - half_view, viewport_size)
	var visible_map_rect := Rect2(
		map_rect.position + visible_world_rect.position * scale_factor,
		visible_world_rect.size * scale_factor
	)
	draw_rect(visible_map_rect, Color(0.36, 0.49, 0.57, 0.10), true)
	draw_rect(visible_map_rect, Color(0.36, 0.49, 0.57, 0.55), false, 1.1)

	for item in _cached_walls:
		var wrect: Rect2 = item.rect
		var map_wall := Rect2(map_rect.position + wrect.position * scale_factor, wrect.size * scale_factor)
		match String(item.type):
			"column":
				draw_circle(map_wall.get_center(), maxf(map_wall.size.x * 0.48, 2.2), WALL_INK)
			"registration_desk":
				draw_rect(map_wall, REGISTRATION_COLOR, true)
			"information_kiosk":
				draw_rect(map_wall, KIOSK_COLOR, true)
			"water_shop":
				draw_circle(map_wall.get_center(), 3.0, SHOP_WATER_COLOR)
			"ice_cream_shop":
				draw_circle(map_wall.get_center(), 3.0, SHOP_CREAM_COLOR)
			_:
				var slim := Rect2(
					map_wall.position,
					Vector2(maxf(map_wall.size.x, 1.8), maxf(map_wall.size.y, 1.8))
				)
				draw_rect(slim, WALL_INK, true)

	for artwork in _cached_artworks:
		if not is_instance_valid(artwork):
			continue
		var point := map_rect.position + artwork.global_position * scale_factor
		var outer := Color("#3E6B56") if artwork.visited else Color("#7A3F4B")
		var inner := Color("#E8DFC8") if artwork.visited else Color("#D6B56F")
		draw_rect(Rect2(point - Vector2(3.2, 4.0), Vector2(6.4, 8.0)), outer, true)
		draw_rect(Rect2(point - Vector2(1.8, 2.6), Vector2(3.6, 5.2)), inner, true)

	for marker in _cached_markers:
		if is_instance_valid(marker) and marker.visible:
			var point := map_rect.position + marker.global_position * scale_factor
			draw_circle(point, 3.6, Color("#F6F2E9"))
			draw_circle(point, 2.6, marker.marker_color())

	var player_point := map_rect.position + player.global_position * scale_factor
	draw_circle(player_point, 4.0, Color("#7D2438"))
	draw_circle(player_point, 2.4, Color("#DFAF49"))
	draw_rect(map_rect, Color(0.55, 0.50, 0.43, 0.38), false, 1.0)
