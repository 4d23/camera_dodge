extends Node2D

const UI_THEME := preload("res://scripts/ui_theme.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TOURIST_SCRIPT := preload("res://scripts/tourist.gd")
const IMPACT_BURST_SCRIPT := preload("res://scripts/impact_burst.gd")
const SANITY_VIGNETTE_SCRIPT := preload("res://scripts/sanity_vignette.gd")
const HAIRLINE_BAR_SCRIPT := preload("res://scripts/hairline_bar.gd")
const LOCATION_MARKER_SCRIPT := preload("res://scripts/location_marker.gd")
const ARTWORK_SCRIPT := preload("res://scripts/artwork.gd")
const CELEBRATION_SCRAPBOOK_SCRIPT := preload("res://scripts/celebration_scrapbook.gd")
const STAGE_CATALOG := preload("res://scripts/stage_catalog.gd")

const PLAYER_FRONT_TEXTURE := preload("res://assets/player/player_front.png")
const BROCHURE_TEXTURE := preload("res://assets/scene_reference/museum-trifold-brochure-template-design.png")
const MENU_SCENE_PATH := "res://menu.tscn"
const GAME_PARAMS_PATH := "res://config/game_params.json"

const WORLD_SIZE := Vector2(2400, 1800)
const MOVEMENT_AREA := Rect2(80, 110, 2240, 1580)
const STAIRS_INTERACTION_RADIUS := 55.0
const STAIRS_INTERACTION_RADIUS_SQ := STAIRS_INTERACTION_RADIUS * STAIRS_INTERACTION_RADIUS
const EXIT_INTERACTION_RADIUS := 60.0
const EXIT_INTERACTION_RADIUS_SQ := EXIT_INTERACTION_RADIUS * EXIT_INTERACTION_RADIUS
const MAP_PICKUP_MARGIN := 55.0
const WALL_SPAWN_PADDING := 20.0
const STAIR_COOLDOWN_DURATION := 1.5
const FLOOR_CHANGE_OFFSET := Vector2(0, 75)

const HEADLINER_EXHIBITS := {
	"VENUS DE MILO": 1.45,
	"MONA LISA": 1.65,
	"WINGED VICTORY": 1.45,
	"BALLOON HOUND (TANGERINE)": 1.55,
	"INFINITY MIRROR LANTERNS": 1.50,
	"GREAT BLUE WHALE": 1.50,
	"TYRANNOSAURUS REX": 1.60,
	"PERMAFROST WOOLLY MAMMOTH": 1.55,
	"FROZEN ALIEN SPECIMEN": 1.50,
	"ROPE BRIDGE RAVINE": 1.50,
	"MANOA TWIN FALLS": 1.60,
}

const REQUIRED_CONFIG_KEYS := {
	"player": [
		"speed",
		"acceleration",
		"deceleration",
		"controller_deadzone",
		"invulnerability_duration",
		"dash_speed",
		"dash_duration",
		"dash_cooldown",
		"dash_trail_sample_interval",
		"dash_trail_fade_duration",
		"energy_maximum",
		"energy_recovery_per_second",
		"dash_energy_cost",
	],
	"sanity": [
		"maximum",
		"minimum",
		"photo_loss",
		"recovery_per_second",
		"impaired_threshold",
		"impaired_speed_multiplier",
		"reverse_controls",
	],
	"artwork": ["view_duration"],
	"feedback": [
		"camera_shake_strength",
		"camera_shake_duration",
		"flash_opacity",
		"flash_fade_per_second",
		"damage_tint_opacity",
		"damage_tint_fade_per_second",
		"impact_particle_count",
	],
	"shop": [
		"starting_coins",
		"water_price",
		"water_energy_restore",
		"water_purchase_duration",
		"ice_cream_price",
		"ice_cream_sanity_restore",
		"ice_cream_purchase_duration",
	],
	"crowd": [
		"tourists_per_100k_pixels",
		"artwork_density_bias",
		"minimum_spacing",
		"start_exclusion_radius",
		"artwork_exclusion_radius",
		"exit_exclusion_radius",
		"type_weights",
	],
	"tourist": [
		"view_radius",
		"fov_degrees",
		"speed_min",
		"speed_max",
		"separation_radius",
		"separation_strength",
		"artwork_aim_bias",
		"aim_jitter_degrees",
		"aim_retarget_min",
		"aim_retarget_max",
		"destination_arrival_radius",
		"pathfinding_cell_size",
		"pathfinding_clearance",
		"travel_photo_min",
		"travel_photo_max",
		"aim_duration",
		"flash_duration",
		"cooldown_min",
		"cooldown_max",
		"exposure_duration",
		"exposure_decay_per_second",
	],
}

# --- World & Stage State ---
var view_size: Vector2
var world_size := WORLD_SIZE
var movement_area := MOVEMENT_AREA
var start_position := Vector2.ZERO
var crowd_safe_position := Vector2.ZERO
var exit_position := Vector2.ZERO
var exit_floor := 0
var exit_marker_node: MuseumLocationMarker
var stairs_position := Vector2.ZERO
var active_stage: Dictionary = {}
var allowed_floors: Array[int] = [0, 1]
var newly_unlocked_stage: Dictionary = {}
var attractions: Array[Dictionary] = []
var game_params: Dictionary = {}
var current_floor := 0
var stair_cooldown := 0.0

# --- Gameplay Parameters ---
var crowd_count: int
var artwork_density_bias: float
var minimum_crowd_spacing: float
var start_exclusion_radius: float
var attraction_exclusion_radius: float
var exit_exclusion_radius: float
var artwork_view_duration: float
var sanity_maximum: float
var sanity_minimum: float
var sanity_photo_loss: float
var sanity_recovery_per_second: float
var sanity_impaired_threshold: float
var sanity_impaired_speed_multiplier: float
var sanity_reverse_controls: bool

# --- Entities & Progress ---
var player: CharacterBody2D
var player_camera: Camera2D
var crowd_nodes: Array[Node] = []
var tourist_navigation: AStarGrid2D
var exposures := 0
var sanity: float
var game_over := false
var stage_failed := false
var visited_attractions: Array[bool] = []
var artwork_view_progress: Array[float] = []
var has_map := false
var coins := 0
var shop_purchase_progress := 0.0
var shop_purchase_available := true
var active_shop := ""
var water_shop: Node2D
var ice_cream_shop: Node2D
var art_snapshots: Array[Dictionary] = []
var photobomb_snapshots: Array[Dictionary] = []
var funny_pose_bag: Array[int] = []

# --- UI Nodes ---
var ui_layer: CanvasLayer
var hud_card: Panel
var menu_button: Button
var status_label: Label
var sanity_label: Label
var sanity_bar: Range
var energy_bar: Range
var energy_value_label: Label
var coin_label: Label
var coin_icon: Label
var art_label: Label
var floor_label: Label
var minimap: MuseumMinimap
var shop_card: Panel
var shop_prompt: Label
var water_progress_bar: Range
var camera_exposure_bar: Range
var camera_warning_label: Label
var camera_warning_card: Panel
var flash_overlay: ColorRect
var damage_tint_overlay: ColorRect
var sanity_vignette: Control
var sanity_feedback_label: Label
var sanity_feedback_tween: Tween
var collectible_popup: PanelContainer
var collectible_texture: TextureRect
var collectible_name: Label
var collectible_tween: Tween
var celebration_page_root: Control
var celebration_lightbox: Control
var art_photo_cards: Array[Control] = []
var photobomb_photo_cards: Array[Control] = []

var camera_shake_timer := 0.0
var camera_shake_duration := 0.0
var effects_rng := RandomNumberGenerator.new()

# --- Cached Floor & HUD Dirty-Tracking Fields ---
var _active_level: MuseumLevel
var _floor_padded_walls: Array[Rect2] = []
var _floor_attractions: Array[Dictionary] = []
var _floor_attraction_indices: Array[int] = []
var _floor_attraction_nav_cells: Array[Vector2i] = []
var _floor_amenities: Array[Vector2] = []
var _floor_map_pickups: Array[Dictionary] = []
var _floor_creek_hazards: Array[Dictionary] = []
var _corridor_path_cache: Dictionary = {}

var _flash_fade_rate := 5.5
var _damage_tint_fade_rate := 1.25
var _shake_strength := 14.0

var _shown_energy_int := -1
var _shown_max_energy_int := -1
var _shown_coins := -1
var _shown_sanity_int := -9999
var _shown_sanity_impaired := false
var _sanity_ui_initialized := false
var _warning_font_mode := 0 # 0: unset, 1: cooling, 2: active

func _ready() -> void:
	effects_rng.randomize()
	view_size = get_viewport_rect().size
	if not _load_game_params():
		return
	_load_scene_layout()
	_find_shops()
	_refresh_floor_cache()
	visited_attractions.resize(attractions.size())
	visited_attractions.fill(false)
	artwork_view_progress.resize(attractions.size())
	artwork_view_progress.fill(0.0)
	_sync_exit_marker()
	_build_player()
	_build_ui()
	_spawn_crowd()

func _load_game_params() -> bool:
	var file := FileAccess.open(GAME_PARAMS_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open %s" % GAME_PARAMS_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("game_params.json must contain a JSON object")
		return false
	game_params = (parsed as Dictionary).duplicate(true)
	_apply_stage_overrides()
	if not _validate_game_params():
		return false
	_apply_game_params()
	return true

func _apply_stage_overrides() -> void:
	active_stage = STAGE_CATALOG.get_stage(STAGE_CATALOG.selected_stage_id)
	world_size = WORLD_SIZE
	movement_area = MOVEMENT_AREA
	allowed_floors = [0, 1]
	current_floor = 0
	exit_floor = 0
	if active_stage.is_empty():
		return
	if active_stage.has("world_size") and active_stage.world_size is Vector2:
		world_size = active_stage.world_size
	if active_stage.has("movement_area") and active_stage.movement_area is Rect2:
		movement_area = active_stage.movement_area
	allowed_floors.clear()
	for f in active_stage.get("allowed_floors", [0, 1]):
		allowed_floors.append(int(f))
	current_floor = int(active_stage.get("start_floor", 0))
	var density_mult := float(active_stage.get("density_multiplier", 1.0))
	game_params.crowd.tourists_per_100k_pixels = float(game_params.crowd.tourists_per_100k_pixels) * density_mult
	if active_stage.has("type_weights") and active_stage.type_weights is Dictionary:
		game_params.crowd.type_weights = (active_stage.type_weights as Dictionary).duplicate()
	if active_stage.has("starting_coins"):
		game_params.shop.starting_coins = int(active_stage.starting_coins)

func _validate_game_params() -> bool:
	for section_name: String in REQUIRED_CONFIG_KEYS:
		if not game_params.has(section_name) or not game_params[section_name] is Dictionary:
			push_error("game_params.json is missing section: %s" % section_name)
			return false
		for key: String in REQUIRED_CONFIG_KEYS[section_name]:
			if not game_params[section_name].has(key):
				push_error("game_params.json is missing: %s.%s" % [section_name, key])
				return false
	if not game_params.has("tourist_types") or not game_params.tourist_types is Dictionary:
		push_error("game_params.json is missing section: tourist_types")
		return false
	for type_name in game_params.crowd.type_weights:
		if not game_params.tourist_types.has(type_name):
			push_error("Missing tourist_types configuration for: %s" % type_name)
			return false
	return true

func _apply_game_params() -> void:
	var artwork: Dictionary = game_params.artwork
	var crowd: Dictionary = game_params.crowd
	var feedback: Dictionary = game_params.feedback
	sanity_maximum = float(game_params.sanity.maximum)
	sanity_minimum = float(game_params.sanity.minimum)
	sanity_photo_loss = float(game_params.sanity.photo_loss)
	sanity_recovery_per_second = float(game_params.sanity.recovery_per_second)
	sanity_impaired_threshold = float(game_params.sanity.impaired_threshold)
	sanity_impaired_speed_multiplier = float(game_params.sanity.impaired_speed_multiplier)
	sanity_reverse_controls = bool(game_params.sanity.reverse_controls)
	sanity = sanity_maximum
	artwork_view_duration = float(artwork.view_duration)
	artwork_density_bias = float(crowd.artwork_density_bias)
	minimum_crowd_spacing = float(crowd.minimum_spacing)
	start_exclusion_radius = float(crowd.start_exclusion_radius)
	var longest_initial_range := float(game_params.tourist.view_radius)
	for type_config in game_params.tourist_types.values():
		longest_initial_range = maxf(longest_initial_range, float(type_config.get("view_radius", 0.0)))
		longest_initial_range = maxf(longest_initial_range, float(type_config.get("dash_detection_radius", 0.0)))
	start_exclusion_radius = maxf(start_exclusion_radius, longest_initial_range + 40.0)
	attraction_exclusion_radius = float(crowd.artwork_exclusion_radius)
	exit_exclusion_radius = float(crowd.exit_exclusion_radius)
	_flash_fade_rate = float(feedback.flash_fade_per_second)
	_damage_tint_fade_rate = float(feedback.damage_tint_fade_per_second)
	_shake_strength = float(feedback.camera_shake_strength)

func _load_scene_layout() -> void:
	_replace_stage_levels()
	var l0_stairs := $Level0/Markers/Stairs as Node2D
	var l1_stairs := $Level1/Markers/Stairs as Node2D
	l0_stairs.visible = allowed_floors.size() > 1

	var stage_theme := String(active_stage.get("theme_id", "louvre"))
	_apply_custom_stage_exhibits()
	$Level0.set_theme(stage_theme)
	$Level1.set_theme(stage_theme)

	if current_floor == 1 and not allowed_floors.has(0):
		start_position = l1_stairs.global_position + Vector2(0.0, -90.0)
		stairs_position = l1_stairs.global_position
		STAGE_CATALOG.record_discovery("SPOT_GRAND_STAIRCASE")
		if bool(active_stage.get("spawn_level1_exit", false)) and $Level1/Markers.get_node_or_null("Exit") == null:
			var l1_exit := Node2D.new()
			l1_exit.name = "Exit"
			l1_exit.position = Vector2(2267.0, 900.0)
			l1_exit.scale = Vector2(1.2, 1.2)
			l1_exit.set_script(LOCATION_MARKER_SCRIPT)
			l1_exit.set("marker_type", "Exit")
			$Level1/Markers.add_child(l1_exit)
		var exit_marker := $Level1/Markers.get_node_or_null("Exit") as Node2D
		exit_marker_node = exit_marker as MuseumLocationMarker
		exit_position = exit_marker.global_position if exit_marker != null else Vector2(2267.0, 900.0)
		exit_floor = 1
	else:
		start_position = $Level0/Markers/Entrance.global_position
		exit_marker_node = $Level0/Markers/Exit as MuseumLocationMarker
		exit_position = $Level0/Markers/Exit.global_position
		stairs_position = l0_stairs.global_position
		exit_floor = 0

	for floor_index in 2:
		if not allowed_floors.has(floor_index):
			continue
		var level: MuseumLevel = get_node("Level%d" % floor_index)
		for artwork: MuseumArtwork in level.artwork_nodes():
			attractions.append({
				"name": artwork.artwork_name,
				"room": artwork.room_name,
				"floor": floor_index,
				"position": artwork.global_position,
				"node": artwork,
			})
	$Level0.set_active(current_floor == 0)
	$Level1.set_active(current_floor == 1)

func _replace_stage_levels() -> void:
	var scenes: Array = active_stage.get("level_scenes", []) if active_stage.get("level_scenes") is Array else []
	if scenes.is_empty():
		return
	for floor_idx in 2:
		if floor_idx >= scenes.size():
			break
		var scene_path := String(scenes[floor_idx])
		if scene_path == "":
			continue
		var packed := load(scene_path) as PackedScene
		if packed == null:
			push_error("Unable to load stage level scene: %s" % scene_path)
			continue
		var node_name := "Level%d" % floor_idx
		var old_level := get_node_or_null(node_name)
		var insert_idx := old_level.get_index() if old_level != null else floor_idx
		if old_level != null:
			remove_child(old_level)
			old_level.free()
		var new_level := packed.instantiate()
		new_level.name = node_name
		add_child(new_level)
		move_child(new_level, insert_idx)

func _apply_custom_stage_exhibits() -> void:
	var custom: Array = active_stage.get("custom_exhibits", []) if active_stage.get("custom_exhibits") is Array else []
	if custom.is_empty():
		return
	var artworks_root := $Level0/Artworks as Node2D
	var existing_nodes: Array[MuseumArtwork] = $Level0.artwork_nodes()
	for i in custom.size():
		var spec: Dictionary = custom[i]
		var tex: Texture2D = load(String(spec.texture_path))
		if i < existing_nodes.size():
			var art := existing_nodes[i]
			art.artwork_name = String(spec.name)
			art.room_name = String(spec.room)
			art.artwork_texture = tex
		else:
			var extra := Node2D.new()
			extra.name = "StageExhibit_%d" % i
			extra.position = spec.get("extra_position", Vector2(1200, 1480))
			extra.scale = Vector2(1.25, 1.25)
			extra.set_script(ARTWORK_SCRIPT)
			extra.set("artwork_name", String(spec.name))
			extra.set("room_name", String(spec.room))
			extra.set("artwork_texture", tex)
			var carpet := Polygon2D.new()
			carpet.name = "Carpet"
			carpet.polygon = PackedVector2Array([
				Vector2(-48.0, 76.0),
				Vector2(48.0, 76.0),
				Vector2(48.0, 120.0),
				Vector2(-48.0, 120.0),
			])
			extra.add_child(carpet)
			artworks_root.add_child(extra)

func _refresh_floor_cache() -> void:
	_active_level = get_node("Level%d" % current_floor) as MuseumLevel
	_floor_padded_walls.clear()
	_floor_attractions.clear()
	_floor_attraction_indices.clear()
	_floor_amenities.clear()
	_floor_map_pickups.clear()
	_floor_creek_hazards.clear()
	_floor_amenities.append(world_size * 0.5)

	if _active_level != null:
		if _active_level.has_method("creek_hazard_zones"):
			_floor_creek_hazards = _active_level.creek_hazard_zones()
		for rect: Rect2 in _active_level.wall_rects():
			_floor_padded_walls.append(rect.grow(WALL_SPAWN_PADDING))
		for wall in _active_level.get_node("Walls").get_children():
			var raw_stype: Variant = wall.get("structure_type")
			var stype := String(raw_stype) if raw_stype != null else ""
			if wall == water_shop or wall == ice_cream_shop or stype == "information_kiosk" or stype == "registration_desk":
				_floor_amenities.append(wall.global_position)
			if stype == "registration_desk" or stype == "information_kiosk":
				_floor_map_pickups.append({
					"rect": wall.world_rect().grow(MAP_PICKUP_MARGIN),
					"spot_id": "SPOT_REGISTRATION_DESK" if stype == "registration_desk" else "SPOT_INFO_KIOSK",
				})

	for idx in attractions.size():
		if int(attractions[idx].floor) == current_floor:
			_floor_attractions.append(attractions[idx])
			_floor_attraction_indices.append(idx)

func _build_player() -> void:
	player = CharacterBody2D.new()
	player.position = start_position
	player.set_script(PLAYER_SCRIPT)
	player.configure(game_params.get("player", {}))
	add_child(player)
	var player_outfit := String(active_stage.get("player_outfit", ""))
	if player_outfit != "":
		player.set_outfit(player_outfit)
	if bool(active_stage.get("slippery_ice", false)):
		player.set_slippery_ice(true)
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = player.FOOT_COLLISION_RADIUS
	collision.shape = shape
	player.add_child(collision)

	player_camera = Camera2D.new()
	player_camera.enabled = true
	player_camera.position_smoothing_enabled = true
	player_camera.position_smoothing_speed = 6.0
	player_camera.limit_left = 0
	player_camera.limit_top = 0
	player_camera.limit_right = int(world_size.x)
	player_camera.limit_bottom = int(world_size.y)
	player.add_child(player_camera)

func _find_shops() -> void:
	_find_current_level_shops()
	coins = int(game_params.shop.starting_coins)

func _find_current_level_shops() -> void:
	var level := _current_level()
	water_shop = level.get_node_or_null("Walls/WaterShop") as Node2D
	ice_cream_shop = level.get_node_or_null("Walls/IceCreamShop") as Node2D

func _make_hairline_bar(bar_pos: Vector2, bar_size: Vector2, max_val: float, fill_color: Color) -> Range:
	var bar: Range = HAIRLINE_BAR_SCRIPT.new()
	bar.position = bar_pos
	bar.size = bar_size
	bar.min_value = 0.0
	bar.max_value = max_val
	bar.step = 0.0
	bar.fill_color = fill_color
	return bar

func _style_serif_label(label: Label, font_size: int, color: Color, italic := false) -> void:
	UI_THEME.style_text(label, font_size, color, italic)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 20
	add_child(ui_layer)

	hud_card = Panel.new()
	hud_card.name = "HudCard"
	hud_card.position = Vector2(18, 16)
	hud_card.size = Vector2(424, 152)
	hud_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_card.add_theme_stylebox_override("panel", UI_THEME.card_style(0.92))
	ui_layer.add_child(hud_card)

	var title := Label.new()
	title.text = (
		"%s · %s" % [active_stage.get("city", "World Tour"), active_stage.title]
		if not active_stage.is_empty()
		else "Camera Dodging · Louvre"
	)
	title.position = Vector2(34, 26)
	title.size = Vector2(320, 24)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_serif_label(title, 15, Color("#22252D"))
	ui_layer.add_child(title)

	menu_button = Button.new()
	menu_button.name = "MenuButton"
	menu_button.text = "← Menu"
	menu_button.position = Vector2(362, 24)
	menu_button.size = Vector2(64, 24)
	UI_THEME.style_button(
		menu_button,
		11,
		Color(0.93, 0.90, 0.85, 0.9),
		Color("#4D463C"),
		Color(0.93, 0.90, 0.85, 0.9),
		Color("#7F2337"),
		Color("#C4BAA9"),
		Color("#8C3B4A")
	)
	menu_button.pressed.connect(return_to_menu)
	ui_layer.add_child(menu_button)

	var divider := ColorRect.new()
	divider.color = Color("#D8D0C1")
	divider.position = Vector2(34, 53)
	divider.size = Vector2(392, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(divider)

	art_label = Label.new()
	art_label.position = Vector2(34, 60)
	_style_serif_label(art_label, 13, Color("#2E313A"))
	ui_layer.add_child(art_label)
	_update_art_text()

	floor_label = Label.new()
	floor_label.text = "Level %d" % current_floor
	floor_label.position = Vector2(306, 60)
	floor_label.size = Vector2(120, 20)
	floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_serif_label(floor_label, 13, Color("#60594E"))
	ui_layer.add_child(floor_label)

	minimap = MuseumMinimap.new()
	minimap.name = "Minimap"
	var wide_trail := world_size.x > world_size.y * 2.2
	minimap.size = Vector2(284.0, 96.0) if wide_trail else Vector2(236.0, 192.0)
	minimap.position = Vector2(view_size.x - minimap.size.x - 18.0, 16.0)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.configure(player, _current_level(), current_floor)
	minimap.visible = false
	ui_layer.add_child(minimap)

	var energy_title := Label.new()
	energy_title.text = "Energy"
	energy_title.position = Vector2(34, 86)
	_style_serif_label(energy_title, 12, Color("#4E483F"))
	ui_layer.add_child(energy_title)

	energy_bar = _make_hairline_bar(Vector2(96, 94), Vector2(236, 5), player.maximum_energy, Color("#5A9486"))
	ui_layer.add_child(energy_bar)

	energy_value_label = Label.new()
	energy_value_label.position = Vector2(344, 86)
	energy_value_label.size = Vector2(82, 18)
	energy_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_serif_label(energy_value_label, 11, Color("#686155"))
	ui_layer.add_child(energy_value_label)

	var sanity_title := Label.new()
	sanity_title.text = "Sanity"
	sanity_title.position = Vector2(34, 109)
	_style_serif_label(sanity_title, 12, Color("#4E483F"))
	ui_layer.add_child(sanity_title)

	sanity_bar = _make_hairline_bar(Vector2(96, 117), Vector2(236, 5), sanity_maximum, Color("#945E7B"))
	ui_layer.add_child(sanity_bar)

	sanity_label = Label.new()
	sanity_label.position = Vector2(338, 109)
	sanity_label.size = Vector2(34, 18)
	_style_serif_label(sanity_label, 11, Color("#686155"))
	sanity_label.visible = false
	ui_layer.add_child(sanity_label)

	coin_icon = Label.new()
	coin_icon.text = "●"
	coin_icon.position = Vector2(386, 106)
	_style_serif_label(coin_icon, 15, Color("#C99E44"))
	ui_layer.add_child(coin_icon)

	coin_label = Label.new()
	coin_label.position = Vector2(402, 109)
	coin_label.size = Vector2(24, 18)
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_serif_label(coin_label, 12, Color("#332F29"))
	ui_layer.add_child(coin_label)

	status_label = Label.new()
	status_label.text = "Photograph all %d exhibits to unlock the EXIT" % attractions.size()
	status_label.position = Vector2(34, 138)
	status_label.size = Vector2(392, 22)
	status_label.clip_text = true
	_style_serif_label(status_label, 11, Color("#564F45"), true)
	ui_layer.add_child(status_label)

	_update_sanity_ui()
	_update_energy_ui()
	_build_camera_warning_ui()

	shop_card = Panel.new()
	shop_card.name = "ShopCard"
	shop_card.position = Vector2((view_size.x - 380.0) * 0.5, view_size.y - 86.0)
	shop_card.size = Vector2(380.0, 58.0)
	shop_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_card.add_theme_stylebox_override("panel", UI_THEME.card_style(0.94))
	shop_card.visible = false
	ui_layer.add_child(shop_card)

	shop_prompt = Label.new()
	shop_prompt.position = Vector2((view_size.x - 360.0) * 0.5, view_size.y - 78.0)
	shop_prompt.size = Vector2(360.0, 24.0)
	shop_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(shop_prompt, 13, Color("#2B2E36"))
	shop_prompt.visible = false
	ui_layer.add_child(shop_prompt)

	water_progress_bar = _make_hairline_bar(
		Vector2((view_size.x - 240.0) * 0.5, view_size.y - 45.0),
		Vector2(240.0, 5.0),
		float(game_params.shop.water_purchase_duration),
		Color("#5B8089")
	)
	water_progress_bar.visible = false
	ui_layer.add_child(water_progress_bar)

	_build_feedback_ui()
	_build_collectible_popup()

func _build_feedback_ui() -> void:
	sanity_vignette = SANITY_VIGNETTE_SCRIPT.new()
	sanity_vignette.name = "SanityVignette"
	sanity_vignette.configure(view_size)
	ui_layer.add_child(sanity_vignette)

	damage_tint_overlay = ColorRect.new()
	damage_tint_overlay.name = "DamageTint"
	damage_tint_overlay.color = Color(0.45, 0.0, 0.12, 0.0)
	damage_tint_overlay.size = view_size
	damage_tint_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(damage_tint_overlay)

	flash_overlay = ColorRect.new()
	flash_overlay.name = "CameraFlash"
	flash_overlay.color = Color(1.0, 0.98, 0.88, 0.0)
	flash_overlay.size = view_size
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(flash_overlay)

	sanity_feedback_label = Label.new()
	sanity_feedback_label.name = "SanityFeedback"
	sanity_feedback_label.position = Vector2((view_size.x - 300.0) * 0.5, 205.0)
	sanity_feedback_label.size = Vector2(300.0, 50.0)
	sanity_feedback_label.pivot_offset = sanity_feedback_label.size * 0.5
	sanity_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(sanity_feedback_label, 24, Color("#8F1D35"))
	sanity_feedback_label.add_theme_color_override("font_outline_color", Color("#F6F2E9"))
	sanity_feedback_label.add_theme_constant_override("outline_size", 5)
	sanity_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sanity_feedback_label.modulate.a = 0.0
	ui_layer.add_child(sanity_feedback_label)

func _build_camera_warning_ui() -> void:
	camera_warning_card = Panel.new()
	camera_warning_card.name = "CameraWarningCard"
	camera_warning_card.position = Vector2((view_size.x - 360.0) * 0.5, 16.0)
	camera_warning_card.size = Vector2(360.0, 50.0)
	camera_warning_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_warning_card.add_theme_stylebox_override("panel", UI_THEME.card_style(0.94))
	camera_warning_card.visible = false
	ui_layer.add_child(camera_warning_card)

	camera_exposure_bar = _make_hairline_bar(
		Vector2((view_size.x - 280.0) * 0.5, 28.0),
		Vector2(280.0, 5.0),
		1.0,
		Color("#5a7399")
	)
	camera_exposure_bar.visible = false
	ui_layer.add_child(camera_exposure_bar)

	camera_warning_label = Label.new()
	camera_warning_label.position = Vector2((view_size.x - 350.0) * 0.5, 39.0)
	camera_warning_label.size = Vector2(350.0, 22.0)
	camera_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(camera_warning_label, 11, Color("#7F1B32"))
	camera_warning_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_warning_label.visible = false
	ui_layer.add_child(camera_warning_label)

func _build_collectible_popup() -> void:
	collectible_popup = PanelContainer.new()
	collectible_popup.name = "CollectiblePopup"
	collectible_popup.position = Vector2((view_size.x - 380.0) * 0.5, 76.0)
	collectible_popup.size = Vector2(380.0, 148.0)
	collectible_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collectible_popup.visible = false
	var panel_style := UI_THEME.card_style(0.96, Color("#B8A171"))
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_bottom = 12.0
	collectible_popup.add_theme_stylebox_override("panel", panel_style)
	ui_layer.add_child(collectible_popup)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	collectible_popup.add_child(row)
	collectible_texture = TextureRect.new()
	collectible_texture.custom_minimum_size = Vector2(116.0, 116.0)
	collectible_texture.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	collectible_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	collectible_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(collectible_texture)

	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.alignment = BoxContainer.ALIGNMENT_CENTER
	text_column.add_theme_constant_override("separation", 4)
	row.add_child(text_column)
	var collected_label := Label.new()
	collected_label.text = "CATALOGUE ENTRY"
	_style_serif_label(collected_label, 10, Color("#8D7344"))
	text_column.add_child(collected_label)
	collectible_name = Label.new()
	collectible_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_serif_label(collectible_name, 16, Color("#22252D"))
	text_column.add_child(collectible_name)

func _show_collectible(texture: Texture2D, item_name: String) -> void:
	if collectible_tween != null and collectible_tween.is_valid():
		collectible_tween.kill()
	collectible_texture.texture = texture
	collectible_name.text = item_name
	collectible_popup.modulate.a = 1.0
	collectible_popup.visible = true
	collectible_tween = create_tween()
	collectible_tween.tween_interval(2.4)
	collectible_tween.tween_property(collectible_popup, "modulate:a", 0.0, 0.35)
	collectible_tween.tween_callback(func(): collectible_popup.visible = false)

func _spawn_crowd() -> void:
	_refresh_floor_cache()
	crowd_safe_position = player.global_position if player != null else start_position
	crowd_count = _crowd_count_for_current_floor()
	tourist_navigation = _build_tourist_navigation()
	_rebuild_spawn_corridor_cache()

	var rng := RandomNumberGenerator.new()
	var configured_seed := int(game_params.crowd.get("seed", -1))
	if configured_seed >= 0:
		rng.seed = configured_seed + current_floor
	else:
		rng.randomize()

	var attraction_positions := PackedVector2Array()
	var attraction_weights := PackedFloat32Array()
	for attraction in _floor_attractions:
		attraction_positions.append(attraction.position)
		attraction_weights.append(float(HEADLINER_EXHIBITS.get(String(attraction.name), 1.0)))

	var level_walls := _current_level().wall_rects()
	var outfit := String(active_stage.get("outfit_set", ""))
	var no_tour_guide := bool(active_stage.get("no_tour_guide", false))
	var positions: Array[Vector2] = []

	var elderly_params: Dictionary = game_params.tourist_types.elderly
	var elderly_minimum_size := int(elderly_params.get("group_size_min", elderly_params.group_size))
	var elderly_members_left := 0
	var elderly_member_index := 0
	var elderly_group_total := 0
	var elderly_cluster_points: Array[Vector2] = []
	var elderly_group_seed := 0
	var elderly_guide: CameraTourist
	var elderly_previous_member: CameraTourist

	var orca_members_left := 0
	var orca_member_index := 0
	var orca_pod_points: Array[Vector2] = []
	var orca_pod_anchor := Vector2.ZERO
	var orca_pod_seed := 0

	var regulars_spawned := 0
	var minimum_regulars := int(game_params.crowd.get("minimum_regular_photographers", 0))

	for index in crowd_count:
		var remaining_slots := crowd_count - index
		var regulars_needed := maxi(minimum_regulars - regulars_spawned, 0)
		var has_room_for_full_group := remaining_slots - elderly_minimum_size >= regulars_needed
		var in_active_pod := elderly_members_left > 0 or orca_members_left > 0
		var must_spawn_regular := not in_active_pod and remaining_slots <= regulars_needed
		var tourist_type := "regular"
		if elderly_members_left > 0:
			tourist_type = "elderly"
		elif orca_members_left > 0:
			tourist_type = "drunk_orca"
		elif not must_spawn_regular:
			tourist_type = _pick_tourist_type(rng, has_room_for_full_group)

		var spawn_position: Vector2
		var tourist_seed := rng.randi()
		if tourist_type == "elderly":
			if elderly_members_left <= 0:
				var available_group_slots := remaining_slots - regulars_needed
				elderly_members_left = _sample_elderly_group_size(rng, elderly_params, available_group_slots)
				elderly_group_total = elderly_members_left
				elderly_member_index = 0
				elderly_cluster_points = _sample_elderly_cluster_positions(rng, positions, elderly_group_total)
				elderly_group_seed = rng.randi()
			spawn_position = elderly_cluster_points[elderly_member_index]
			tourist_seed = elderly_group_seed + elderly_member_index * 7919
			elderly_member_index += 1
			elderly_members_left -= 1
		elif tourist_type == "drunk_orca":
			if orca_members_left <= 0:
				var orca_params: Dictionary = game_params.tourist_types.get("drunk_orca", {})
				var pod_min := int(orca_params.get("hangout_pod_min", 2))
				var pod_max := int(orca_params.get("hangout_pod_max", 4))
				var max_allowed := maxi(remaining_slots - regulars_needed, 1)
				orca_members_left = mini(rng.randi_range(pod_min, pod_max), max_allowed)
				orca_member_index = 0
				orca_pod_points = _sample_elderly_cluster_positions(rng, positions, orca_members_left)
				orca_pod_anchor = orca_pod_points[0]
				for p_idx in range(1, orca_pod_points.size()):
					var widened: Vector2 = orca_pod_anchor + (orca_pod_points[p_idx] - orca_pod_anchor) * 1.75
					widened.x = clampf(widened.x, movement_area.position.x + 48.0, movement_area.end.x - 48.0)
					widened.y = clampf(widened.y, movement_area.position.y + 48.0, movement_area.end.y - 48.0)
					if not _inside_wall(widened):
						orca_pod_points[p_idx] = widened
				orca_pod_seed = rng.randi()
			spawn_position = orca_pod_points[orca_member_index]
			tourist_seed = orca_pod_seed + orca_member_index * 6151
			orca_member_index += 1
			orca_members_left -= 1
		else:
			spawn_position = _sample_crowd_position(rng, positions)

		if tourist_type == "regular":
			regulars_spawned += 1
		positions.append(spawn_position)

		var tourist := TOURIST_SCRIPT.new()
		crowd_nodes.append(tourist)
		tourist.position = spawn_position
		var is_cluster_anchor := tourist_type == "elderly" and elderly_member_index == 1
		var is_tour_guide := is_cluster_anchor and not no_tour_guide
		tourist.setup({
			"player": player,
			"attractions": attraction_positions,
			"attraction_weights": attraction_weights,
			"seed": tourist_seed,
			"bounds": movement_area,
			"walls": level_walls,
			"params": game_params.tourist,
			"archetype": tourist_type,
			"outfit_set": outfit,
			"type_params": game_params.tourist_types[tourist_type],
			"is_tour_guide": is_tour_guide,
			"is_cluster_anchor": is_cluster_anchor,
			"group_guide": null if is_cluster_anchor else elderly_guide,
			"previous_group_member": null if is_cluster_anchor else elderly_previous_member,
			"group_slot_index": elderly_member_index - 1,
			"group_member_total": elderly_group_total,
			"hangout_anchor": orca_pod_anchor if tourist_type == "drunk_orca" else spawn_position,
			"crowd": crowd_nodes,
			"navigation": tourist_navigation,
		})
		if is_cluster_anchor:
			elderly_guide = tourist
			elderly_previous_member = tourist
			for attr_idx in attraction_positions.size():
				if spawn_position.distance_squared_to(attraction_positions[attr_idx]) <= 185.0 * 185.0 and rng.randf() < 0.55:
					tourist.destination_index = attr_idx
					tourist.destination = attraction_positions[attr_idx]
					tourist.is_lecturing = true
					tourist.lecture_timer = rng.randf_range(3.2, 6.2)
					tourist.desired_velocity = Vector2.ZERO
					tourist.velocity = Vector2.ZERO
					break
		elif tourist_type == "elderly":
			elderly_previous_member = tourist
		elif tourist_type == "regular" or tourist_type == "drunk_orca":
			tourist.travel_photo_timer = rng.randf_range(0.8, float(game_params.tourist.travel_photo_max))
		tourist.photographed.connect(_on_photographed.bind(tourist))
		add_child(tourist)

func _crowd_count_for_current_floor() -> int:
	var usable_area := movement_area.size.x * movement_area.size.y
	for wall: Rect2 in _current_level().wall_rects():
		var covered_area := movement_area.intersection(wall)
		usable_area -= covered_area.size.x * covered_area.size.y
	var density := float(game_params.crowd.tourists_per_100k_pixels)
	return maxi(roundi(maxf(usable_area, 0.0) / 100000.0 * density), 0)

func _build_tourist_navigation() -> AStarGrid2D:
	var cell_size := float(game_params.tourist.pathfinding_cell_size)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(
		0,
		0,
		ceili(movement_area.size.x / cell_size),
		ceili(movement_area.size.y / cell_size)
	)
	grid.cell_size = Vector2(cell_size, cell_size)
	grid.offset = movement_area.position + Vector2.ONE * cell_size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	var clearance := float(game_params.tourist.pathfinding_clearance)
	var walls := _current_level().wall_rects()
	var grown_walls: Array[Rect2] = []
	grown_walls.resize(walls.size())
	for i in walls.size():
		grown_walls[i] = walls[i].grow(clearance)

	var inv_cell := 1.0 / cell_size
	var max_x := grid.region.size.x - 1
	var max_y := grid.region.size.y - 1
	# Rasterize each grown wall directly over its overlapping grid cells instead of scanning all cells x all walls.
	for gwall in grown_walls:
		var x0 := clampi(floori((gwall.position.x - grid.offset.x) * inv_cell), 0, max_x)
		var x1 := clampi(ceili((gwall.end.x - grid.offset.x) * inv_cell), 0, max_x)
		var y0 := clampi(floori((gwall.position.y - grid.offset.y) * inv_cell), 0, max_y)
		var y1 := clampi(ceili((gwall.end.y - grid.offset.y) * inv_cell), 0, max_y)
		for x in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				var cell := Vector2i(x, y)
				if gwall.has_point(grid.get_point_position(cell)):
					grid.set_point_solid(cell)
	return grid

func _rebuild_spawn_corridor_cache() -> void:
	_corridor_path_cache.clear()
	_floor_attraction_nav_cells.resize(_floor_attractions.size())
	for i in _floor_attractions.size():
		_floor_attraction_nav_cells[i] = _nearest_nav_cell(_floor_attractions[i].position)

func _cached_corridor_path(idx_a: int, idx_b: int) -> PackedVector2Array:
	var key := (idx_a << 8) | idx_b
	if _corridor_path_cache.has(key):
		return _corridor_path_cache[key]
	var cell_a := _floor_attraction_nav_cells[idx_a] if idx_a < _floor_attraction_nav_cells.size() else _nearest_nav_cell(_floor_attractions[idx_a].position)
	var cell_b := _floor_attraction_nav_cells[idx_b] if idx_b < _floor_attraction_nav_cells.size() else _nearest_nav_cell(_floor_attractions[idx_b].position)
	var path := PackedVector2Array()
	if cell_a != Vector2i(-1, -1) and cell_b != Vector2i(-1, -1):
		path = tourist_navigation.get_point_path(cell_a, cell_b)
	_corridor_path_cache[key] = path
	return path

func _sample_elderly_group_size(rng: RandomNumberGenerator, elderly_params: Dictionary, available_slots: int) -> int:
	var mean := float(elderly_params.group_size)
	var standard_deviation := float(elderly_params.get("group_size_stddev", 0.0))
	var minimum_size := int(elderly_params.get("group_size_min", maxi(roundi(mean), 1)))
	var maximum_size := mini(int(elderly_params.get("group_size_max", roundi(mean))), available_slots)
	if maximum_size <= minimum_size:
		return maxi(minimum_size, mini(maximum_size, available_slots))
	var uniform_a := maxf(rng.randf(), 0.000001)
	var uniform_b := rng.randf()
	var normal_sample := sqrt(-2.0 * log(uniform_a)) * cos(TAU * uniform_b)
	return clampi(roundi(mean + normal_sample * standard_deviation), minimum_size, maximum_size)

func _sample_elderly_cluster_positions(
	rng: RandomNumberGenerator,
	existing_positions: Array[Vector2],
	group_size: int
) -> Array[Vector2]:
	var cluster_radius := float(game_params.tourist_types.elderly.get("cluster_radius", 78.0))
	for _attempt in 60:
		var guide_pos := _sample_crowd_position(rng, existing_positions)
		var cluster: Array[Vector2] = [guide_pos]
		var combined: Array[Vector2] = existing_positions.duplicate()
		combined.append(guide_pos)
		var base_angle := rng.randf_range(0.0, TAU)
		var all_fit := true
		for slot in range(1, group_size):
			var placed := false
			var golden := base_angle + float(slot) * 2.39996
			for try_idx in 18:
				var ang := golden + rng.randf_range(-0.42, 0.42) + float(try_idx) * 0.55
				var radial := lerpf(36.0, cluster_radius + 26.0, sqrt(float(slot) / float(maxi(group_size - 1, 1))))
				radial += rng.randf_range(-10.0, 14.0)
				var pt := guide_pos + Vector2.from_angle(ang) * radial
				if not _is_valid_spawn_point(pt, combined, 35.0):
					continue
				if _line_blocked_by_wall(guide_pos, pt):
					continue
				cluster.append(pt)
				combined.append(pt)
				placed = true
				break
			if not placed:
				all_fit = false
				break
		if all_fit:
			return cluster

	var fallback_guide := _sample_crowd_position(rng, existing_positions)
	var fallback_cluster: Array[Vector2] = [fallback_guide]
	var fallback_all: Array[Vector2] = existing_positions.duplicate()
	fallback_all.append(fallback_guide)
	for _slot in range(1, group_size):
		var member_pt := _sample_nearby_cluster_point(rng, fallback_guide, fallback_all)
		fallback_cluster.append(member_pt)
		fallback_all.append(member_pt)
	return fallback_cluster

func _sample_nearby_cluster_point(
	rng: RandomNumberGenerator,
	center: Vector2,
	existing_positions: Array[Vector2]
) -> Vector2:
	for _try in 40:
		var pt := center + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(34.0, 120.0)
		if _is_valid_spawn_point(pt, existing_positions, 30.0) and not _line_blocked_by_wall(center, pt):
			return pt
	return _sample_crowd_position(rng, existing_positions)

func _line_blocked_by_wall(from_pt: Vector2, to_pt: Vector2) -> bool:
	if _floor_padded_walls.is_empty():
		return false
	var seg_box := Rect2(
		Vector2(minf(from_pt.x, to_pt.x) - 0.5, minf(from_pt.y, to_pt.y) - 0.5),
		Vector2(absf(to_pt.x - from_pt.x) + 1.0, absf(to_pt.y - from_pt.y) + 1.0)
	)
	var candidates: Array[Rect2] = []
	for wall in _floor_padded_walls:
		if wall.intersects(seg_box):
			candidates.append(wall)
	if candidates.is_empty():
		return false
	var steps := maxi(ceili(from_pt.distance_to(to_pt) / 10.0), 1)
	var inv_steps := 1.0 / float(steps)
	for i in range(1, steps + 1):
		var pt := from_pt.lerp(to_pt, float(i) * inv_steps)
		for wall in candidates:
			if wall.has_point(pt):
				return true
	return false

func _is_valid_spawn_point(
	point: Vector2,
	existing_positions: Array[Vector2],
	spacing: float
) -> bool:
	if point.x < 110.0 or point.x > world_size.x - 110.0 or point.y < 140.0 or point.y > world_size.y - 140.0:
		return false
	for hz in _floor_creek_hazards:
		if (hz.rect as Rect2).grow(22.0).has_point(point):
			return false
	var safe_rad := start_exclusion_radius + 4.0
	if point.distance_squared_to(crowd_safe_position) < safe_rad * safe_rad:
		return false
	if point.distance_squared_to(exit_position) < exit_exclusion_radius * exit_exclusion_radius:
		return false
	if _inside_wall(point):
		return false
	var attr_rad_sq := attraction_exclusion_radius * attraction_exclusion_radius
	for destination in _floor_attractions:
		if point.distance_squared_to(destination.position) < attr_rad_sq:
			return false
	if spacing > 0.0:
		var spacing_sq := spacing * spacing
		for other_position in existing_positions:
			if point.distance_squared_to(other_position) < spacing_sq:
				return false
	return true

func _pick_tourist_type(rng: RandomNumberGenerator, allow_elderly := true) -> String:
	var weights: Dictionary = game_params.crowd.type_weights
	var total := 0.0
	for type_name: String in weights:
		if type_name != "elderly" or allow_elderly:
			total += float(weights[type_name])
	var roll := rng.randf() * total
	for type_name: String in weights:
		if type_name == "elderly" and not allow_elderly:
			continue
		roll -= float(weights[type_name])
		if roll <= 0.0:
			return type_name
	return "regular"

func _sample_anchor_candidate(rng: RandomNumberGenerator, floor_attractions: Array, amenities: Array[Vector2]) -> Vector2:
	if floor_attractions.is_empty():
		return Vector2(rng.randf_range(160.0, world_size.x - 160.0), rng.randf_range(180.0, world_size.y - 180.0))

	var role_roll := rng.randf()
	if role_roll < 0.48:
		var attr: Dictionary = floor_attractions[rng.randi_range(0, floor_attractions.size() - 1)]
		var art_node := attr.get("node") as MuseumArtwork
		var view_bias_angle := rng.randf_range(0.0, TAU)
		if art_node != null:
			var attr_pos: Vector2 = attr.position
			var to_carpet: Vector2 = art_node.viewing_position() - attr_pos
			if to_carpet.length_squared() > 4.0:
				view_bias_angle = to_carpet.angle() + rng.randf_range(-1.2, 1.2)
		var view_dist := rng.randf_range(maxf(attraction_exclusion_radius + 14.0, 104.0), 215.0)
		return (attr.position as Vector2) + Vector2.from_angle(view_bias_angle) * view_dist

	if role_roll < 0.84 and tourist_navigation != null and floor_attractions.size() >= 2:
		var idx_a := rng.randi_range(0, floor_attractions.size() - 1)
		var idx_b := (idx_a + rng.randi_range(1, floor_attractions.size() - 1)) % floor_attractions.size()
		var corridor := _cached_corridor_path(idx_a, idx_b)
		if corridor.size() >= 3:
			var wp: Vector2 = corridor[rng.randi_range(1, corridor.size() - 2)]
			return wp + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, 26.0)

	var hub: Vector2 = amenities[rng.randi_range(0, amenities.size() - 1)]
	return hub + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(75.0, 175.0)

func _nearest_nav_cell(world_point: Vector2) -> Vector2i:
	if tourist_navigation == null:
		return Vector2i(-1, -1)
	var rel := world_point - tourist_navigation.offset
	var origin := Vector2i(
		clampi(roundi(rel.x / tourist_navigation.cell_size.x), tourist_navigation.region.position.x, tourist_navigation.region.end.x - 1),
		clampi(roundi(rel.y / tourist_navigation.cell_size.y), tourist_navigation.region.position.y, tourist_navigation.region.end.y - 1)
	)
	if not tourist_navigation.is_point_solid(origin):
		return origin
	for r in range(1, 5):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := origin + Vector2i(dx, dy)
				if tourist_navigation.is_in_boundsv(c) and not tourist_navigation.is_point_solid(c):
					return c
	return Vector2i(-1, -1)

func _sample_crowd_position(rng: RandomNumberGenerator, existing_positions: Array[Vector2]) -> Vector2:
	var valid_fallback := world_size * 0.5
	var found_valid := false
	for attempt in 110:
		var candidate := _sample_anchor_candidate(rng, _floor_attractions, _floor_amenities)
		if attempt >= 75:
			candidate = Vector2(
				rng.randf_range(120.0, world_size.x - 120.0),
				rng.randf_range(150.0, world_size.y - 150.0)
			)
		candidate.x = clampf(candidate.x, 110.0, world_size.x - 110.0)
		candidate.y = clampf(candidate.y, 140.0, world_size.y - 140.0)
		if not _is_valid_spawn_point(candidate, [], 0.0):
			continue
		valid_fallback = candidate
		found_valid = true
		if _is_valid_spawn_point(candidate, existing_positions, minimum_crowd_spacing):
			return candidate
	if found_valid:
		return valid_fallback
	var away_center := (world_size * 0.5 - crowd_safe_position).normalized()
	if away_center.length_squared() < 0.1:
		away_center = Vector2.RIGHT
	return (crowd_safe_position + away_center * (start_exclusion_radius + 48.0)).clamp(
		Vector2(115.0, 145.0),
		world_size - Vector2(115.0, 145.0)
	)

func _inside_wall(point: Vector2) -> bool:
	for wall in _floor_padded_walls:
		if wall.has_point(point):
			return true
	return false

func _process(delta: float) -> void:
	_update_feedback_effects(delta)
	stair_cooldown = maxf(stair_cooldown - delta, 0.0)
	if not game_over and sanity < sanity_maximum:
		sanity = minf(sanity + sanity_recovery_per_second * delta, sanity_maximum)
	_update_sanity_ui()
	_update_energy_ui()
	_update_camera_warning_ui()
	if game_over:
		return
	_check_map_pickup()
	_check_creek_hazards()
	_update_shops(delta)
	_update_artwork_visits(delta)
	_check_level_transitions()

func _check_creek_hazards() -> void:
	if _floor_creek_hazards.is_empty():
		return
	var p_pos := player.global_position
	for hz in _floor_creek_hazards:
		if (hz.rect as Rect2).has_point(p_pos):
			_spawn_photo_impact()
			player.global_position = hz.respawn
			player.velocity = Vector2.ZERO
			player.knockback_timer = 0.0
			player.dash_timer = 0.0
			player.energy = maxf(player.energy - 15.0, 0.0)
			player.hit()
			camera_shake_duration = 0.22
			camera_shake_timer = 0.22
			if status_label != null:
				status_label.text = "Splashed into the jungle creek! Washed back to the trail bank (-15 Energy)"
			_update_energy_ui()
			return

func _update_feedback_effects(delta: float) -> void:
	if flash_overlay.color.a > 0.0:
		flash_overlay.color.a = move_toward(flash_overlay.color.a, 0.0, delta * _flash_fade_rate)
	if damage_tint_overlay.color.a > 0.0:
		damage_tint_overlay.color.a = move_toward(damage_tint_overlay.color.a, 0.0, delta * _damage_tint_fade_rate)
	_update_camera_shake(delta)

func _update_camera_shake(delta: float) -> void:
	if player_camera == null:
		return
	if camera_shake_timer <= 0.0:
		if player_camera.offset != Vector2.ZERO:
			player_camera.offset = player_camera.offset.move_toward(Vector2.ZERO, delta * _shake_strength * 8.0)
		return
	camera_shake_timer = maxf(camera_shake_timer - delta, 0.0)
	var remaining_ratio := camera_shake_timer / maxf(camera_shake_duration, 0.001)
	var strength := _shake_strength * remaining_ratio * remaining_ratio
	player_camera.offset = Vector2.from_angle(effects_rng.randf_range(0.0, TAU)) * strength

func _update_artwork_visits(delta: float) -> void:
	var player_pos := player.global_position
	for index in _floor_attraction_indices:
		if visited_attractions[index]:
			continue
		var artwork_node: MuseumArtwork = attractions[index].node
		if artwork_node.contains_world_point(player_pos):
			artwork_view_progress[index] += delta
			var remaining := maxf(artwork_view_duration - artwork_view_progress[index], 0.0)
			artwork_node.set_view_progress(artwork_view_progress[index] / artwork_view_duration, remaining)
			status_label.text = "Viewing %s… %.1fs" % [attractions[index].name, remaining]
			if artwork_view_progress[index] >= artwork_view_duration:
				_complete_artwork_visit(index, artwork_node)
		elif artwork_view_progress[index] > 0.0:
			artwork_view_progress[index] = 0.0
			artwork_node.set_view_progress(0.0, 0.0)

func _complete_artwork_visit(index: int, artwork_node: MuseumArtwork) -> void:
	visited_attractions[index] = true
	artwork_view_progress[index] = 0.0
	artwork_node.set_view_progress(0.0, 0.0)
	artwork_node.set_visited(true)
	STAGE_CATALOG.record_discovery(String(attractions[index].name))
	_record_art_snapshot(index, artwork_node)
	_show_collectible(artwork_node.artwork_texture, attractions[index].name)
	_sync_exit_marker()
	if _is_exit_unlocked():
		status_label.text = "%s visited! All %d exhibits photographed — EXIT unlocked!" % [
			attractions[index].name,
			attractions.size(),
		]
	else:
		status_label.text = "%s visited! (%d / %d exhibits)" % [
			attractions[index].name,
			_visited_count(),
			attractions.size(),
		]
	_update_art_text()

func _record_art_snapshot(index: int, artwork_node: MuseumArtwork) -> void:
	for existing in art_snapshots:
		if int(existing.get("attraction_index", -1)) == index:
			return
	var raw_name := String(attractions[index].name)
	var entry := STAGE_CATALOG.get_gallery_entry(raw_name)
	art_snapshots.append({
		"kind": "art",
		"attraction_index": index,
		"artwork_name": raw_name,
		"title": String(entry.get("title", raw_name.capitalize())),
		"subtitle": String(attractions[index].get("room", "")),
		"texture": artwork_node.artwork_texture,
		"theme_id": _current_level().theme_id if _current_level() != null else String(active_stage.get("theme_id", "louvre")),
	})

func _collect_all_art_snapshots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var recorded_indices: Dictionary = {}
	for snap in art_snapshots:
		result.append(snap)
		recorded_indices[int(snap.get("attraction_index", -1))] = true
	for i in visited_attractions.size():
		if visited_attractions[i] and not recorded_indices.has(i):
			var art_node: MuseumArtwork = attractions[i].node
			var raw_name := String(attractions[i].name)
			var entry := STAGE_CATALOG.get_gallery_entry(raw_name)
			var floor_idx := int(attractions[i].get("floor", 0))
			var lvl := get_node_or_null("Level%d" % floor_idx) as MuseumLevel
			result.append({
				"kind": "art",
				"attraction_index": i,
				"artwork_name": raw_name,
				"title": String(entry.get("title", raw_name.capitalize())),
				"subtitle": String(attractions[i].get("room", "")),
				"texture": art_node.artwork_texture if art_node != null else null,
				"theme_id": lvl.theme_id if lvl != null else String(active_stage.get("theme_id", "louvre")),
			})
	return result

func _is_exit_unlocked() -> bool:
	return attractions.is_empty() or _visited_count() >= attractions.size()

func _sync_exit_marker() -> void:
	if exit_marker_node != null and is_instance_valid(exit_marker_node):
		exit_marker_node.set_exit_locked(not _is_exit_unlocked())
	if minimap != null:
		minimap.queue_redraw()

func _check_level_transitions() -> void:
	if (
		allowed_floors.size() > 1
		and stair_cooldown <= 0.0
		and player.position.distance_squared_to(stairs_position) < STAIRS_INTERACTION_RADIUS_SQ
	):
		_switch_floor()
	if (
		current_floor == exit_floor
		and player.position.distance_squared_to(exit_position) < EXIT_INTERACTION_RADIUS_SQ
	):
		if _is_exit_unlocked():
			_complete_game()
		else:
			var locked_msg := "Exit locked — photograph all %d exhibits first (%d / %d)" % [
				attractions.size(),
				_visited_count(),
				attractions.size(),
			]
			if status_label != null and status_label.text != locked_msg:
				status_label.text = locked_msg

func _complete_game() -> void:
	stage_failed = false
	game_over = true
	player.set_physics_process(false)
	camera_shake_timer = 0.0
	player_camera.offset = Vector2.ZERO
	camera_exposure_bar.visible = false
	camera_warning_label.visible = false
	if camera_warning_card != null:
		camera_warning_card.visible = false
	newly_unlocked_stage = {}
	if not active_stage.is_empty():
		var did_unlock := STAGE_CATALOG.record_stage_completion(
			String(active_stage.id),
			_visited_count(),
			attractions.size(),
			exposures
		)
		if did_unlock:
			var next_id := STAGE_CATALOG.next_stage_id(String(active_stage.id))
			newly_unlocked_stage = STAGE_CATALOG.get_stage(next_id)
	_show_celebration_page()

func _fail_game() -> void:
	stage_failed = true
	game_over = true
	player.set_physics_process(false)
	camera_shake_timer = 0.0
	player_camera.offset = Vector2.ZERO
	camera_exposure_bar.visible = false
	camera_warning_label.visible = false
	if camera_warning_card != null:
		camera_warning_card.visible = false
	newly_unlocked_stage = {}
	_show_celebration_page()

func _update_camera_warning_ui() -> void:
	if camera_exposure_bar == null:
		return
	var tracked_camera: CameraTourist
	var tracked_progress := 0.0
	var cooling_camera: CameraTourist
	var cooling_progress := 0.0
	for crowd_member in crowd_nodes:
		var tourist := crowd_member as CameraTourist
		if tourist == null or not is_instance_valid(tourist) or tourist.is_queued_for_deletion():
			continue
		if tourist.exposure_progress > cooling_progress:
			cooling_camera = tourist
			cooling_progress = tourist.exposure_progress
		if tourist.is_tracking_player and tourist.exposure_progress > tracked_progress:
			tracked_camera = tourist
			tracked_progress = tourist.exposure_progress
	if player != null:
		player.set_camera_threat(tracked_progress if tracked_camera != null else 0.0)
	var source := tracked_camera if tracked_camera != null else cooling_camera
	var progress := tracked_progress if tracked_camera != null else cooling_progress
	var show_warning := source != null and progress > 0.01
	if camera_exposure_bar.visible != show_warning:
		camera_exposure_bar.visible = show_warning
		camera_warning_label.visible = show_warning
		if camera_warning_card != null:
			camera_warning_card.visible = show_warning
	if not show_warning:
		return
	camera_exposure_bar.value = progress
	camera_exposure_bar.fill_color = Color("#5a7399").lerp(Color("#9e1938"), progress)
	if tracked_camera == null:
		if _warning_font_mode != 1:
			_warning_font_mode = 1
			camera_warning_label.add_theme_color_override("font_color", Color("#5B636E"))
		var cooling_text := "Camera lost you · exposure cooling"
		if camera_warning_label.text != cooling_text:
			camera_warning_label.text = cooling_text
		return

	if _warning_font_mode != 2:
		_warning_font_mode = 2
		camera_warning_label.add_theme_color_override("font_color", Color("#8A1A32"))
	var screen_position := get_viewport().get_canvas_transform() * source.global_position
	var next_text: String
	if Rect2(Vector2.ZERO, view_size).has_point(screen_position):
		next_text = "In camera frame · find cover"
	else:
		next_text = "Off-screen camera %s · find cover" % [
			_direction_arrow(player.global_position.direction_to(source.global_position))
		]
	if camera_warning_label.text != next_text:
		camera_warning_label.text = next_text

func _direction_arrow(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "→" if direction.x > 0.0 else "←"
	return "↓" if direction.y > 0.0 else "↑"

func _update_energy_ui() -> void:
	if player == null or energy_bar == null:
		return
	energy_bar.value = player.energy
	var energy_int := roundi(player.energy)
	var max_int := roundi(player.maximum_energy)
	if energy_int != _shown_energy_int or max_int != _shown_max_energy_int:
		_shown_energy_int = energy_int
		_shown_max_energy_int = max_int
		energy_value_label.text = "%d / %d" % [energy_int, max_int]
	if coins != _shown_coins:
		_shown_coins = coins
		coin_label.text = "%d" % coins

func _update_shops(delta: float) -> void:
	var shop_kind := ""
	var player_pos := player.global_position
	if water_shop != null and water_shop.player_is_next_to(player_pos):
		shop_kind = "water"
	elif ice_cream_shop != null and ice_cream_shop.player_is_next_to(player_pos):
		shop_kind = "ice_cream"

	var show_shop := shop_kind != ""
	if shop_prompt.visible != show_shop:
		if shop_card != null:
			shop_card.visible = show_shop
		shop_prompt.visible = show_shop
		water_progress_bar.visible = show_shop
	if not show_shop:
		if active_shop != "":
			shop_purchase_progress = 0.0
			water_progress_bar.value = 0.0
			shop_purchase_available = true
			active_shop = ""
		return

	if active_shop != shop_kind:
		active_shop = shop_kind
		shop_purchase_progress = 0.0
		shop_purchase_available = true
	var is_water := shop_kind == "water"
	if water_progress_bar != null:
		water_progress_bar.fill_color = Color("#5B8089") if is_water else Color("#C87C84")
	var item_name := "Water" if is_water else "Ice cream"
	var price := int(game_params.shop.water_price if is_water else game_params.shop.ice_cream_price)
	var duration := float(
		game_params.shop.water_purchase_duration
		if is_water
		else game_params.shop.ice_cream_purchase_duration
	)
	water_progress_bar.max_value = duration
	if not shop_purchase_available:
		water_progress_bar.value = water_progress_bar.max_value
		shop_prompt.text = "%s collected — step away to buy again" % item_name
		return
	if coins < price:
		shop_purchase_progress = 0.0
		water_progress_bar.value = 0.0
		shop_prompt.text = "Not enough coins"
		return
	shop_purchase_progress += delta
	water_progress_bar.value = shop_purchase_progress
	var remaining := maxf(duration - shop_purchase_progress, 0.0)
	shop_prompt.text = "Getting %s… %.1fs  •  %d coin%s" % [
		item_name.to_lower(),
		remaining,
		price,
		"" if price == 1 else "s",
	]
	if shop_purchase_progress >= duration:
		coins -= price
		if is_water:
			player.restore_energy(float(game_params.shop.water_energy_restore))
			STAGE_CATALOG.record_discovery("SPOT_WATER_CART")
			status_label.text = "Water purchased — energy restored!"
		else:
			sanity = minf(sanity + float(game_params.shop.ice_cream_sanity_restore), sanity_maximum)
			_update_sanity_ui()
			STAGE_CATALOG.record_discovery("SPOT_ICE_CREAM_CART")
			status_label.text = "Ice cream purchased — sanity restored!"
		shop_purchase_progress = 0.0
		shop_purchase_available = false
		shop_prompt.text = "%s collected!" % item_name
		_update_energy_ui()

func _check_map_pickup() -> void:
	var player_pos := player.global_position
	for pickup in _floor_map_pickups:
		if not (pickup.rect as Rect2).has_point(player_pos):
			continue
		STAGE_CATALOG.record_discovery(String(pickup.spot_id))
		if not has_map:
			has_map = true
			minimap.visible = true
			_show_collectible(BROCHURE_TEXTURE, "INFORMATION BROCHURE")
			status_label.text = "Museum map collected!"

func _switch_floor() -> void:
	STAGE_CATALOG.record_discovery("SPOT_GRAND_STAIRCASE")
	_current_level().set_active(false)
	current_floor = 1 - current_floor
	_active_level = get_node("Level%d" % current_floor) as MuseumLevel
	_active_level.set_active(true)
	stairs_position = _active_level.get_node("Markers/Stairs").global_position
	_find_current_level_shops()
	_refresh_floor_cache()
	stair_cooldown = STAIR_COOLDOWN_DURATION
	player.position += FLOOR_CHANGE_OFFSET
	floor_label.text = "Level %d" % current_floor
	minimap.set_level(_active_level, current_floor)
	status_label.text = "Entered Level %d" % current_floor
	for tourist in crowd_nodes:
		if is_instance_valid(tourist):
			tourist.queue_free()
	crowd_nodes.clear()
	_spawn_crowd()

func _current_level() -> MuseumLevel:
	if _active_level != null and is_instance_valid(_active_level) and _active_level.name == ("Level%d" % current_floor):
		return _active_level
	_active_level = get_node("Level%d" % current_floor) as MuseumLevel
	return _active_level

func _visited_count() -> int:
	var count := 0
	for visited in visited_attractions:
		if visited:
			count += 1
	return count

func return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)

func advance_to_next_stage() -> void:
	if active_stage.is_empty():
		return
	var next_id := STAGE_CATALOG.next_stage_id(String(active_stage.id))
	if next_id == "":
		return
	STAGE_CATALOG.selected_stage_id = next_id
	get_tree().reload_current_scene()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).keycode
	if celebration_lightbox != null and is_instance_valid(celebration_lightbox) and celebration_lightbox.visible:
		if key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			celebration_lightbox.visible = false
			get_viewport().set_input_as_handled()
			return
	if key == KEY_ESCAPE or (game_over and key == KEY_M):
		return_to_menu()
	elif game_over and key == KEY_R:
		get_tree().reload_current_scene()
	elif game_over and key in [KEY_N, KEY_ENTER, KEY_KP_ENTER]:
		if stage_failed:
			if key in [KEY_ENTER, KEY_KP_ENTER]:
				get_tree().reload_current_scene()
		elif not active_stage.is_empty() and STAGE_CATALOG.next_stage_id(String(active_stage.id)) != "":
			advance_to_next_stage()

func _next_funny_pose_index() -> int:
	if funny_pose_bag.is_empty():
		funny_pose_bag.assign([0, 1, 2, 3, 4, 5])
		for i in range(funny_pose_bag.size() - 1, 0, -1):
			var j := effects_rng.randi_range(0, i)
			var tmp := funny_pose_bag[i]
			funny_pose_bag[i] = funny_pose_bag[j]
			funny_pose_bag[j] = tmp
	return funny_pose_bag.pop_back()

func _on_photographed(source_tourist: CameraTourist = null) -> void:
	if game_over or player.invulnerable:
		return
	exposures += 1
	var previous_sanity := sanity
	sanity = maxf(sanity - sanity_photo_loss, sanity_minimum)
	var funny_idx := _next_funny_pose_index()
	player.hit()
	player.trigger_funny_pose(funny_idx)
	_record_photobomb_snapshot(source_tourist, funny_idx)
	_trigger_photo_feedback(previous_sanity - sanity)
	_update_sanity_ui()
	if sanity <= sanity_minimum:
		_fail_game()
		return
	var alerted_count := _trigger_paparazzi_alert(player.global_position, source_tourist)
	if alerted_count > 0 and status_label != null:
		status_label.text = "Flash alerted %d nearby camera%s — duck behind cover!" % [
			alerted_count,
			"" if alerted_count == 1 else "s",
		]

func _trigger_paparazzi_alert(flash_world_pos: Vector2, source_tourist: CameraTourist) -> int:
	var alerted := 0
	for member in crowd_nodes:
		var tourist := member as CameraTourist
		if tourist == null or tourist == source_tourist or not is_instance_valid(tourist) or tourist.is_queued_for_deletion():
			continue
		if tourist.notify_paparazzi_flash(flash_world_pos):
			alerted += 1
	return alerted

func _describe_photobomb_location(p_pos: Vector2, level: MuseumLevel) -> String:
	if level != null:
		match level.plan_style:
			"broad_veil":
				if Rect2(1320.0, 200.0, 480.0, 440.0).has_point(p_pos):
					return "Inside Infinity Mirror Room"
			"louvre_cour_carree":
				if Rect2(760.0, 480.0, 800.0, 840.0).has_point(p_pos):
					return "Cour Carrée Courtyard"
			"amnh_ocean":
				if p_pos.distance_squared_to(Vector2(420.0, 900.0)) < 265.0 * 265.0:
					return "Roosevelt Rotunda"
			"arctic_ice_cave":
				if Rect2(1480.0, 150.0, 660.0, 460.0).has_point(p_pos):
					return "Inside Frozen Alien Grotto"
				if p_pos.distance_squared_to(Vector2(1220.0, 900.0)) < 305.0 * 305.0:
					return "Permafrost Mammoth Rotunda"
				if p_pos.distance_squared_to(Vector2(820.0, 330.0)) < 195.0 * 195.0:
					return "Meteorite Crater Vault"
			"hawaii_rainforest_trail":
				if Rect2(2150.0, 340.0, 540.0, 220.0).has_point(p_pos):
					return "On Rope Suspension Bridge"
				if Rect2(3020.0, 140.0, 760.0, 230.0).has_point(p_pos):
					return "Canopy Wooden Boardwalk"
				if Rect2(3020.0, 550.0, 760.0, 240.0).has_point(p_pos):
					return "Creek Stepping-Stones"
				if p_pos.x >= 4000.0:
					return "Mānoa Twin Falls Lagoon"
	var nearest_dist_sq := INF
	var nearest_title := ""
	for attr in _floor_attractions:
		var d_sq := p_pos.distance_squared_to(attr.position)
		if d_sq < nearest_dist_sq:
			nearest_dist_sq = d_sq
			var entry := STAGE_CATALOG.get_gallery_entry(String(attr.name))
			nearest_title = String(entry.get("title", String(attr.name).capitalize()))
	if nearest_title != "" and nearest_dist_sq <= 480.0 * 480.0:
		return "Near %s" % nearest_title
	return "Level %d Gallery" % current_floor

func _record_photobomb_snapshot(source_tourist: CameraTourist, funny_idx: int) -> void:
	var level := _current_level()
	var p_pos := player.global_position
	var cam_center := p_pos
	if source_tourist != null and is_instance_valid(source_tourist):
		cam_center = p_pos.lerp(source_tourist.global_position, 0.22)
	var view_dims := Vector2(400.0, 276.0)
	cam_center.x = clampf(cam_center.x, 65.0 + view_dims.x * 0.5, world_size.x - 65.0 - view_dims.x * 0.5)
	cam_center.y = clampf(cam_center.y, 90.0 + view_dims.y * 0.5, world_size.y - 90.0 - view_dims.y * 0.5)
	var cam_world_rect := Rect2(cam_center - view_dims * 0.5, view_dims)
	var capture_bounds := cam_world_rect.grow(110.0)

	var nearby_walls: Array[Dictionary] = []
	var nearby_artworks: Array[Dictionary] = []
	if level != null:
		for wall in level.get_node("Walls").get_children():
			var wrect: Rect2 = wall.world_rect()
			if not capture_bounds.intersects(wrect):
				continue
			var stype := "wall"
			if wall == water_shop:
				stype = "water_shop"
			elif wall == ice_cream_shop:
				stype = "ice_cream_shop"
			elif "structure_type" in wall:
				stype = String(wall.structure_type)
			nearby_walls.append({
				"rect": wrect,
				"structure_type": stype,
			})
		for art: MuseumArtwork in level.artwork_nodes():
			if capture_bounds.has_point(art.global_position):
				nearby_artworks.append({
					"pos": art.global_position,
					"scale": art.scale.x,
					"texture": art.artwork_texture,
					"name": art.artwork_name,
				})

	var nearby_tourists: Array[Dictionary] = []
	for member in crowd_nodes:
		var npc := member as CameraTourist
		if npc == null or not is_instance_valid(npc) or npc.is_queued_for_deletion():
			continue
		var fpos := npc._foot_position()
		if not capture_bounds.has_point(fpos):
			continue
		var spr := npc.character_sprite
		if spr == null or spr.texture == null:
			continue
		nearby_tourists.append({
			"foot_pos": fpos,
			"texture": spr.texture,
			"flip_h": spr.flip_h,
			"sprite_height": npc.sprite_height_px(),
			"is_photographer": npc == source_tourist,
		})

	var by_influencer := source_tourist != null and is_instance_valid(source_tourist) and source_tourist.tourist_type == "influencer"
	var loc_title := _describe_photobomb_location(p_pos, level)
	var pose_caption: String = player.funny_pose_caption(funny_idx)
	var pose_tex: Texture2D = player.get_funny_pose_texture(funny_idx)
	var face_left := source_tourist != null and is_instance_valid(source_tourist) and source_tourist.global_position.x < p_pos.x

	photobomb_snapshots.append({
		"kind": "photobomb",
		"index": exposures,
		"floor": current_floor,
		"theme_id": level.theme_id if level != null else String(active_stage.get("theme_id", "louvre")),
		"plan_style": level.plan_style if level != null else "",
		"world_rect": cam_world_rect,
		"player_pos": p_pos,
		"player_texture": pose_tex,
		"player_flip_h": face_left,
		"funny_pose_index": funny_idx,
		"funny_pose_caption": pose_caption,
		"by_influencer": by_influencer,
		"location": loc_title,
		"title": loc_title,
		"subtitle": "%s · %s" % ["Livestream" if by_influencer else "Tourist Photo", pose_caption],
		"walls": nearby_walls,
		"artworks": nearby_artworks,
		"tourists": nearby_tourists,
	})

func _trigger_photo_feedback(sanity_lost: float) -> void:
	flash_overlay.color.a = float(game_params.feedback.flash_opacity)
	damage_tint_overlay.color.a = float(game_params.feedback.damage_tint_opacity)
	camera_shake_duration = float(game_params.feedback.camera_shake_duration)
	camera_shake_timer = camera_shake_duration
	sanity_vignette.pulse_damage()
	_spawn_photo_impact()
	_show_sanity_loss(sanity_lost)

func _spawn_photo_impact() -> void:
	var burst := IMPACT_BURST_SCRIPT.new()
	burst.name = "ImpactBurst"
	burst.z_as_relative = false
	burst.z_index = int(round(player.global_position.y)) + 50
	burst.add_to_group("impact_effects")
	add_child(burst)
	burst.global_position = player.global_position
	burst.setup(effects_rng.randi(), int(game_params.feedback.impact_particle_count))

func _show_sanity_loss(amount: float) -> void:
	if sanity_feedback_tween != null and sanity_feedback_tween.is_valid():
		sanity_feedback_tween.kill()
	sanity_feedback_label.text = "-%d SANITY" % roundi(amount)
	sanity_feedback_label.position.y = 205.0
	sanity_feedback_label.scale = Vector2(1.35, 1.35)
	sanity_feedback_label.modulate.a = 1.0
	sanity_bar.pivot_offset = sanity_bar.size * 0.5
	sanity_bar.scale = Vector2(1.08, 1.08)
	sanity_bar.modulate = Color(1.0, 0.35, 0.45)
	sanity_feedback_tween = create_tween()
	sanity_feedback_tween.set_parallel(true)
	sanity_feedback_tween.tween_property(sanity_feedback_label, "position:y", 170.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sanity_feedback_tween.tween_property(sanity_feedback_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sanity_feedback_tween.tween_property(sanity_feedback_label, "modulate:a", 0.0, 0.55).set_delay(0.15)
	sanity_feedback_tween.tween_property(sanity_bar, "scale", Vector2.ONE, 0.35)
	sanity_feedback_tween.tween_property(sanity_bar, "modulate", Color.WHITE, 0.45)

func _show_celebration_page() -> void:
	var scrapbook := CELEBRATION_SCRAPBOOK_SCRIPT.new()
	ui_layer.add_child(scrapbook)
	var next_id := (
		""
		if stage_failed
		else STAGE_CATALOG.next_stage_id(String(active_stage.get("id", "")))
	)
	scrapbook.build(
		view_size,
		active_stage,
		attractions.size(),
		exposures,
		_collect_all_art_snapshots(),
		photobomb_snapshots,
		next_id,
		advance_to_next_stage,
		func(): get_tree().reload_current_scene(),
		return_to_menu,
		stage_failed
	)
	celebration_page_root = scrapbook
	celebration_lightbox = scrapbook.lightbox
	art_photo_cards = scrapbook.art_cards
	photobomb_photo_cards = scrapbook.photobomb_cards

func _open_photo_lightbox(snap: Dictionary) -> void:
	if celebration_page_root != null and celebration_page_root.has_method("open_lightbox"):
		celebration_page_root.open_lightbox(snap)

func _update_sanity_ui() -> void:
	if sanity_label == null or player == null:
		return
	var impaired := sanity < sanity_impaired_threshold
	player.set_sanity_effect(impaired, sanity_impaired_speed_multiplier, sanity_reverse_controls)
	sanity_bar.value = maxf(sanity, 0.0)
	var sanity_int := roundi(sanity)
	if not _sanity_ui_initialized or sanity_int != _shown_sanity_int:
		_shown_sanity_int = sanity_int
		sanity_label.text = "%d" % sanity_int
	if not _sanity_ui_initialized or impaired != _shown_sanity_impaired:
		_shown_sanity_impaired = impaired
		sanity_label.add_theme_color_override("font_color", Color("#9E1B36") if impaired else Color("#686155"))
	_sanity_ui_initialized = true
	if sanity_vignette != null:
		sanity_vignette.set_sanity(sanity, sanity_maximum, sanity_impaired_threshold)

func _update_art_text() -> void:
	art_label.text = "Art %d / %d%s" % [
		_visited_count(),
		attractions.size(),
		"  ·  EXIT OPEN" if (not attractions.is_empty() and _is_exit_unlocked()) else "",
	]
	art_label.add_theme_color_override(
		"font_color",
		Color("#3E6B56") if (not attractions.is_empty() and _is_exit_unlocked()) else Color("#2E313A")
	)
