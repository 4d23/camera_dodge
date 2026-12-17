extends Node2D

const TOURIST_SCRIPT := preload("res://scripts/tourist.gd")
const IMPACT_BURST_SCRIPT := preload("res://scripts/impact_burst.gd")
const SANITY_VIGNETTE_SCRIPT := preload("res://scripts/sanity_vignette.gd")
const HAIRLINE_BAR_SCRIPT := preload("res://scripts/hairline_bar.gd")
const LOCATION_MARKER_SCRIPT := preload("res://scripts/location_marker.gd")
const ARTWORK_SCRIPT := preload("res://scripts/artwork.gd")
const MENU_SCENE_PATH := "res://menu.tscn"
const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const SERIF_ITALIC_FONT := preload("res://assets/fonts/LibreBaskerville-Italic.ttf")
const STAGE_CATALOG := preload("res://scripts/stage_catalog.gd")
const BROCHURE_TEXTURE := preload(
	"res://assets/scene_reference/museum-trifold-brochure-template-design.png"
)
const GAME_PARAMS_PATH := "res://config/game_params.json"
const WORLD_SIZE := Vector2(2400, 1800)
const MOVEMENT_AREA := Rect2(80, 110, 2240, 1580)
const STAIRS_INTERACTION_RADIUS := 55.0
const EXIT_INTERACTION_RADIUS := 60.0
const MAP_PICKUP_MARGIN := 55.0
const STAIR_COOLDOWN_DURATION := 1.5
const FLOOR_CHANGE_OFFSET := Vector2(0, 75)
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

var view_size: Vector2
var start_position := Vector2.ZERO
# Centre of the no-spawn safe zone for the current crowd. This is the entrance
# on the first spawn and the player's arrival point after taking the stairs.
var crowd_safe_position := Vector2.ZERO
var exit_position := Vector2.ZERO
var exit_floor := 0
var stairs_position := Vector2.ZERO
var active_stage: Dictionary = {}
var allowed_floors: Array[int] = [0, 1]
var newly_unlocked_stage: Dictionary = {}
var menu_button: Button
var attractions: Array[Dictionary] = []
var game_params: Dictionary = {}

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

var player: CharacterBody2D
var player_camera: Camera2D
var exposures := 0
var sanity: float
var game_over := false
var status_label: Label
var sanity_label: Label
var sanity_bar: Range
var flash_overlay: ColorRect
var damage_tint_overlay: ColorRect
var sanity_vignette: Control
var sanity_feedback_label: Label
var sanity_feedback_tween: Tween
var camera_shake_timer := 0.0
var camera_shake_duration := 0.0
var effects_rng := RandomNumberGenerator.new()
var camera_exposure_bar: Range
var camera_warning_label: Label
var camera_warning_card: Panel
var visited_attractions: Array[bool] = []
var artwork_view_progress: Array[float] = []
var ui_layer: CanvasLayer
var hud_card: Panel
var art_label: Label
var floor_label: Label
var minimap: MuseumMinimap
var has_map := false
var collectible_popup: PanelContainer
var collectible_texture: TextureRect
var collectible_name: Label
var collectible_tween: Tween
var energy_bar: Range
var energy_value_label: Label
var coin_label: Label
var coin_icon: Label
var shop_card: Panel
var shop_prompt: Label
var water_progress_bar: Range
var water_shop: Node2D
var ice_cream_shop: Node2D
var coins := 0
var shop_purchase_progress := 0.0
var shop_purchase_available := true
var active_shop := ""
var current_floor := 0
var stair_cooldown := 0.0
var crowd_nodes: Array[Node] = []
var tourist_navigation: AStarGrid2D

func _ready() -> void:
	effects_rng.randomize()
	view_size = get_viewport_rect().size
	if not _load_game_params():
		return
	_load_scene_layout()
	_find_shops()
	visited_attractions.resize(attractions.size())
	visited_attractions.fill(false)
	artwork_view_progress.resize(attractions.size())
	artwork_view_progress.fill(0.0)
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
	allowed_floors = [0, 1]
	current_floor = 0
	exit_floor = 0
	if active_stage.is_empty():
		return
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
	# The entrance must begin outside every camera and child detection range,
	# even if a smaller exclusion is accidentally configured later.
	var longest_initial_range := float(game_params.tourist.view_radius)
	for type_config in game_params.tourist_types.values():
		longest_initial_range = maxf(
			longest_initial_range,
			float(type_config.get("view_radius", 0.0))
		)
		longest_initial_range = maxf(
			longest_initial_range,
			float(type_config.get("dash_detection_radius", 0.0))
		)
	start_exclusion_radius = maxf(start_exclusion_radius, longest_initial_range + 40.0)
	attraction_exclusion_radius = float(crowd.artwork_exclusion_radius)
	exit_exclusion_radius = float(crowd.exit_exclusion_radius)

func _load_scene_layout() -> void:
	_replace_stage_levels()
	var l0_stairs := $Level0/Markers/Stairs as Node2D
	var l1_stairs := $Level1/Markers/Stairs as Node2D
	var can_use_stairs := allowed_floors.size() > 1
	l0_stairs.visible = can_use_stairs

	var stage_theme := String(active_stage.get("theme_id", "louvre"))
	_apply_custom_stage_exhibits()
	$Level0.set_theme(stage_theme)
	$Level1.set_theme(stage_theme)

	if current_floor == 1 and not allowed_floors.has(0):
		# Upper-floor stage: arrive just north of the Level 1 stairwell and exit via the East Portal.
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
		exit_position = exit_marker.global_position if exit_marker != null else Vector2(2267.0, 900.0)
		exit_floor = 1
	else:
		start_position = $Level0/Markers/Entrance.global_position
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

func _build_player() -> void:
	player = CharacterBody2D.new()
	player.position = start_position
	player.set_script(load("res://scripts/player.gd"))
	player.configure(game_params.get("player", {}))
	add_child(player)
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
	player_camera.limit_right = int(WORLD_SIZE.x)
	player_camera.limit_bottom = int(WORLD_SIZE.y)
	player.add_child(player_camera)

func _find_shops() -> void:
	_find_current_level_shops()
	coins = int(game_params.shop.starting_coins)

func _find_current_level_shops() -> void:
	# Each floor may have its own shops (or none) under its Walls node.
	var level := _current_level()
	water_shop = level.get_node_or_null("Walls/WaterShop") as Node2D
	ice_cream_shop = level.get_node_or_null("Walls/IceCreamShop") as Node2D

func _editorial_card_style(alpha := 0.92) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.965, 0.949, 0.914, alpha)
	style.border_color = Color("#BEB5A5")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.18, 0.16, 0.13, 0.10)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	return style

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
	label.add_theme_font_override("font", SERIF_ITALIC_FONT if italic else SERIF_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 20
	add_child(ui_layer)

	# Top-left archival museum-catalogue HUD card.
	hud_card = Panel.new()
	hud_card.name = "HudCard"
	hud_card.position = Vector2(18, 16)
	hud_card.size = Vector2(424, 152)
	hud_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_card.add_theme_stylebox_override("panel", _editorial_card_style(0.92))
	ui_layer.add_child(hud_card)

	var title := Label.new()
	if not active_stage.is_empty():
		title.text = "%s · %s" % [active_stage.get("city", "World Tour"), active_stage.title]
	else:
		title.text = "Camera Dodging · Louvre"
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
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_override("font", SERIF_FONT)
	menu_button.add_theme_font_size_override("font_size", 11)
	menu_button.add_theme_color_override("font_color", Color("#4D463C"))
	menu_button.add_theme_color_override("font_hover_color", Color("#7F2337"))
	var menu_btn_style := StyleBoxFlat.new()
	menu_btn_style.bg_color = Color(0.93, 0.90, 0.85, 0.9)
	menu_btn_style.border_color = Color("#C4BAA9")
	menu_btn_style.set_border_width_all(1)
	menu_btn_style.set_corner_radius_all(3)
	var menu_btn_hover := menu_btn_style.duplicate() as StyleBoxFlat
	menu_btn_hover.border_color = Color("#8C3B4A")
	menu_button.add_theme_stylebox_override("normal", menu_btn_style)
	menu_button.add_theme_stylebox_override("hover", menu_btn_hover)
	menu_button.add_theme_stylebox_override("pressed", menu_btn_hover)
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
	minimap.position = Vector2(view_size.x - 254.0, 16.0)
	minimap.size = Vector2(236.0, 192.0)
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
	status_label.text = "Explore, visit art, then find the EXIT"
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
	shop_card.add_theme_stylebox_override("panel", _editorial_card_style(0.94))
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
	camera_warning_card.add_theme_stylebox_override("panel", _editorial_card_style(0.94))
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
	var panel_style := _editorial_card_style(0.96)
	panel_style.border_color = Color("#B8A171")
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
	crowd_safe_position = player.global_position if player != null else start_position
	crowd_count = _crowd_count_for_current_floor()
	tourist_navigation = _build_tourist_navigation()
	var rng := RandomNumberGenerator.new()
	var configured_seed := int(game_params.crowd.get("seed", -1))
	if configured_seed >= 0:
		# Offset by floor so each floor is reproducible but visually distinct.
		rng.seed = configured_seed + current_floor
	else:
		rng.randomize()
	var attraction_positions := PackedVector2Array()
	for attraction in attractions:
		if attraction.floor == current_floor:
			attraction_positions.append(attraction.position)
	var positions: Array[Vector2] = []
	var elderly_members_left := 0
	var elderly_member_index := 0
	var elderly_group_anchor := Vector2.ZERO
	var elderly_group_direction := Vector2.LEFT
	var elderly_group_seed := 0
	var elderly_guide: CameraTourist
	var elderly_previous_member: CameraTourist
	var regulars_spawned := 0
	var minimum_regulars := int(game_params.crowd.get("minimum_regular_photographers", 0))
	for index in crowd_count:
		var elderly_params: Dictionary = game_params.tourist_types.elderly
		var elderly_minimum_size := int(elderly_params.get("group_size_min", elderly_params.group_size))
		var remaining_slots := crowd_count - index
		var regulars_needed := maxi(minimum_regulars - regulars_spawned, 0)
		var has_room_for_full_group := remaining_slots - elderly_minimum_size >= regulars_needed
		var must_spawn_regular := elderly_members_left <= 0 and remaining_slots <= regulars_needed
		var tourist_type := "elderly" if elderly_members_left > 0 else "regular"
		if elderly_members_left <= 0 and not must_spawn_regular:
			tourist_type = _pick_tourist_type(rng, has_room_for_full_group)
		var spawn_position: Vector2
		var tourist_seed := rng.randi()
		if tourist_type == "elderly":
			if elderly_members_left <= 0:
				var available_group_slots := remaining_slots - regulars_needed
				elderly_members_left = _sample_elderly_group_size(rng, elderly_params, available_group_slots)
				elderly_member_index = 0
				var group_layout := _sample_elderly_group_layout(rng, positions, elderly_members_left, 36.0)
				elderly_group_anchor = group_layout.anchor
				elderly_group_direction = group_layout.direction
				elderly_group_seed = rng.randi()
			spawn_position = elderly_group_anchor + elderly_group_direction * 36.0 * elderly_member_index
			tourist_seed = elderly_group_seed
			elderly_member_index += 1
			elderly_members_left -= 1
		else:
			spawn_position = _sample_crowd_position(rng, positions)
		if tourist_type == "regular":
			regulars_spawned += 1
		positions.append(spawn_position)
		var tourist := TOURIST_SCRIPT.new()
		crowd_nodes.append(tourist)
		tourist.position = spawn_position
		var is_tour_guide := tourist_type == "elderly" and elderly_member_index == 1
		var spawn_config := {
			"player": player,
			"attractions": attraction_positions,
			"seed": tourist_seed,
			"bounds": Rect2(80, 110, 2240, 1580),
			"walls": _current_level().wall_rects(),
			"params": game_params.tourist,
			"archetype": tourist_type,
			"outfit_set": String(active_stage.get("outfit_set", "")),
			"type_params": game_params.tourist_types[tourist_type],
			"is_tour_guide": is_tour_guide,
			"group_guide": elderly_guide,
			"previous_group_member": elderly_previous_member,
			"crowd": crowd_nodes,
			"navigation": tourist_navigation
		}
		tourist.setup(spawn_config)
		if is_tour_guide:
			elderly_guide = tourist
			elderly_previous_member = tourist
		elif tourist_type == "elderly":
			elderly_previous_member = tourist
		tourist.photographed.connect(_on_photographed)
		add_child(tourist)

func _crowd_count_for_current_floor() -> int:
	var usable_area := MOVEMENT_AREA.size.x * MOVEMENT_AREA.size.y
	for wall: Rect2 in _current_level().wall_rects():
		var covered_area := MOVEMENT_AREA.intersection(wall)
		usable_area -= covered_area.size.x * covered_area.size.y
	var density := float(game_params.crowd.tourists_per_100k_pixels)
	return maxi(roundi(maxf(usable_area, 0.0) / 100000.0 * density), 0)

func _build_tourist_navigation() -> AStarGrid2D:
	var cell_size := float(game_params.tourist.pathfinding_cell_size)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(
		0,
		0,
		ceili(MOVEMENT_AREA.size.x / cell_size),
		ceili(MOVEMENT_AREA.size.y / cell_size)
	)
	grid.cell_size = Vector2(cell_size, cell_size)
	grid.offset = MOVEMENT_AREA.position + Vector2.ONE * cell_size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var clearance := float(game_params.tourist.pathfinding_clearance)
	var walls := _current_level().wall_rects()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var cell := Vector2i(x, y)
			var point := grid.get_point_position(cell)
			for wall: Rect2 in walls:
				if wall.grow(clearance).has_point(point):
					grid.set_point_solid(cell)
					break
	return grid

func _sample_elderly_group_size(rng: RandomNumberGenerator, elderly_params: Dictionary, available_slots: int) -> int:
	var mean := float(elderly_params.group_size)
	var standard_deviation := float(elderly_params.get("group_size_stddev", 0.0))
	var minimum_size := int(elderly_params.get("group_size_min", maxi(roundi(mean), 1)))
	var maximum_size := mini(int(elderly_params.get("group_size_max", roundi(mean))), available_slots)
	if maximum_size <= minimum_size:
		return maxi(minimum_size, mini(maximum_size, available_slots))
	# Box-Muller transform converts two uniform samples into a normal sample.
	var uniform_a := maxf(rng.randf(), 0.000001)
	var uniform_b := rng.randf()
	var normal_sample := sqrt(-2.0 * log(uniform_a)) * cos(TAU * uniform_b)
	return clampi(roundi(mean + normal_sample * standard_deviation), minimum_size, maximum_size)

func _sample_elderly_group_layout(
	rng: RandomNumberGenerator,
	existing_positions: Array[Vector2],
	group_size: int,
	spacing: float
) -> Dictionary:
	for attempt in 80:
		var anchor := _sample_crowd_position(rng, existing_positions)
		var base_angle := rng.randf_range(0.0, TAU)
		# Try several orientations at the same anchor before sampling a new one.
		for direction_index in 8:
			var direction := Vector2.from_angle(base_angle + direction_index * TAU / 8.0)
			if _elderly_line_fits(anchor, direction, group_size, spacing, existing_positions):
				return {"anchor": anchor, "direction": direction}
	# The map has ample open space, so this should only be reached with invalid
	# level geometry. Keep the fallback together instead of flipping individuals.
	return {"anchor": _sample_crowd_position(rng, existing_positions), "direction": Vector2.LEFT}

func _elderly_line_fits(
	anchor: Vector2,
	direction: Vector2,
	group_size: int,
	spacing: float,
	existing_positions: Array[Vector2]
) -> bool:
	# Check the continuous line as well as member centers so a thin wall cannot
	# slip through a gap between two tourists.
	var line_length := spacing * maxi(group_size - 1, 0)
	var sample_count := maxi(ceili(line_length / 10.0), 1)
	for sample_index in sample_count + 1:
		if _inside_wall(anchor + direction * line_length * sample_index / sample_count):
			return false
	for member_index in group_size:
		var point := anchor + direction * spacing * member_index
		if point.x < 110.0 or point.x > WORLD_SIZE.x - 110.0 or point.y < 140.0 or point.y > WORLD_SIZE.y - 140.0:
			return false
		if _inside_wall(point):
			return false
		var is_in_protected_area := (
			point.distance_to(crowd_safe_position) < start_exclusion_radius
			or point.distance_to(exit_position) < exit_exclusion_radius
		)
		if is_in_protected_area:
			return false
		for destination in attractions:
			if destination.floor == current_floor and point.distance_to(destination.position) < attraction_exclusion_radius:
				return false
		for other_position in existing_positions:
			if point.distance_to(other_position) < minimum_crowd_spacing:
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

func _sample_crowd_position(rng: RandomNumberGenerator, existing_positions: Array[Vector2]) -> Vector2:
	var candidate := Vector2(crowd_safe_position.x + start_exclusion_radius, crowd_safe_position.y)
	var valid_fallback := candidate
	for attempt in 100:
		# Higher bias values shift more of the crowd toward an attraction.
		var progress := 1.0 - pow(rng.randf(), artwork_density_bias)
		var floor_attractions := attractions.filter(func(item): return item.floor == current_floor)
		var attraction: Dictionary = floor_attractions[rng.randi_range(0, floor_attractions.size() - 1)]
		candidate = crowd_safe_position.lerp(attraction.position, progress)
		candidate += Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(80.0, 330.0)
		candidate.x = clampf(candidate.x, 110.0, WORLD_SIZE.x - 110.0)
		candidate.y = clampf(candidate.y, 140.0, WORLD_SIZE.y - 140.0)
		# Entrance and destination are hard no-spawn zones.
		if candidate.distance_to(crowd_safe_position) < start_exclusion_radius:
			continue
		if candidate.distance_to(exit_position) < exit_exclusion_radius or _inside_wall(candidate):
			continue
		var inside_attraction := false
		for destination in attractions:
			if destination.floor != current_floor:
				continue
			if candidate.distance_to(destination.position) < attraction_exclusion_radius:
				inside_attraction = true
				break
		if inside_attraction:
			continue
		valid_fallback = candidate
		var has_enough_space := true
		for other_position in existing_positions:
			if candidate.distance_to(other_position) < minimum_crowd_spacing:
				has_enough_space = false
				break
		if has_enough_space:
			return candidate
	return valid_fallback

func _inside_wall(point: Vector2) -> bool:
	for wall in _current_level().wall_rects():
		if wall.grow(20.0).has_point(point):
			return true
	return false

func _process(delta: float) -> void:
	_update_feedback_effects(delta)
	stair_cooldown = maxf(stair_cooldown - delta, 0.0)
	if not game_over:
		sanity = minf(sanity + sanity_recovery_per_second * delta, sanity_maximum)
	_update_sanity_ui()
	_update_energy_ui()
	_update_camera_warning_ui()
	if game_over:
		return
	_check_map_pickup()
	_update_shops(delta)
	_update_artwork_visits(delta)
	_check_level_transitions()

func _update_feedback_effects(delta: float) -> void:
	flash_overlay.color.a = move_toward(
		flash_overlay.color.a,
		0.0,
		delta * float(game_params.feedback.flash_fade_per_second)
	)
	damage_tint_overlay.color.a = move_toward(
		damage_tint_overlay.color.a,
		0.0,
		delta * float(game_params.feedback.damage_tint_fade_per_second)
	)
	_update_camera_shake(delta)

func _update_camera_shake(delta: float) -> void:
	if player_camera == null:
		return
	if camera_shake_timer <= 0.0:
		var return_speed := float(game_params.feedback.camera_shake_strength) * 8.0
		player_camera.offset = player_camera.offset.move_toward(Vector2.ZERO, delta * return_speed)
		return
	camera_shake_timer = maxf(camera_shake_timer - delta, 0.0)
	var remaining_ratio := camera_shake_timer / maxf(camera_shake_duration, 0.001)
	var strength := float(game_params.feedback.camera_shake_strength) * remaining_ratio * remaining_ratio
	player_camera.offset = Vector2.from_angle(effects_rng.randf_range(0.0, TAU)) * strength

func _update_artwork_visits(delta: float) -> void:
	for index in attractions.size():
		if visited_attractions[index]:
			continue
		var artwork_node: MuseumArtwork = attractions[index].node
		var is_viewing: bool = (
			attractions[index].floor == current_floor
			and artwork_node.contains_world_point(player.global_position)
		)
		if is_viewing:
			artwork_view_progress[index] += delta
			var remaining := maxf(artwork_view_duration - artwork_view_progress[index], 0.0)
			artwork_node.set_view_progress(
				artwork_view_progress[index] / artwork_view_duration,
				remaining
			)
			status_label.text = "Viewing %s… %.1fs" % [attractions[index].name, remaining]
			if artwork_view_progress[index] >= artwork_view_duration:
				_complete_artwork_visit(index, artwork_node)
		else:
			artwork_view_progress[index] = 0.0
			artwork_node.set_view_progress(0.0, 0.0)

func _complete_artwork_visit(index: int, artwork_node: MuseumArtwork) -> void:
	visited_attractions[index] = true
	artwork_node.set_view_progress(0.0, 0.0)
	artwork_node.set_visited(true)
	STAGE_CATALOG.record_discovery(String(attractions[index].name))
	_show_collectible(artwork_node.artwork_texture, attractions[index].name)
	status_label.text = "%s visited!" % attractions[index].name
	_update_art_text()

func _check_level_transitions() -> void:
	if (
		allowed_floors.size() > 1
		and player.position.distance_to(stairs_position) < STAIRS_INTERACTION_RADIUS
		and stair_cooldown <= 0.0
	):
		_switch_floor()
	if (
		current_floor == exit_floor
		and player.position.distance_to(exit_position) < EXIT_INTERACTION_RADIUS
	):
		_complete_game()

func _complete_game() -> void:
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
	if player != null and player.has_method("set_camera_threat"):
		player.set_camera_threat(tracked_progress if tracked_camera != null else 0.0)
	var source := tracked_camera if tracked_camera != null else cooling_camera
	var progress := tracked_progress if tracked_camera != null else cooling_progress
	var show_warning := source != null and progress > 0.01
	camera_exposure_bar.visible = show_warning
	camera_warning_label.visible = show_warning
	if camera_warning_card != null:
		camera_warning_card.visible = show_warning
	if not show_warning:
		return
	camera_exposure_bar.value = progress
	camera_exposure_bar.fill_color = Color("#5a7399").lerp(Color("#9e1938"), progress)
	if tracked_camera == null:
		camera_warning_label.text = "Camera lost you · exposure cooling"
		camera_warning_label.add_theme_color_override("font_color", Color("#5B636E"))
		return
	camera_warning_label.add_theme_color_override("font_color", Color("#8A1A32"))
	var screen_position := get_viewport().get_canvas_transform() * source.global_position
	var safe_screen_rect := Rect2(Vector2.ZERO, view_size)
	if safe_screen_rect.has_point(screen_position):
		camera_warning_label.text = "In camera frame · find cover"
	else:
		var direction := player.global_position.direction_to(source.global_position)
		camera_warning_label.text = "Off-screen camera %s · find cover" % [
			_direction_arrow(direction)
		]

func _direction_arrow(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "→" if direction.x > 0.0 else "←"
	return "↓" if direction.y > 0.0 else "↑"

func _update_energy_ui() -> void:
	if player == null or energy_bar == null:
		return
	energy_bar.value = player.energy
	energy_value_label.text = "%d / %d" % [roundi(player.energy), roundi(player.maximum_energy)]
	coin_label.text = "%d" % coins

func _update_shops(delta: float) -> void:
	var shop_kind := ""
	if water_shop != null and water_shop.player_is_next_to(player.global_position):
		shop_kind = "water"
	elif ice_cream_shop != null and ice_cream_shop.player_is_next_to(player.global_position):
		shop_kind = "ice_cream"
	if shop_card != null:
		shop_card.visible = shop_kind != ""
	shop_prompt.visible = shop_kind != ""
	water_progress_bar.visible = shop_kind != ""
	if shop_kind == "":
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
	for wall in _current_level().get_node("Walls").get_children():
		var stype := String(wall.get("structure_type"))
		if stype != "registration_desk" and stype != "information_kiosk":
			continue
		if not wall.world_rect().grow(MAP_PICKUP_MARGIN).has_point(player.global_position):
			continue
		if stype == "registration_desk":
			STAGE_CATALOG.record_discovery("SPOT_REGISTRATION_DESK")
		elif stype == "information_kiosk":
			STAGE_CATALOG.record_discovery("SPOT_INFO_KIOSK")
		if not has_map:
			has_map = true
			minimap.visible = true
			_show_collectible(BROCHURE_TEXTURE, "INFORMATION BROCHURE")
			status_label.text = "Museum map collected!"

func _switch_floor() -> void:
	STAGE_CATALOG.record_discovery("SPOT_GRAND_STAIRCASE")
	_current_level().set_active(false)
	current_floor = 1 - current_floor
	_current_level().set_active(true)
	stairs_position = _current_level().get_node("Markers/Stairs").global_position
	_find_current_level_shops()
	stair_cooldown = STAIR_COOLDOWN_DURATION
	player.position += FLOOR_CHANGE_OFFSET
	floor_label.text = "Level %d" % current_floor
	minimap.set_level(_current_level(), current_floor)
	status_label.text = "Entered Level %d" % current_floor
	for tourist in crowd_nodes:
		if is_instance_valid(tourist):
			tourist.queue_free()
	crowd_nodes.clear()
	_spawn_crowd()

func _current_level() -> MuseumLevel:
	return get_node("Level%d" % current_floor) as MuseumLevel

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
	if key == KEY_ESCAPE or (game_over and key == KEY_M):
		return_to_menu()
	elif game_over and key == KEY_R:
		get_tree().reload_current_scene()
	elif game_over and key in [KEY_N, KEY_ENTER, KEY_KP_ENTER]:
		if not active_stage.is_empty() and STAGE_CATALOG.next_stage_id(String(active_stage.id)) != "":
			advance_to_next_stage()

func _on_photographed() -> void:
	if game_over or player.invulnerable:
		return
	exposures += 1
	var previous_sanity := sanity
	sanity = maxf(sanity - sanity_photo_loss, sanity_minimum)
	player.hit()
	_trigger_photo_feedback(previous_sanity - sanity)
	_update_sanity_ui()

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
	burst.setup(
		effects_rng.randi(),
		int(game_params.feedback.impact_particle_count)
	)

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
	sanity_feedback_tween.tween_property(
		sanity_feedback_label,
		"position:y",
		170.0,
		0.7
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sanity_feedback_tween.tween_property(
		sanity_feedback_label,
		"scale",
		Vector2.ONE,
		0.35
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sanity_feedback_tween.tween_property(
		sanity_feedback_label,
		"modulate:a",
		0.0,
		0.55
	).set_delay(0.15)
	sanity_feedback_tween.tween_property(sanity_bar, "scale", Vector2.ONE, 0.35)
	sanity_feedback_tween.tween_property(sanity_bar, "modulate", Color.WHITE, 0.45)

func _show_celebration_page() -> void:
	var page := ColorRect.new()
	page.color = Color("#F3EEE3")
	page.size = view_size
	ui_layer.add_child(page)

	var frame := Panel.new()
	frame.position = Vector2(72.0, 56.0)
	frame.size = view_size - Vector2(144.0, 112.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.975, 0.961, 0.929, 0.85)
	frame_style.border_color = Color("#BFA97A")
	frame_style.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", frame_style)
	page.add_child(frame)

	var kicker := Label.new()
	if not active_stage.is_empty():
		kicker.text = "%s  ·  %s — %s" % [
			String(active_stage.get("city", "WORLD TOUR")).to_upper(),
			active_stage.numeral,
			String(active_stage.title).to_upper(),
		]
	else:
		kicker.text = "MUSÉE DU LOUVRE  ·  CATALOGUE NOTE"
	kicker.position = Vector2(0, 145)
	kicker.size = Vector2(view_size.x, 28)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(kicker, 13, Color("#8A7346"))
	page.add_child(kicker)

	var heading := Label.new()
	heading.text = "Exhibition Visit Complete"
	heading.position = Vector2(0, 185)
	heading.size = Vector2(view_size.x, 60)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(heading, 38, Color("#22252D"))
	page.add_child(heading)

	var rule := ColorRect.new()
	rule.color = Color("#C9B894")
	rule.position = Vector2((view_size.x - 160.0) * 0.5, 260.0)
	rule.size = Vector2(160.0, 1.5)
	page.add_child(rule)

	var summary := Label.new()
	summary.text = "Works viewed: %d of %d\nCamera exposures: %d" % [_visited_count(), attractions.size(), exposures]
	summary.position = Vector2(0, 290)
	summary.size = Vector2(view_size.x, 82)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(summary, 22, Color("#3E3A33"))
	page.add_child(summary)

	var result := Label.new()
	result.position = Vector2(0, 398)
	result.size = Vector2(view_size.x, 54)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if exposures == 0:
		result.text = "A Quiet Walk — Untouched by Every Lens"
		_style_serif_label(result, 25, Color("#3E6B56"), true)
	else:
		result.text = "You reached the exit, caught in %d tourist frame%s." % [
			exposures,
			"" if exposures == 1 else "s",
		]
		_style_serif_label(result, 24, Color("#7F2337"), true)
	page.add_child(result)

	if not newly_unlocked_stage.is_empty():
		var unlock_banner := Label.new()
		unlock_banner.name = "UnlockedStageBanner"
		unlock_banner.text = "✦  New Route Unlocked: %s · %s  ✦" % [
			newly_unlocked_stage.numeral,
			newly_unlocked_stage.title,
		]
		unlock_banner.position = Vector2(0, 468)
		unlock_banner.size = Vector2(view_size.x, 36)
		unlock_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_serif_label(unlock_banner, 16, Color("#8C6D32"))
		page.add_child(unlock_banner)

	var button_row := HBoxContainer.new()
	button_row.position = Vector2(0, view_size.y - 220.0)
	button_row.size = Vector2(view_size.x, 48.0)
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 18)
	page.add_child(button_row)

	var next_id := STAGE_CATALOG.next_stage_id(String(active_stage.get("id", "")))
	if next_id != "":
		button_row.add_child(_make_celebration_button("Next Stage → (N)", true, advance_to_next_stage))
	button_row.add_child(_make_celebration_button("Replay Stage (R)", next_id == "", func(): get_tree().reload_current_scene()))
	button_row.add_child(_make_celebration_button("Stage Menu (Esc)", false, return_to_menu))

	var restart_hint := Label.new()
	restart_hint.text = "Shortcuts:  %sR to replay   ·   Esc for Stage Menu" % ["N / Enter for Next Stage   ·   " if next_id != "" else ""]
	restart_hint.position = Vector2(0, view_size.y - 140.0)
	restart_hint.size = Vector2(view_size.x, 32)
	restart_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif_label(restart_hint, 13, Color("#6A6255"))
	page.add_child(restart_hint)

func _make_celebration_button(label_text: String, primary: bool, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(210.0, 46.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", SERIF_FONT)
	btn.add_theme_font_size_override("font_size", 14)
	var normal := StyleBoxFlat.new()
	normal.set_corner_radius_all(3)
	if primary:
		normal.bg_color = Color("#7E2E3E")
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#94374A")
		btn.add_theme_color_override("font_color", Color("#F8F4EC"))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
	else:
		normal.bg_color = Color("#F5EFE3")
		normal.border_color = Color("#B5AA97")
		normal.set_border_width_all(1)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.border_color = Color("#7E2E3E")
		btn.add_theme_color_override("font_color", Color("#2C3038"))
		btn.add_theme_color_override("font_hover_color", Color("#7E2E3E"))
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
	btn.pressed.connect(callback)
	return btn

func _update_sanity_ui() -> void:
	if sanity_label == null or player == null:
		return
	var impaired := sanity < sanity_impaired_threshold
	player.set_sanity_effect(impaired, sanity_impaired_speed_multiplier, sanity_reverse_controls)
	sanity_bar.value = maxf(sanity, 0.0)
	sanity_label.text = "%d" % roundi(sanity)
	sanity_label.add_theme_color_override("font_color", Color("#9E1B36") if impaired else Color("#686155"))
	if sanity_vignette != null:
		sanity_vignette.set_sanity(sanity, sanity_maximum, sanity_impaired_threshold)

func _update_art_text() -> void:
	art_label.text = "Art %d / %d" % [_visited_count(), attractions.size()]
