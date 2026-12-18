class_name CameraTourist
extends Node2D

signal photographed

enum CameraState { TRAVEL, AIM, FLASH, COOLDOWN }

const BODY_FOOT_OFFSET := 16.0
const ADULT_COLLISION_RADIUS := 14.0
const KID_COLLISION_RADIUS := 11.0
const PLAYER_FOOT_RADIUS := 17.0
const WALL_CLEARANCE := 18.0
const CONE_ARC_SEGMENTS := 24
const CROWD_ATTRACTION_RADIUS_SQ := 175.0 * 175.0

# Camera cones use cool slate and plum so they never blend into the player's
# mustard coat, and shift to wine red as a camera locks on.
const CAMERA_CONE_IDLE_COLOR := Color(0.22, 0.42, 0.7, 0.24)
const CAMERA_CONE_VIDEO_COLOR := Color(0.6, 0.24, 0.62, 0.26)
const CAMERA_CONE_LOCKED_COLOR := Color(0.62, 0.08, 0.2, 0.5)
const CAMERA_CONE_FLASH_COLOR := Color(0.7, 0.06, 0.18, 0.58)
const BODY_COLORS := {
	"regular": Color("#5b6ee1"),
	"kid": Color("#ff8c42"),
	"influencer": Color("#ed5db1"),
	"elderly": Color("#758c72"),
	"drunk_orca": Color("#2A3542"),
}

# On-screen height of each archetype's pose art (world pixels).
const SPRITE_HEIGHTS := {
	"regular": 80.0,
	"kid": 62.0,
	"influencer": 84.0,
	"guide": 100.0,
	"elderly": 76.0,
	"drunk_orca": 96.0,
}
const ARCTIC_SPRITE_HEIGHTS := {
	"regular": 144.0,
	"kid": 58.0,
	"influencer": 158.0,
	"guide": 144.0,
	"elderly": 106.0,
	"drunk_orca": 98.0,
}
const SPRITE_FOOT_PADDING := 6.0
const WALK_CYCLES := {
	"front": ["walk", "front", "walk", "front"],
	"side": ["side_a", "side_b", "side_c", "side_d"],
	"back": ["back_a", "back", "back_b", "back"],
}
const WALK_STRIDES := {"kid": 15.0, "elderly": 9.0}
const DEFAULT_WALK_STRIDE := 11.0
const POSE_NAMES := {
	"regular": ["front", "back", "side", "walk", "aim_front", "aim_side"],
	"kid": ["front", "back", "side", "walk", "sprint", "bump"],
	"influencer": ["front", "back", "side", "walk", "film_front", "film_side"],
	"guide": ["front", "back", "side", "walk", "flag", "point"],
	"elderly": ["front", "back", "side", "walk", "shuffle", "look"],
	"drunk_orca": ["front", "back", "side", "walk", "aim_front", "aim_side"],
}
static var pose_texture_cache: Dictionary = {}

# --- World & Configuration State ---
var player: CharacterBody2D
var attractions: PackedVector2Array
var attraction_weights := PackedFloat32Array()
var visited_exhibits: Array[int] = []
var crowd_recheck_timer := 1.1
var bounds := Rect2(55, 105, 1042, 485)
var walls: Array = []:
	set(value):
		walls = value
		_rebuild_padded_walls()
var params: Dictionary = {}
var type_params: Dictionary = {}
var tourist_type := "regular"
var outfit_set := ""
var crowd: Array = []
var navigation: AStarGrid2D

# --- Movement & Pathfinding State ---
var velocity := Vector2.ZERO
var desired_velocity := Vector2.ZERO
var walking_speed := 0.0
var avoidance_timer := 0.0
var destination := Vector2.ZERO
var destination_index := -1
var travel_path := PackedVector2Array()
var travel_path_index := 0

# --- Camera & Archetype Behavior State ---
var state := CameraState.TRAVEL
var timer := 0.0
var travel_photo_timer := 0.0
var photo_at_destination := false
var aim_angle := 0.0
var aim_target_angle := 0.0
var aim_retarget_timer := 0.0
var view_radius := 200.0
var fov_degrees := 100.0
var exposure_progress := 0.0
var is_tracking_player := false
var video_hit_timer := 0.0
var gimbal_sweep_clock := 0.0
var gimbal_sweep_speed := 0.95
var alert_timer := 0.0
var alert_focus_point := Vector2.ZERO

var collision_cooldown := 0.0
var kid_dash_timer := 0.0
var kid_dash_cooldown_timer := 0.0
var kid_dash_direction := Vector2.ZERO
var kid_pause_timer := 0.0

var hangout_anchor := Vector2.ZERO
var orca_pause_timer := 0.0
var orca_sway_clock := 0.0

var is_tour_guide := false
var is_cluster_anchor := false
var is_lecturing := false
var lecture_timer := 0.0
var group_guide: Node2D
var previous_group_member: Node2D
var group_slot_index := 0
var group_member_total := 1
var cluster_back_distance := 42.0
var cluster_side_offset := 0.0
var lecture_arc_angle := 0.0
var lecture_arc_radius := 112.0
var cluster_wander_clock := 0.0
var path_history: Array[Vector2] = []
var follower_recovery_path := PackedVector2Array()
var follower_recovery_index := 0
var follower_stuck_timer := 0.0

# --- Physics & Visual Nodes ---
var rng := RandomNumberGenerator.new()
var body_color := Color("#5b6ee1")
var body_collider: StaticBody2D
var line_barrier: StaticBody2D
var under_layer: Node2D
var character_sprite: Sprite2D
var current_pose := "front"
var walk_distance := 0.0

# --- Cached Runtime Hot-Path Fields ---
var _typed_walls: Array[Rect2] = []
var _padded_walls: Array[Rect2] = []
var _wall_candidates: Array[Rect2] = []
var _checked_aim_target := INF
var _checked_aim_sightline := INF
var _art_kind := "regular"
var _is_orca := false
var _is_kid := false
var _is_elderly := false
var _takes_photos := true
var _takes_video := false
var _has_knockback_contact := false
var _sprite_height := 80.0
var _walk_stride := DEFAULT_WALK_STRIDE
var _half_fov_rad := deg_to_rad(50.0)
var _separation_radius := 42.0
var _separation_strength := 34.0
var _arrival_radius := 70.0
var _aim_duration := 1.25
var _flash_duration := 0.16
var _exposure_duration := 0.8
var _exposure_decay := 1.5
var _speed_min := 28.0
var _speed_max := 52.0
var _paparazzi_alert_radius_sq := 420.0 * 420.0
var _paparazzi_alert_duration := 2.6
var _track_walk_radius_sq := 305.0 * 305.0
var _track_walk_half_fov := deg_to_rad(95.0)
var _track_dash_radius_sq := 410.0 * 410.0
var _track_dash_half_fov := deg_to_rad(145.0)
var _track_dash_lock_duration := 1.85
var _applied_pose := ""
var _applied_outfit := ""
var _pose_scale_factor := 1.0
var _under_cone_was_drawn := false
var _status_was_drawn := false
var _player_collider_checked := false
var _player_has_collider_cached := false
var _cone_arc_points := PackedVector2Array()
var _cone_tri := PackedVector2Array()
var _cone_outline := PackedVector2Array()

func _init() -> void:
	_cone_arc_points.resize(CONE_ARC_SEGMENTS + 1)
	_cone_tri.resize(3)
	_cone_outline.resize(CONE_ARC_SEGMENTS + 3)

func _ready() -> void:
	z_as_relative = false
	_update_depth_z_index()
	_build_visuals()

func _process(delta: float) -> void:
	_update_depth_z_index()
	_update_pose(delta)
	_request_visual_redraws()

func _update_depth_z_index() -> void:
	var next_z := int(round(global_position.y + BODY_FOOT_OFFSET))
	if z_index != next_z:
		z_index = next_z

func _request_visual_redraws() -> void:
	var cone_active := state == CameraState.AIM or state == CameraState.FLASH
	if under_layer != null and (cone_active or _under_cone_was_drawn):
		_under_cone_was_drawn = cone_active
		under_layer.queue_redraw()
	var needs_top_draw := not _uses_sprite() or _is_orca or state == CameraState.AIM or alert_timer > 0.0
	if needs_top_draw or _status_was_drawn:
		_status_was_drawn = needs_top_draw
		queue_redraw()

func setup(config: Dictionary) -> void:
	player = config.player
	_player_collider_checked = false
	attractions = config.attractions
	attraction_weights = config.get("attraction_weights", PackedFloat32Array())
	visited_exhibits.clear()
	bounds = config.get("bounds", bounds)
	walls = config.get("walls", [])
	params = config.get("params", {})
	tourist_type = config.get("archetype", "regular")
	outfit_set = String(config.get("outfit_set", ""))
	type_params = config.get("type_params", {})
	is_tour_guide = config.get("is_tour_guide", false)
	is_cluster_anchor = bool(config.get("is_cluster_anchor", is_tour_guide))
	group_guide = config.get("group_guide")
	hangout_anchor = config.get("hangout_anchor", global_position)
	previous_group_member = config.get("previous_group_member")
	group_slot_index = int(config.get("group_slot_index", 0))
	group_member_total = maxi(int(config.get("group_member_total", 6)), 1)
	crowd = config.get("crowd", [])
	navigation = config.get("navigation")

	alert_timer = 0.0
	alert_focus_point = Vector2.ZERO
	_cache_archetype_params()
	rng.seed = int(config.get("seed", 0))
	_build_body_collider()
	cluster_wander_clock = rng.randf_range(0.0, TAU)
	gimbal_sweep_clock = rng.randf_range(0.0, TAU)
	gimbal_sweep_speed = rng.randf_range(0.75, 1.15)
	if _is_orca:
		orca_sway_clock = rng.randf_range(0.0, TAU)
	if _is_elderly and not is_cluster_anchor:
		_assign_cluster_offsets()

	body_color = BODY_COLORS.get(tourist_type, BODY_COLORS.regular)
	walking_speed = (
		rng.randf_range(_speed_min, _speed_max)
		* float(type_params.get("speed_multiplier", 1.0))
	)
	if _is_elderly and not is_cluster_anchor and is_instance_valid(group_guide):
		destination = group_guide.destination
		destination_index = group_guide.destination_index
	else:
		_choose_destination()
	travel_photo_timer = rng.randf_range(_param("travel_photo_min"), _param("travel_photo_max"))
	if _takes_video:
		state = CameraState.AIM
		_pick_camera_direction()
		aim_angle = aim_target_angle
		video_hit_timer = 0.0
	else:
		_set_travel_direction()
	path_history.clear()
	path_history.append(global_position)
	_applied_pose = ""
	if character_sprite != null:
		_set_pose(current_pose)
	if under_layer != null:
		under_layer.queue_redraw()
	queue_redraw()

func _cache_archetype_params() -> void:
	_art_kind = "guide" if is_tour_guide else (tourist_type if POSE_NAMES.has(tourist_type) else "regular")
	_is_orca = tourist_type == "drunk_orca"
	_is_kid = tourist_type == "kid"
	_is_elderly = tourist_type == "elderly"
	_takes_photos = bool(type_params.get("takes_photos", true))
	_takes_video = bool(type_params.get("takes_video", false))
	_has_knockback_contact = type_params.has("collision_radius")
	_sprite_height = (
		float(ARCTIC_SPRITE_HEIGHTS[_art_kind])
		if (outfit_set == "north_pole" and ARCTIC_SPRITE_HEIGHTS.has(_art_kind))
		else float(SPRITE_HEIGHTS.get(_art_kind, 80.0))
	)
	_walk_stride = float(WALK_STRIDES.get(_art_kind, DEFAULT_WALK_STRIDE))
	view_radius = _param("view_radius")
	fov_degrees = _param("fov_degrees")
	_half_fov_rad = deg_to_rad(fov_degrees * 0.5)
	_separation_radius = _param("separation_radius")
	_separation_strength = _param("separation_strength")
	_arrival_radius = _param("destination_arrival_radius")
	_aim_duration = _param("aim_duration")
	_flash_duration = _param("flash_duration")
	_exposure_duration = maxf(_param("exposure_duration"), 0.01)
	_exposure_decay = _param("exposure_decay_per_second")
	_speed_min = _param("speed_min")
	_speed_max = _param("speed_max")
	var alert_rad := float(params.get("paparazzi_alert_radius", 420.0))
	_paparazzi_alert_radius_sq = alert_rad * alert_rad
	_paparazzi_alert_duration = float(params.get("paparazzi_alert_duration", 2.6))
	var walk_rad := float(type_params.get("track_walk_radius", 305.0))
	_track_walk_radius_sq = walk_rad * walk_rad
	_track_walk_half_fov = deg_to_rad(float(type_params.get("track_walk_fov_degrees", 190.0)) * 0.5)
	var dash_rad := float(type_params.get("track_dash_radius", 410.0))
	_track_dash_radius_sq = dash_rad * dash_rad
	_track_dash_half_fov = deg_to_rad(float(type_params.get("track_dash_fov_degrees", 290.0)) * 0.5)
	_track_dash_lock_duration = float(type_params.get("track_dash_lock_duration", 1.85))

func _rebuild_padded_walls() -> void:
	var count := walls.size()
	_typed_walls.resize(count)
	_padded_walls.resize(count)
	_checked_aim_target = INF
	for i in count:
		var r: Rect2 = walls[i]
		_typed_walls[i] = r
		_padded_walls[i] = r.grow(WALL_CLEARANCE)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	collision_cooldown = maxf(collision_cooldown - delta, 0.0)
	avoidance_timer = maxf(avoidance_timer - delta, 0.0)
	alert_timer = maxf(alert_timer - delta, 0.0)
	if _is_kid and _update_kid_behavior(delta):
		return
	timer -= delta
	cluster_wander_clock += delta * 1.15
	if _is_orca:
		orca_sway_clock += delta * float(type_params.get("sway_frequency", 2.2))
		if _has_knockback_contact:
			_check_kid_collision()
	_update_camera_state(delta)
	_record_path_point()
	_request_visual_redraws()

## Archetype key used for sprite art (tour guides are elderly-type tourists).
func _art_type() -> String:
	if is_tour_guide:
		return "guide"
	return tourist_type if POSE_NAMES.has(tourist_type) else "regular"

static func _pose_texture(art_type: String, pose: String, city_outfit := "") -> Texture2D:
	var outfit_bucket: Dictionary
	if pose_texture_cache.has(city_outfit):
		outfit_bucket = pose_texture_cache[city_outfit]
	else:
		outfit_bucket = {}
		pose_texture_cache[city_outfit] = outfit_bucket

	var art_bucket: Dictionary
	if outfit_bucket.has(art_type):
		art_bucket = outfit_bucket[art_type]
	else:
		art_bucket = {}
		outfit_bucket[art_type] = art_bucket

	if not art_bucket.has(pose):
		var path := (
			"res://assets/tourists/%s/%s_%s.png" % [city_outfit, art_type, pose]
			if city_outfit != ""
			else "res://assets/tourists/%s_%s.png" % [art_type, pose]
		)
		if ResourceLoader.exists(path):
			art_bucket[pose] = load(path)
		elif city_outfit != "":
			var fallback := "res://assets/tourists/%s_%s.png" % [art_type, pose]
			art_bucket[pose] = load(fallback) if ResourceLoader.exists(fallback) else null
		else:
			art_bucket[pose] = null
	return art_bucket[pose]

func _build_visuals() -> void:
	under_layer = Node2D.new()
	under_layer.name = "UnderLayer"
	under_layer.show_behind_parent = true
	under_layer.draw.connect(_draw_under_layer)
	add_child(under_layer)
	character_sprite = Sprite2D.new()
	character_sprite.name = "CharacterSprite"
	character_sprite.show_behind_parent = true
	character_sprite.centered = false
	character_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(character_sprite)
	_set_pose("front")

func _update_pose(delta: float) -> void:
	if character_sprite == null:
		return
	var art := _art_kind
	var moving := velocity.length_squared() > 16.0
	var pose := ""
	var face_left := false
	var camera_up := state == CameraState.AIM or state == CameraState.FLASH
	if _is_kid:
		if kid_dash_timer > 0.0:
			pose = "sprint"
			face_left = kid_dash_direction.x < 0.0
		elif collision_cooldown > float(type_params.get("knockback_cooldown", 1.0)) - 0.45:
			pose = "bump"
	elif (art == "regular" or _is_orca) and camera_up:
		var aim_dir := Vector2.from_angle(aim_angle)
		pose = _directional_pose(aim_dir, "aim_side", "back", "aim_front")
		face_left = aim_dir.x < 0.0 and pose == "aim_side"
	elif art == "influencer" and not moving:
		var aim_dir := Vector2.from_angle(aim_angle)
		pose = _directional_pose(aim_dir, "film_side", "back", "film_front")
		face_left = aim_dir.x < 0.0 and pose == "film_side"

	if pose == "":
		if art == "guide" and is_lecturing:
			pose = "flag" if lecture_timer < 1.15 else "point"
			face_left = destination.x < global_position.x
		elif art == "elderly" and is_cluster_anchor and is_lecturing:
			pose = "look"
			face_left = destination.x < global_position.x
		elif moving:
			pose = _directional_pose(velocity, "side", "back", "front")
			face_left = velocity.x < 0.0 and pose == "side"
		elif art == "elderly" and is_instance_valid(group_guide) and (group_guide.is_lecturing or global_position.distance_squared_to(group_guide.destination) < 185.0 * 185.0):
			pose = "look"
			face_left = group_guide.destination.x < global_position.x
		elif art == "elderly" and destination_index >= 0 and global_position.distance_squared_to(destination) < 150.0 * 150.0:
			pose = "look"
		elif art == "guide" and destination_index >= 0 and global_position.distance_squared_to(destination) < 150.0 * 150.0:
			pose = "point"
			face_left = destination.x < global_position.x
		else:
			pose = "front"

	var bob := 0.0
	if moving and WALK_CYCLES.has(pose):
		walk_distance += velocity.length() * delta
		var step := int(walk_distance / _walk_stride)
		var cycle: Array = WALK_CYCLES[pose]
		var frame_pose: String = cycle[step % cycle.size()]
		if art == "guide" and pose == "front" and step % 16 == 15:
			frame_pose = "flag"
		if _pose_texture(art, frame_pose, outfit_set) != null:
			pose = frame_pose
		bob = -1.5 * absf(sin(walk_distance / _walk_stride * PI))
	else:
		walk_distance = 0.0
	_set_pose(pose, face_left, bob)

func _directional_pose(direction: Vector2, side: String, up: String, down: String) -> String:
	if absf(direction.x) > absf(direction.y) * 1.2:
		return side
	return up if direction.y < 0.0 else down

func sprite_height_px() -> float:
	var art := _art_type()
	if outfit_set == "north_pole" and ARCTIC_SPRITE_HEIGHTS.has(art):
		return float(ARCTIC_SPRITE_HEIGHTS[art])
	return float(SPRITE_HEIGHTS.get(art, 80.0))

func _set_pose(pose: String, face_left := false, bob := 0.0) -> void:
	if pose != _applied_pose or outfit_set != _applied_outfit:
		var art := _art_type()
		var texture := _pose_texture(art, pose, outfit_set)
		if texture == null:
			character_sprite.visible = false
			_applied_pose = ""
			return
		if outfit_set != _applied_outfit or _applied_pose == "":
			var height := sprite_height_px()
			var reference := _pose_texture(art, "front", outfit_set)
			var ref_height: float = reference.get_height() if reference != null else texture.get_height()
			_pose_scale_factor = height / maxf(ref_height - SPRITE_FOOT_PADDING * 2.0, 1.0)
			_applied_outfit = outfit_set
		_applied_pose = pose
		current_pose = pose
		character_sprite.visible = true
		var size := texture.get_size()
		character_sprite.texture = texture
		character_sprite.scale = Vector2.ONE * _pose_scale_factor
		character_sprite.offset = Vector2(-size.x * 0.5, -(size.y - SPRITE_FOOT_PADDING))
	character_sprite.flip_h = face_left
	character_sprite.position = Vector2(0.0, BODY_FOOT_OFFSET + bob)
	character_sprite.rotation = sin(orca_sway_clock * 0.85) * 0.045 if _is_orca else 0.0

## Top of the character's head relative to the node origin.
func _head_top() -> float:
	return BODY_FOOT_OFFSET - _sprite_height

func _uses_sprite() -> bool:
	return character_sprite != null and character_sprite.visible

func _update_camera_state(delta: float) -> void:
	match state:
		CameraState.TRAVEL:
			_decay_exposure(delta)
			var is_follower := (
				_is_elderly
				and not is_cluster_anchor
				and is_instance_valid(group_guide)
			)
			if is_follower:
				_follow_guide(delta)
			else:
				_travel_to_destination(delta)
			if state == CameraState.TRAVEL and _takes_photos:
				travel_photo_timer -= delta
				if travel_photo_timer <= 0.0:
					_try_start_route_photo()
		CameraState.AIM:
			if _takes_video:
				_update_video(delta)
			else:
				if not _typed_walls.is_empty():
					if not is_equal_approx(aim_target_angle, _checked_aim_target):
						_checked_aim_target = aim_target_angle
						_checked_aim_sightline = _sightline_distance(aim_target_angle)
					if _checked_aim_sightline < 72.0:
						_pick_camera_direction()
						_checked_aim_target = aim_target_angle
						_checked_aim_sightline = _sightline_distance(aim_target_angle)
				if alert_timer > 0.0 and is_instance_valid(player):
					var to_p := player.global_position - global_position
					var max_follow := view_radius * 1.25
					if to_p.length_squared() <= max_follow * max_follow and not _view_blocked():
						var p_ang := to_p.angle()
						if absf(angle_difference(aim_target_angle, p_ang)) <= deg_to_rad(58.0):
							alert_focus_point = player.global_position
							aim_target_angle = rotate_toward(aim_target_angle, p_ang, delta * 1.9)
				var target_ang := aim_target_angle
				if _is_orca:
					target_ang += sin(orca_sway_clock * 1.35) * 0.34
				var turn_rate := 5.2 if alert_timer > 0.0 else 3.8
				aim_angle = rotate_toward(aim_angle, target_ang, delta * turn_rate)
				_update_exposure(delta)
			if timer <= 0.0 and not _takes_video:
				state = CameraState.FLASH
				timer = _flash_duration
				if exposure_progress >= 1.0:
					photographed.emit()
				_reset_exposure()
		CameraState.FLASH:
			_decay_exposure(delta)
			if timer <= 0.0:
				state = CameraState.COOLDOWN
				timer = rng.randf_range(_param("cooldown_min"), _param("cooldown_max"))
		CameraState.COOLDOWN:
			_decay_exposure(delta)
			if timer <= 0.0:
				if photo_at_destination:
					_mark_current_exhibit_visited()
					_choose_destination()
				photo_at_destination = false
				state = CameraState.TRAVEL
				travel_photo_timer = rng.randf_range(
					_param("travel_photo_min"),
					_param("travel_photo_max")
				)
				_set_travel_direction()

func notify_paparazzi_flash(flash_world_pos: Vector2) -> bool:
	if _is_kid or is_tour_guide or (not _takes_photos and not _takes_video):
		return false
	var dist_sq := global_position.distance_squared_to(flash_world_pos)
	if dist_sq <= 16.0 or dist_sq > _paparazzi_alert_radius_sq:
		return false
	if not walls.is_empty() and _segment_crosses_wall(global_position, flash_world_pos):
		return false
	alert_focus_point = flash_world_pos
	alert_timer = maxf(alert_timer, _paparazzi_alert_duration)
	aim_target_angle = global_position.angle_to_point(flash_world_pos)
	_checked_aim_target = INF
	if _takes_video:
		aim_retarget_timer = maxf(aim_retarget_timer, _paparazzi_alert_duration)
	else:
		if state != CameraState.AIM:
			photo_at_destination = false
			state = CameraState.AIM
			_reset_exposure()
			desired_velocity = Vector2.ZERO
			velocity = Vector2.ZERO
			timer = maxf(_aim_duration * 1.15, 1.35)
		else:
			timer = maxf(timer, 1.10)
	_request_visual_redraws()
	return true

func _sense_player_for_gimbal() -> void:
	if not is_instance_valid(player):
		return
	var to_player := player.global_position - global_position
	var dist_sq := to_player.length_squared()
	if dist_sq <= 16.0 or dist_sq > _track_dash_radius_sq:
		return
	var player_dashing := "dash_timer" in player and float(player.dash_timer) > 0.0
	var player_speed_sq := (player.velocity as Vector2).length_squared() if "velocity" in player else 0.0
	var player_ang := to_player.angle()
	var ang_diff := absf(angle_difference(aim_angle, player_ang))

	if player_dashing and ang_diff <= _track_dash_half_fov and not _view_blocked():
		alert_focus_point = player.global_position
		alert_timer = maxf(alert_timer, _track_dash_lock_duration)
		aim_target_angle = player_ang
		aim_retarget_timer = maxf(aim_retarget_timer, _track_dash_lock_duration)
		return

	if alert_timer > 0.0 and not _view_blocked():
		alert_focus_point = player.global_position
		aim_target_angle = player_ang
		aim_retarget_timer = maxf(aim_retarget_timer, 0.55)
		return

	if player_speed_sq > 35.0 * 35.0 and dist_sq <= _track_walk_radius_sq and ang_diff <= _track_walk_half_fov and not _view_blocked():
		alert_focus_point = player.global_position
		alert_timer = maxf(alert_timer, 0.55)
		aim_target_angle = player_ang
		aim_retarget_timer = maxf(aim_retarget_timer, 0.85)

func _update_video(delta: float) -> void:
	_travel_to_destination(delta)
	gimbal_sweep_clock += delta * gimbal_sweep_speed
	_sense_player_for_gimbal()
	aim_retarget_timer -= delta
	if alert_timer <= 0.0 and not walls.is_empty() and _sightline_distance(aim_angle) < 72.0:
		aim_retarget_timer = minf(aim_retarget_timer, 0.0)
	if aim_retarget_timer <= 0.0:
		_pick_camera_direction()
	var sweep_amp := deg_to_rad(8.0) if alert_timer > 0.0 else deg_to_rad(36.0)
	var pan_speed := 3.15 if alert_timer > 0.0 else 1.65
	var sweep_target := aim_target_angle + sin(gimbal_sweep_clock) * sweep_amp
	aim_angle = rotate_toward(aim_angle, sweep_target, delta * pan_speed)
	video_hit_timer = maxf(video_hit_timer - delta, 0.0)
	_update_exposure(delta)
	if video_hit_timer <= 0.0 and exposure_progress >= 1.0:
		photographed.emit()
		video_hit_timer = float(type_params.video_hit_interval)
		_reset_exposure()

func _update_exposure(delta: float) -> void:
	is_tracking_player = _player_is_in_frame()
	if not is_tracking_player:
		_decay_exposure(delta)
		return
	exposure_progress = minf(exposure_progress + delta / _exposure_duration, 1.0)

func _decay_exposure(delta: float) -> void:
	is_tracking_player = false
	if exposure_progress > 0.0:
		exposure_progress = maxf(exposure_progress - _exposure_decay * delta, 0.0)

func _reset_exposure() -> void:
	exposure_progress = 0.0
	is_tracking_player = false

func _update_kid_behavior(delta: float) -> bool:
	if not _is_kid:
		return false
	kid_dash_cooldown_timer = maxf(kid_dash_cooldown_timer - delta, 0.0)
	if kid_dash_timer <= 0.0:
		_try_start_kid_dash()
	if kid_dash_timer <= 0.0:
		_check_kid_collision()
		return false
	kid_dash_timer = maxf(kid_dash_timer - delta, 0.0)
	_move_kid_dash(delta)
	_check_kid_collision()
	_request_visual_redraws()
	return true

func _set_travel_direction() -> void:
	var target := _current_travel_target()
	if global_position.distance_squared_to(target) > 1.0:
		desired_velocity = global_position.direction_to(target) * walking_speed
	if velocity.length_squared() < 1.0:
		velocity = desired_velocity

func _travel_to_destination(delta: float) -> void:
	if is_cluster_anchor and is_lecturing:
		lecture_timer -= delta
		desired_velocity = Vector2.ZERO
		velocity = velocity.move_toward(Vector2.ZERO, delta * 95.0)
		if lecture_timer <= 0.0:
			is_lecturing = false
			_mark_current_exhibit_visited()
			_choose_destination()
			_set_travel_direction()
		return
	if _is_orca and orca_pause_timer > 0.0:
		orca_pause_timer -= delta
		desired_velocity = Vector2.ZERO
		velocity = velocity.move_toward(Vector2.ZERO, delta * 80.0)
		if orca_pause_timer <= 0.0:
			_choose_destination()
			_set_travel_direction()
		return
	if _is_kid and kid_pause_timer > 0.0:
		kid_pause_timer -= delta
		desired_velocity = Vector2.ZERO
		velocity = velocity.move_toward(Vector2.ZERO, delta * 180.0)
		if kid_pause_timer <= 0.0:
			_mark_current_exhibit_visited()
			_choose_destination()
			_set_travel_direction()
		return

	var arrival_radius := 28.0 if _is_orca else (_arrival_radius + (22.0 if is_cluster_anchor else 0.0))
	var dist_to_dest := global_position.distance_to(destination)
	var takes_dest_photo := (
		not is_cluster_anchor
		and not _is_orca
		and not _is_kid
		and not _takes_video
		and _takes_photos
	)
	var reached_vantage := (
		takes_dest_photo
		and not walls.is_empty()
		and dist_to_dest <= maxf(arrival_radius, 132.0)
		and dist_to_dest >= 52.0
		and not _segment_crosses_wall(global_position, destination)
	)
	if dist_to_dest <= arrival_radius or reached_vantage:
		if is_cluster_anchor:
			is_lecturing = true
			lecture_timer = rng.randf_range(
				float(type_params.get("lecture_duration_min", 4.8)),
				float(type_params.get("lecture_duration_max", 7.2))
			)
			desired_velocity = Vector2.ZERO
		elif _is_orca:
			orca_pause_timer = rng.randf_range(
				float(type_params.get("stumble_pause_min", 1.6)),
				float(type_params.get("stumble_pause_max", 3.2))
			)
			desired_velocity = Vector2.ZERO
		elif _is_kid:
			kid_pause_timer = rng.randf_range(0.55, 1.15)
			desired_velocity = Vector2.ZERO
		elif _takes_video or not _takes_photos:
			_mark_current_exhibit_visited()
			_choose_destination()
			_set_travel_direction()
		else:
			_start_photo(true)
		return

	if destination_index >= 0 and not is_cluster_anchor and not _is_orca:
		crowd_recheck_timer -= delta
		if crowd_recheck_timer <= 0.0:
			crowd_recheck_timer = 1.25
			if dist_to_dest < 280.0 and _count_crowd_at_attraction(destination_index) >= 5 and _has_quieter_unvisited_exhibit(2):
				_choose_destination()
				_set_travel_direction()
				return

	while travel_path_index < travel_path.size() and global_position.distance_squared_to(travel_path[travel_path_index]) <= 22.0 * 22.0:
		travel_path_index += 1
	var travel_target := _current_travel_target()
	if avoidance_timer <= 0.0:
		var base_dir := global_position.direction_to(travel_target)
		var sway_vec := Vector2.ZERO
		if _is_orca:
			var perp := Vector2(-base_dir.y, base_dir.x)
			sway_vec = perp * sin(orca_sway_clock) * float(type_params.get("sway_amplitude", 34.0))
		desired_velocity = base_dir * walking_speed + sway_vec + _separation_force()
		var max_spd := walking_speed * (1.25 if _is_orca else 1.0)
		if desired_velocity.length_squared() > max_spd * max_spd:
			desired_velocity = desired_velocity.normalized() * max_spd
	_move_with_current_velocity(delta)

func _choose_destination() -> void:
	if _is_orca:
		var h_rad := float(type_params.get("hangout_radius", 135.0))
		for _attempt in 14:
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(28.0, h_rad)
			var cand := hangout_anchor + Vector2.from_angle(ang) * dist
			cand.x = clampf(cand.x, bounds.position.x + 24.0, bounds.end.x - 24.0)
			cand.y = clampf(cand.y, bounds.position.y + 24.0, bounds.end.y - 24.0)
			if not _inside_wall(cand):
				destination = cand
				destination_index = -1
				_plan_path_to_destination()
				return
		destination = hangout_anchor
		destination_index = -1
		return
	if attractions.is_empty():
		destination = global_position
		destination_index = -1
		return

	var unvisited: Array[int] = []
	for index in attractions.size():
		if (attractions.size() == 1 or index != destination_index) and not visited_exhibits.has(index):
			unvisited.append(index)
	if unvisited.is_empty():
		visited_exhibits.clear()
		if destination_index >= 0 and attractions.size() > 1:
			visited_exhibits.append(destination_index)
		for index in attractions.size():
			if attractions.size() == 1 or index != destination_index:
				unvisited.append(index)

	var weights := PackedFloat32Array()
	weights.resize(unvisited.size())
	var total_weight := 0.0
	for i in unvisited.size():
		var idx := unvisited[i]
		var art_pos: Vector2 = attractions[idx]
		var dist := global_position.distance_to(art_pos)
		var headliner_w := float(attraction_weights[idx]) if idx < attraction_weights.size() else 1.0
		var spatial_w := 1.0 / (1.0 + dist / 520.0)
		var crowding := _count_crowd_at_attraction(idx)
		var crowd_w := 1.0 / (1.0 + float(crowding) * 0.65)
		if crowding >= 4:
			crowd_w *= 0.35
		var w := maxf(headliner_w * spatial_w * crowd_w, 0.01)
		weights[i] = w
		total_weight += w

	var pick_roll := rng.randf() * total_weight
	var chosen := unvisited[unvisited.size() - 1]
	var accum := 0.0
	for i in unvisited.size():
		accum += weights[i]
		if pick_roll <= accum:
			chosen = unvisited[i]
			break
	destination_index = chosen
	destination = attractions[destination_index]
	crowd_recheck_timer = 1.25
	_plan_path_to_destination()

func _mark_current_exhibit_visited() -> void:
	if destination_index >= 0 and not visited_exhibits.has(destination_index):
		visited_exhibits.append(destination_index)

func _count_crowd_at_attraction(attr_idx: int) -> int:
	if attr_idx < 0 or attr_idx >= attractions.size():
		return 0
	var target_pos: Vector2 = attractions[attr_idx]
	var count := 0
	for other in crowd:
		if other == self or not is_instance_valid(other):
			continue
		if other.tourist_type == "elderly" and not other.is_cluster_anchor and is_instance_valid(other.group_guide):
			continue
		if other.destination_index == attr_idx or other.global_position.distance_squared_to(target_pos) <= CROWD_ATTRACTION_RADIUS_SQ:
			count += 1
	return count

func _has_quieter_unvisited_exhibit(max_crowd: int) -> bool:
	for idx in attractions.size():
		if idx != destination_index and not visited_exhibits.has(idx):
			if _count_crowd_at_attraction(idx) <= max_crowd:
				return true
	return false

func _plan_path_to_destination() -> void:
	travel_path.clear()
	travel_path_index = 0
	if navigation == null:
		return
	var start_cell := _nearest_walkable_cell(_navigation_cell_for(global_position))
	var destination_cell := _nearest_walkable_cell(_navigation_cell_for(destination))
	if start_cell == Vector2i(-1, -1) or destination_cell == Vector2i(-1, -1):
		return
	travel_path = navigation.get_point_path(start_cell, destination_cell)
	if travel_path.size() > 0:
		travel_path_index = 1

func _navigation_cell_for(world_point: Vector2) -> Vector2i:
	var relative := world_point - navigation.offset
	var cell := Vector2i(roundi(relative.x / navigation.cell_size.x), roundi(relative.y / navigation.cell_size.y))
	cell.x = clampi(cell.x, navigation.region.position.x, navigation.region.end.x - 1)
	cell.y = clampi(cell.y, navigation.region.position.y, navigation.region.end.y - 1)
	return cell

func _nearest_walkable_cell(origin: Vector2i) -> Vector2i:
	if navigation.is_in_boundsv(origin) and not navigation.is_point_solid(origin):
		return origin
	for radius in range(1, 6):
		for x in range(origin.x - radius, origin.x + radius + 1):
			for y in range(origin.y - radius, origin.y + radius + 1):
				var candidate := Vector2i(x, y)
				if navigation.is_in_boundsv(candidate) and not navigation.is_point_solid(candidate):
					return candidate
	return Vector2i(-1, -1)

func _current_travel_target() -> Vector2:
	if travel_path_index < travel_path.size():
		return travel_path[travel_path_index]
	return destination

func _try_start_route_photo() -> void:
	if not walls.is_empty() and not _has_worthwhile_photo_sightline():
		travel_photo_timer = 0.75
		return
	_start_photo(false)

func _has_worthwhile_photo_sightline() -> bool:
	for attr_pos in attractions:
		var d_sq := global_position.distance_squared_to(attr_pos)
		if d_sq >= 48.0 * 48.0 and d_sq <= 360.0 * 360.0 and not _segment_crosses_wall(global_position, attr_pos):
			return true
	for step_i in 8:
		var ang := float(step_i) * (TAU / 8.0)
		if _sightline_distance(ang) >= 135.0:
			return true
	return false

func _sightline_distance(ray_angle: float) -> float:
	return _ray_hit_distance(ray_angle)

func _start_photo(at_destination: bool) -> void:
	photo_at_destination = at_destination
	var pre_angle := velocity.angle() if velocity.length_squared() > 4.0 else aim_angle
	state = CameraState.AIM
	_reset_exposure()
	desired_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_pick_camera_direction()
	aim_angle = aim_target_angle - clampf(angle_difference(pre_angle, aim_target_angle) * 0.45, -0.55, 0.55)
	timer = _aim_duration

func _move_with_current_velocity(delta: float) -> void:
	var target_speed := desired_velocity.length()
	if target_speed > 0.1:
		var current_angle := velocity.angle() if velocity.length_squared() > 0.1 else desired_velocity.angle()
		var turned_angle := rotate_toward(current_angle, desired_velocity.angle(), delta * 1.7)
		var smoothed_speed := move_toward(velocity.length(), target_speed, delta * 45.0)
		velocity = Vector2.from_angle(turned_angle) * smoothed_speed
	var next_position := position + velocity * delta
	next_position = _avoid_overlapping_player(next_position)
	if _inside_wall(next_position):
		_choose_wall_detour()
		velocity *= maxf(1.0 - delta * 3.5, 0.65)
	else:
		position = next_position
	_bounce_inside_bounds()

func _foot_position() -> Vector2:
	return global_position + Vector2(0.0, BODY_FOOT_OFFSET)

func _body_collision_radius() -> float:
	if _is_kid:
		return KID_COLLISION_RADIUS
	if outfit_set == "north_pole":
		match _art_kind:
			"influencer":
				return 23.0
			"regular", "guide":
				return 22.0
			"drunk_orca":
				return 20.0
			"elderly":
				return 17.5
	return ADULT_COLLISION_RADIUS

func _player_has_collider() -> bool:
	if not _player_collider_checked:
		_player_has_collider_cached = false
		for child in player.get_children():
			if child is CollisionShape2D:
				_player_has_collider_cached = true
				break
		_player_collider_checked = true
	return _player_has_collider_cached

func _avoid_overlapping_player(next_position: Vector2) -> Vector2:
	if _is_kid or not is_instance_valid(player) or not _player_has_collider():
		return next_position
	var delta_pos := next_position - position
	var current_foot := _foot_position()
	var next_foot := current_foot + delta_pos
	var player_foot := player.global_position
	var min_clearance := _body_collision_radius() + PLAYER_FOOT_RADIUS
	var next_dist_sq := next_foot.distance_squared_to(player_foot)
	if next_dist_sq >= min_clearance * min_clearance or next_dist_sq >= current_foot.distance_squared_to(player_foot):
		return next_position
	var away := next_foot - player_foot
	if away.length_squared() < 0.001:
		away = current_foot - player_foot
	if away.length_squared() < 0.001:
		return position
	var resolved_foot := player_foot + away.normalized() * min_clearance
	var resolved_position := position + (resolved_foot - current_foot)
	return position if _inside_wall(resolved_position) else resolved_position

func _choose_wall_detour() -> void:
	var speed := maxf(desired_velocity.length(), _speed_min)
	var forward_angle := velocity.angle()
	var turn_sign := -1.0 if rng.randf() < 0.5 else 1.0
	for angle_degrees in [28.0, 48.0, 72.0, 105.0, 140.0]:
		for side in [turn_sign, -turn_sign]:
			var direction := Vector2.from_angle(forward_angle + deg_to_rad(angle_degrees) * side)
			if not _inside_wall(position + direction * 34.0):
				desired_velocity = direction * speed
				avoidance_timer = 0.65
				return
	desired_velocity = -velocity.normalized() * speed
	avoidance_timer = 0.8

func _assign_cluster_offsets() -> void:
	var idx := maxi(group_slot_index - 1, 0)
	var tier := idx / 3
	var lane := (idx % 3) - 1
	cluster_back_distance = 36.0 + tier * 34.0 + rng.randf_range(-8.0, 10.0)
	if lane == 0:
		var side_sign := 1.0 if tier % 2 == 0 else -1.0
		cluster_side_offset = side_sign * rng.randf_range(12.0, 24.0)
	else:
		cluster_side_offset = lane * 40.0 + rng.randf_range(-11.0, 11.0)
	var member_count := maxi(group_member_total - 1, 1)
	var frac := (float(idx) + 0.5) / float(member_count)
	lecture_arc_angle = lerpf(-1.16, 1.16, frac) + rng.randf_range(-0.14, 0.14)
	lecture_arc_radius = 96.0 + float(idx % 2) * 32.0 + rng.randf_range(-8.0, 10.0)

func _compute_cluster_target(guide: CameraTourist) -> Vector2:
	if guide.is_lecturing:
		var away := guide.global_position - guide.destination
		var away_dir := away.normalized() if away.length_squared() > 1.0 else Vector2.DOWN
		var fan_dir := away_dir.rotated(lecture_arc_angle)
		for radius_scale: float in [1.0, 0.72, 0.45]:
			var candidate: Vector2 = guide.destination + fan_dir * (lecture_arc_radius * radius_scale)
			candidate.x = clampf(candidate.x, bounds.position.x + 24.0, bounds.end.x - 24.0)
			candidate.y = clampf(candidate.y, bounds.position.y + 24.0, bounds.end.y - 24.0)
			if not _inside_wall(candidate) and not _segment_crosses_wall(guide.global_position, candidate):
				return candidate
		return guide.global_position

	var heading := guide.velocity if guide.velocity.length_squared() > 4.0 else guide.desired_velocity
	var heading_dir := heading.normalized() if heading.length_squared() > 0.1 else Vector2.RIGHT
	var spine_pt := guide.global_position - heading_dir * cluster_back_distance
	if guide.path_history.size() >= 2:
		var path_pt := _path_target_behind(guide, cluster_back_distance)
		if not path_pt.is_equal_approx(global_position):
			spine_pt = path_pt
			var to_guide := guide.global_position - spine_pt
			if to_guide.length_squared() > 4.0:
				heading_dir = to_guide.normalized()

	var ortho := heading_dir.orthogonal()
	var live_side := cluster_side_offset + sin(cluster_wander_clock) * 11.0
	for side_scale: float in [1.0, 0.55, -0.55, 0.0]:
		var candidate: Vector2 = spine_pt + ortho * (live_side * side_scale)
		candidate.x = clampf(candidate.x, bounds.position.x + 24.0, bounds.end.x - 24.0)
		candidate.y = clampf(candidate.y, bounds.position.y + 24.0, bounds.end.y - 24.0)
		if not _inside_wall(candidate) and not _segment_crosses_wall(spine_pt, candidate):
			return candidate
	return guide.global_position

func _follow_guide(delta: float) -> void:
	var leader := (group_guide if is_instance_valid(group_guide) else previous_group_member) as CameraTourist
	if not is_instance_valid(leader):
		return
	destination = leader.destination
	destination_index = leader.destination_index
	var cluster_target := _compute_cluster_target(leader)
	var blocked_direct := _segment_crosses_wall(global_position, cluster_target)
	if follower_recovery_path.is_empty() and blocked_direct:
		_plan_follower_recovery(cluster_target)
	elif not follower_recovery_path.is_empty() and not blocked_direct:
		follower_recovery_path.clear()
		follower_recovery_index = 0
	while (
		follower_recovery_index < follower_recovery_path.size()
		and global_position.distance_squared_to(follower_recovery_path[follower_recovery_index]) <= 20.0 * 20.0
	):
		follower_recovery_index += 1
	var target := cluster_target
	if follower_recovery_index < follower_recovery_path.size():
		target = follower_recovery_path[follower_recovery_index]

	var settle_dist := 14.0 if leader.is_lecturing else 10.0
	var distance := global_position.distance_to(target)
	if distance > settle_dist:
		var max_catchup_speed := _speed_max * float(type_params.get("catchup_speed_multiplier", 1.85))
		var follow_speed := clampf(distance * 1.95, 16.0, max_catchup_speed)
		var old_position := global_position
		if avoidance_timer <= 0.0:
			desired_velocity = global_position.direction_to(target) * follow_speed + _separation_force()
			if desired_velocity.length_squared() > follow_speed * follow_speed:
				desired_velocity = desired_velocity.normalized() * follow_speed
		_move_with_current_velocity(delta)
		if global_position.distance_squared_to(old_position) < 0.0625 and distance > 48.0:
			follower_stuck_timer += delta
		else:
			follower_stuck_timer = maxf(follower_stuck_timer - delta * 2.0, 0.0)
		if follower_stuck_timer >= 0.75:
			_plan_follower_recovery(cluster_target)
			follower_stuck_timer = 0.0
	else:
		var sep := _separation_force()
		if sep.length_squared() > 25.0:
			desired_velocity = sep.limit_length(walking_speed * 0.65)
			_move_with_current_velocity(delta)
		else:
			desired_velocity = Vector2.ZERO
			velocity = velocity.move_toward(Vector2.ZERO, delta * 80.0)

func _segment_crosses_wall(from: Vector2, to: Vector2) -> bool:
	if _padded_walls.is_empty():
		return false
	var seg_box := Rect2(
		Vector2(minf(from.x, to.x) - 0.5, minf(from.y, to.y) - 0.5),
		Vector2(absf(to.x - from.x) + 1.0, absf(to.y - from.y) + 1.0)
	)
	_wall_candidates.clear()
	for wall in _padded_walls:
		if wall.intersects(seg_box):
			_wall_candidates.append(wall)
	if _wall_candidates.is_empty():
		return false
	var samples := maxi(ceili(from.distance_to(to) / 8.0), 1)
	var inv_samples := 1.0 / float(samples)
	for sample_index in range(1, samples + 1):
		var pt := from.lerp(to, float(sample_index) * inv_samples)
		for wall in _wall_candidates:
			if wall.has_point(pt):
				return true
	return false

func _plan_follower_recovery(target: Vector2) -> void:
	follower_recovery_path.clear()
	follower_recovery_index = 0
	if navigation == null:
		return
	var start_cell := _nearest_walkable_cell(_navigation_cell_for(global_position))
	var target_cell := _nearest_walkable_cell(_navigation_cell_for(target))
	if start_cell == Vector2i(-1, -1) or target_cell == Vector2i(-1, -1):
		return
	follower_recovery_path = navigation.get_point_path(start_cell, target_cell, true)
	if follower_recovery_path.size() > 0:
		follower_recovery_index = 1

func _record_path_point() -> void:
	if not _is_elderly or (not is_cluster_anchor and is_instance_valid(group_guide)):
		return
	if path_history.is_empty() or path_history.back().distance_squared_to(global_position) >= 16.0:
		path_history.append(global_position)
		if path_history.size() > 160:
			path_history.pop_front()

func _path_target_behind(member: CameraTourist, follow_distance: float) -> Vector2:
	if member.path_history.size() < 2:
		return global_position
	var remaining := follow_distance
	for index in range(member.path_history.size() - 1, 0, -1):
		var newest := member.path_history[index]
		var older := member.path_history[index - 1]
		var segment_length := newest.distance_to(older)
		if segment_length >= remaining and segment_length > 0.0:
			return newest.lerp(older, remaining / segment_length)
		remaining -= segment_length
	return global_position

func _separation_force() -> Vector2:
	var base_radius := _separation_radius
	var orca_radius := maxf(base_radius, 108.0)
	var my_pos := global_position
	var force := Vector2.ZERO
	for other_node in crowd:
		var other := other_node as CameraTourist
		if other == null or other == self or not is_instance_valid(other):
			continue
		var offset := my_pos - other.global_position
		var either_orca := _is_orca or other._is_orca
		var pair_max_r := orca_radius if either_orca else base_radius
		var dist_sq := offset.length_squared()
		if dist_sq <= 0.0001 or dist_sq >= pair_max_r * pair_max_r:
			continue
		var same_group := _same_tour_group(other)
		var radius := base_radius * (0.88 if same_group else 1.0)
		if either_orca:
			radius = orca_radius
		var distance := sqrt(dist_sq)
		if distance < radius:
			var weight := 0.82 if same_group else 1.0
			force += offset / distance * (1.0 - distance / radius) * weight
	return force * _separation_strength

func _same_tour_group(other: Node) -> bool:
	if _is_orca and other.tourist_type == "drunk_orca":
		return hangout_anchor.distance_squared_to(other.hangout_anchor) < 100.0
	if not _is_elderly or other.tourist_type != "elderly":
		return false
	var my_guide: Node = self if is_cluster_anchor else group_guide
	var their_guide: Node = other if other.is_cluster_anchor else other.group_guide
	return is_instance_valid(my_guide) and my_guide == their_guide

func _build_body_collider() -> void:
	if body_collider != null:
		return
	body_collider = StaticBody2D.new()
	body_collider.name = "BodyCollider"
	body_collider.position = Vector2(0.0, BODY_FOOT_OFFSET)
	body_collider.collision_layer = 1
	body_collider.collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = _body_collision_radius()
	collision.shape = shape
	body_collider.add_child(collision)
	add_child(body_collider)

func _param(key: String) -> float:
	return float(type_params.get(key, params[key]))

func _check_kid_collision() -> void:
	if collision_cooldown > 0.0:
		return
	var col_rad := float(type_params.collision_radius)
	var col_rad_sq := col_rad * col_rad
	var player_pos := player.global_position
	var hit_dist_sq := minf(
		global_position.distance_squared_to(player_pos),
		_foot_position().distance_squared_to(player_pos)
	)
	if hit_dist_sq <= col_rad_sq:
		player.apply_knockback(global_position, float(type_params.knockback_speed), float(type_params.knockback_duration))
		collision_cooldown = float(type_params.knockback_cooldown)

func _try_start_kid_dash() -> void:
	if kid_dash_cooldown_timer > 0.0:
		return
	var to_player := player.global_position - global_position
	var player_dist_sq := to_player.length_squared()
	var min_rad := float(type_params.collision_radius)
	var max_rad := float(type_params.dash_detection_radius)
	if player_dist_sq <= min_rad * min_rad or player_dist_sq > max_rad * max_rad:
		return
	var facing := velocity.normalized() if velocity.length_squared() > 1.0 else desired_velocity.normalized()
	if facing.length_squared() < 0.5:
		return
	var dir_to_player := to_player / sqrt(player_dist_sq)
	var half_fov := deg_to_rad(float(type_params.dash_fov_degrees) * 0.5)
	if absf(facing.angle_to(dir_to_player)) > half_fov or _view_blocked():
		return
	kid_dash_direction = dir_to_player
	kid_dash_timer = float(type_params.dash_duration)
	kid_dash_cooldown_timer = float(type_params.dash_cooldown)
	velocity = kid_dash_direction * float(type_params.dash_speed)
	desired_velocity = velocity

func _move_kid_dash(delta: float) -> void:
	velocity = kid_dash_direction * float(type_params.dash_speed)
	var next_position := position + velocity * delta
	if _inside_wall(next_position):
		kid_dash_timer = 0.0
		velocity = Vector2.ZERO
		return
	position.x = clampf(next_position.x, bounds.position.x, bounds.end.x)
	position.y = clampf(next_position.y, bounds.position.y, bounds.end.y)

func _closest_attraction() -> Vector2:
	if attractions.is_empty():
		return global_position
	var closest := attractions[0]
	var closest_distance := global_position.distance_squared_to(closest)
	for index in range(1, attractions.size()):
		var attraction := attractions[index]
		var distance := global_position.distance_squared_to(attraction)
		if distance < closest_distance:
			closest = attraction
			closest_distance = distance
	return closest

func _pick_camera_direction() -> void:
	var aim_jitter := _param("aim_jitter_degrees")
	var jitter_rad := deg_to_rad(rng.randf_range(-aim_jitter, aim_jitter))
	if absf(jitter_rad) < 0.035:
		jitter_rad = 0.045 if jitter_rad >= 0.0 else -0.045

	# 1. Prefer an unobstructed exhibit in clear line-of-sight.
	var best_subject := Vector2.INF
	if destination_index >= 0 and destination_index < attractions.size():
		var dest_pt: Vector2 = attractions[destination_index]
		var d_sq := global_position.distance_squared_to(dest_pt)
		if d_sq > 144.0 and (walls.is_empty() or not _segment_crosses_wall(global_position, dest_pt)):
			best_subject = dest_pt
	if best_subject == Vector2.INF and not attractions.is_empty():
		var best_dist_sq := 380.0 * 380.0
		for idx in attractions.size():
			var art_pt: Vector2 = attractions[idx]
			var d_sq := global_position.distance_squared_to(art_pt)
			if d_sq > 144.0 and d_sq < best_dist_sq and (walls.is_empty() or not _segment_crosses_wall(global_position, art_pt)):
				best_dist_sq = d_sq
				best_subject = art_pt

	if best_subject != Vector2.INF:
		var subject_angle := global_position.angle_to_point(best_subject)
		var candidate_angle := subject_angle + jitter_rad
		if not walls.is_empty() and _sightline_distance(candidate_angle) < 80.0:
			candidate_angle = subject_angle
		if walls.is_empty() or _sightline_distance(candidate_angle) >= 72.0:
			aim_target_angle = candidate_angle
			aim_retarget_timer = rng.randf_range(_param("aim_retarget_min"), _param("aim_retarget_max"))
			return

	# 2. No exhibit directly visible — aim down the cleanest open gallery vista.
	var preferred_dir := velocity.normalized() if velocity.length_squared() > 4.0 else global_position.direction_to(_closest_attraction())
	if preferred_dir.length_squared() < 0.2:
		preferred_dir = Vector2.RIGHT
	var pref_angle := preferred_dir.angle()
	var best_angle := pref_angle
	var best_score := -1.0
	for i in 12:
		var cand := float(i) * (TAU / 12.0)
		var center_clear := _sightline_distance(cand)
		var left_clear := _sightline_distance(cand - 0.30)
		var right_clear := _sightline_distance(cand + 0.30)
		var align_bonus := (1.0 - absf(angle_difference(cand, pref_angle)) / PI) * 28.0
		var score := center_clear * 0.55 + (left_clear + right_clear) * 0.225 + align_bonus
		if score > best_score:
			best_score = score
			best_angle = cand
	aim_target_angle = best_angle + jitter_rad * 0.5
	if not walls.is_empty() and _sightline_distance(aim_target_angle) < _sightline_distance(best_angle) * 0.7:
		aim_target_angle = best_angle
	aim_retarget_timer = rng.randf_range(_param("aim_retarget_min"), _param("aim_retarget_max"))

func _inside_wall(point: Vector2) -> bool:
	for wall in _padded_walls:
		if wall.has_point(point):
			return true
	return false

func _bounce_inside_bounds() -> void:
	if position.x < bounds.position.x or position.x > bounds.end.x:
		var inward_x := 1.0 if position.x < bounds.position.x else -1.0
		desired_velocity.x = inward_x * maxf(absf(desired_velocity.x), 12.0)
		avoidance_timer = 0.5
	if position.y < bounds.position.y or position.y > bounds.end.y:
		var inward_y := 1.0 if position.y < bounds.position.y else -1.0
		desired_velocity.y = inward_y * maxf(absf(desired_velocity.y), 12.0)
		avoidance_timer = 0.5
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.y = clampf(position.y, bounds.position.y, bounds.end.y)

func _player_is_in_frame() -> bool:
	var offset := player.global_position - global_position
	var dist_sq := offset.length_squared()
	if dist_sq <= 18.0 * 18.0 or dist_sq >= view_radius * view_radius:
		return false
	var relative := offset.rotated(-aim_angle)
	return absf(relative.angle()) < _half_fov_rad and not _view_blocked()

func _view_blocked() -> bool:
	if _padded_walls.is_empty():
		return false
	var from := global_position
	var to := player.global_position
	var seg_box := Rect2(
		Vector2(minf(from.x, to.x) - 0.5, minf(from.y, to.y) - 0.5),
		Vector2(absf(to.x - from.x) + 1.0, absf(to.y - from.y) + 1.0)
	)
	_wall_candidates.clear()
	for wall in _padded_walls:
		if wall.intersects(seg_box):
			_wall_candidates.append(wall)
	if _wall_candidates.is_empty():
		return false
	for step in range(1, 12):
		var pt := from.lerp(to, step / 12.0)
		for wall in _wall_candidates:
			if wall.has_point(pt):
				return true
	return false

## Analytic 2D slab ray-vs-AABB hit distance (zero allocations, exact 4-edge match).
func _ray_hit_distance(ray_angle: float) -> float:
	if _typed_walls.is_empty():
		return view_radius
	var ox := global_position.x
	var oy := global_position.y
	var dx := cos(ray_angle)
	var dy := sin(ray_angle)
	var nearest := view_radius
	var has_dx := absf(dx) >= 0.000001
	var has_dy := absf(dy) >= 0.000001
	var inv_dx := (1.0 / dx) if has_dx else 0.0
	var inv_dy := (1.0 / dy) if has_dy else 0.0

	for wall in _typed_walls:
		var wx0 := wall.position.x
		var wy0 := wall.position.y
		var wx1 := wx0 + wall.size.x
		var wy1 := wy0 + wall.size.y

		# Fast bounding-box reject against the shortened active ray segment.
		var ex := ox + dx * nearest
		if dx >= 0.0:
			if wx1 < ox or wx0 > ex:
				continue
		else:
			if wx1 < ex or wx0 > ox:
				continue
		var ey := oy + dy * nearest
		if dy >= 0.0:
			if wy1 < oy or wy0 > ey:
				continue
		else:
			if wy1 < ey or wy0 > oy:
				continue

		var tx_enter := -INF
		var tx_exit := INF
		if has_dx:
			var t1 := (wx0 - ox) * inv_dx
			var t2 := (wx1 - ox) * inv_dx
			if t1 <= t2:
				tx_enter = t1
				tx_exit = t2
			else:
				tx_enter = t2
				tx_exit = t1
		elif ox < wx0 or ox > wx1:
			continue

		var ty_enter := -INF
		var ty_exit := INF
		if has_dy:
			var t1 := (wy0 - oy) * inv_dy
			var t2 := (wy1 - oy) * inv_dy
			if t1 <= t2:
				ty_enter = t1
				ty_exit = t2
			else:
				ty_enter = t2
				ty_exit = t1
		elif oy < wy0 or oy > wy1:
			continue

		var t_enter := maxf(tx_enter, ty_enter)
		var t_exit := minf(tx_exit, ty_exit)
		if t_exit >= maxf(t_enter, 0.0):
			var hit_t := t_enter if t_enter >= 0.0 else t_exit
			if hit_t < nearest:
				nearest = hit_t
	return nearest

func _camera_ray_endpoint(ray_angle: float) -> Vector2:
	return Vector2.from_angle(ray_angle) * _ray_hit_distance(ray_angle)

func _draw_camera_cone(canvas: CanvasItem) -> void:
	var is_video := _takes_video and state == CameraState.AIM
	var idle_color := CAMERA_CONE_VIDEO_COLOR if is_video else CAMERA_CONE_IDLE_COLOR
	if alert_timer > 0.0:
		idle_color = idle_color.lerp(Color(0.78, 0.22, 0.28, 0.34), 0.45)
	var color := idle_color.lerp(CAMERA_CONE_LOCKED_COLOR, exposure_progress)
	if state == CameraState.FLASH:
		color = CAMERA_CONE_FLASH_COLOR
	var half_fov := deg_to_rad(fov_degrees * 0.5)
	var cone_origin := Vector2(18.0, 0.0).rotated(aim_angle)
	var step_angle := (half_fov * 2.0) / float(CONE_ARC_SEGMENTS)
	var start_angle := aim_angle - half_fov

	_cone_outline[0] = cone_origin
	for index in range(CONE_ARC_SEGMENTS + 1):
		var pt := _camera_ray_endpoint(start_angle + step_angle * float(index))
		_cone_arc_points[index] = pt
		_cone_outline[index + 1] = pt
	_cone_outline[CONE_ARC_SEGMENTS + 2] = cone_origin

	# Draw a triangle fan because wall-clipped rays may create a concave outline.
	_cone_tri[0] = cone_origin
	for index in CONE_ARC_SEGMENTS:
		var first := _cone_arc_points[index]
		var second := _cone_arc_points[index + 1]
		if absf((first - cone_origin).cross(second - cone_origin)) > 0.01:
			_cone_tri[1] = first
			_cone_tri[2] = second
			canvas.draw_colored_polygon(_cone_tri, color)
	canvas.draw_polyline(_cone_outline, color.lightened(0.35), 2.0)

## Drawn beneath the character sprite: camera cone and ground shadow.
func _draw_under_layer() -> void:
	if state == CameraState.AIM or state == CameraState.FLASH:
		_draw_camera_cone(under_layer)
	if _uses_sprite():
		var shadow_squash := Vector2(1.48, 0.34) if _is_orca else Vector2(1.0, 0.38)
		var shadow_y := BODY_FOOT_OFFSET - 3.0 if _is_orca else BODY_FOOT_OFFSET
		under_layer.draw_set_transform(Vector2(0.0, shadow_y), 0.0, shadow_squash)
		var shadow_radius := 13.0 if _art_kind == "kid" else 16.0
		if _is_orca:
			shadow_radius = 44.0
		elif outfit_set == "north_pole" and _art_kind != "kid":
			shadow_radius = 27.0 if _art_kind in ["regular", "influencer", "guide"] else 22.0
		var shadow_col := Color(0.20, 0.34, 0.44, 0.24) if outfit_set == "north_pole" else Color(0.36, 0.30, 0.22, 0.2)
		under_layer.draw_circle(Vector2.ZERO, shadow_radius, shadow_col)
		under_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	if _uses_sprite():
		_draw_status_marks()
		return
	# Fallback shapes when sprite art is unavailable.
	draw_circle(Vector2.ZERO, 16.0, body_color)
	draw_circle(Vector2(0, -15), 9.0, Color("#f2c6a0"))
	var camera_direction := Vector2.from_angle(
		aim_angle if state != CameraState.TRAVEL else velocity.angle()
	)
	draw_line(camera_direction * 7.0, camera_direction * 21.0, Color("#222536"), 7.0)
	var type_labels := {"kid": "KID", "influencer": "LIVE", "elderly": "GROUP"}
	var type_label: String = type_labels.get(tourist_type, "")
	if is_tour_guide:
		type_label = "GUIDE"
	if type_label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-18, 35), type_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#222536"))
	if is_tour_guide:
		draw_line(Vector2(11, -13), Vector2(11, -52), Color("#5a4632"), 3.0)
		draw_colored_polygon(
			PackedVector2Array([Vector2(12, -51), Vector2(34, -44), Vector2(12, -37)]),
			Color("#f04f4f")
		)
	if _takes_video and state == CameraState.AIM:
		draw_circle(Vector2(-25, -30), 5.0, Color("#ff1744"))
		draw_string(ThemeDB.fallback_font, Vector2(-17, -26), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ff1744"))
	if state == CameraState.AIM and not _takes_video:
		draw_arc(Vector2.ZERO, 23.0, -PI * 0.5, -PI * 0.5 + TAU * (timer / _aim_duration), 24, Color.WHITE, 3.0)

## Gameplay cues drawn above the character sprite.
func _draw_status_marks() -> void:
	var head := _head_top()
	if _is_orca:
		var snout_x := -18.0 if (character_sprite != null and character_sprite.flip_h) else 18.0
		for b_idx in 3:
			var phase := fmod(orca_sway_clock * 0.38 + float(b_idx) * 0.33, 1.0)
			var bx := snout_x + sin(orca_sway_clock * 1.4 + float(b_idx) * 2.1) * 9.0 + float(b_idx - 1) * 6.0
			var by := head - 2.0 - phase * 22.0
			var br := lerpf(2.2, 4.4, float(b_idx) * 0.45)
			var ba := sin(phase * PI) * 0.82
			draw_circle(Vector2(bx, by), br, Color(0.98, 0.90, 0.62, ba * 0.55))
			draw_arc(Vector2(bx, by), br, 0.0, TAU, 14, Color(0.36, 0.52, 0.64, ba), 1.2)
	if _takes_video and state == CameraState.AIM:
		var blink := int(Time.get_ticks_msec() / 500) % 2 == 0
		var tag_position := Vector2(-15, head - 12)
		draw_circle(tag_position, 4.5, Color("#e0103a") if blink else Color("#e0103a", 0.35))
		draw_string(ThemeDB.fallback_font, tag_position + Vector2(7, 4), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#b0153a"))
	if state == CameraState.AIM and not _takes_video:
		var ring_center := Vector2(0, head - 12)
		draw_circle(ring_center, 9.0, Color(0.13, 0.15, 0.2, 0.55))
		draw_arc(
			ring_center,
			7.0,
			-PI * 0.5,
			-PI * 0.5 + TAU * clampf(timer / _aim_duration, 0.0, 1.0),
			24,
			Color("#FFD37A") if alert_timer > 0.0 else Color.WHITE,
			2.5
		)
	if alert_timer > 0.0:
		var badge_x := 23.0 if (_takes_video and state == CameraState.AIM) else (16.0 if state == CameraState.AIM else 0.0)
		var badge_center := Vector2(badge_x, head - 13.0)
		draw_circle(badge_center, 8.5, Color("#8F1D35"))
		draw_arc(badge_center, 8.5, 0.0, TAU, 16, Color("#F6EFE2"), 1.3)
		draw_string(ThemeDB.fallback_font, badge_center + Vector2(-2.5, 4.5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FFF8EB"))
