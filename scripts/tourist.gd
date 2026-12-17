class_name CameraTourist
extends Node2D

signal photographed

enum CameraState { TRAVEL, AIM, FLASH, COOLDOWN }

const BODY_FOOT_OFFSET := 16.0
const ADULT_COLLISION_RADIUS := 14.0
const KID_COLLISION_RADIUS := 11.0
const PLAYER_FOOT_RADIUS := 17.0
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

var player: CharacterBody2D
var attractions: PackedVector2Array
var bounds := Rect2(55, 105, 1042, 485)
var walls: Array
var velocity := Vector2.ZERO
var desired_velocity := Vector2.ZERO
var avoidance_timer := 0.0
var state := CameraState.TRAVEL
var timer := 0.0
var aim_angle := 0.0
var aim_target_angle := 0.0
var aim_retarget_timer := 0.0
var rng := RandomNumberGenerator.new()
var body_color := Color("#5b6ee1")
var view_radius: float
var fov_degrees: float
var exposure_progress := 0.0
var is_tracking_player := false
var params: Dictionary = {}
var type_params: Dictionary = {}
var tourist_type := "regular"
var outfit_set := ""
var collision_cooldown := 0.0
var video_hit_timer := 0.0
var kid_dash_timer := 0.0
var kid_dash_cooldown_timer := 0.0
var kid_dash_direction := Vector2.ZERO
var kid_pause_timer := 0.0
var is_tour_guide := false
var is_cluster_anchor := false
var hangout_anchor := Vector2.ZERO
var orca_pause_timer := 0.0
var orca_sway_clock := 0.0
var is_lecturing := false
var lecture_timer := 0.0
var group_guide: Node2D
var group_slot_index := 0
var group_member_total := 1
var cluster_back_distance := 42.0
var cluster_side_offset := 0.0
var lecture_arc_angle := 0.0
var lecture_arc_radius := 112.0
var cluster_wander_clock := 0.0
var gimbal_sweep_clock := 0.0
var gimbal_sweep_speed := 0.95
var follow_wobble := Vector2.ZERO
var previous_group_member: Node2D
var body_collider: StaticBody2D
var line_barrier: StaticBody2D
var line_barrier_shape: RectangleShape2D
var crowd: Array = []
var walking_speed := 0.0
var destination := Vector2.ZERO
var destination_index := -1
var travel_photo_timer := 0.0
var photo_at_destination := false
var path_history: Array[Vector2] = []
var navigation: AStarGrid2D
var travel_path := PackedVector2Array()
var travel_path_index := 0
var follower_recovery_path := PackedVector2Array()
var follower_recovery_index := 0
var follower_stuck_timer := 0.0
# Visual layers: the cone and ground shadow draw beneath the character sprite;
# the tourist's own _draw (REC dot, aim timer) draws on top of it.
var under_layer: Node2D
var character_sprite: Sprite2D
var current_pose := "front"
var walk_distance := 0.0

# On-screen height of each archetype's pose art (world pixels). Props that
# stick out above the head (flag pole, selfie stick) make some sheets taller.
const SPRITE_HEIGHTS := {
	"regular": 80.0,
	"kid": 62.0,
	"influencer": 84.0,
	"guide": 100.0,
	"elderly": 76.0,
	"drunk_orca": 116.0,
}
const ARCTIC_SPRITE_HEIGHTS := {
	"regular": 144.0,
	"kid": 58.0,
	"influencer": 158.0,
	"guide": 144.0,
	"elderly": 106.0,
	"drunk_orca": 124.0,
}
const SPRITE_FOOT_PADDING := 6.0
# Walk cycles per facing; frames advance with distance walked (see
# WALK_STRIDES) so feet never slide. Missing frames fall back to the
# standing pose for that facing.
const WALK_CYCLES := {
	"front": ["walk", "front", "walk", "front"],
	"side": ["side_a", "side_b", "side_c", "side_d"],
	"back": ["back_a", "back", "back_b", "back"],
}
# World pixels walked per animation frame.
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
static var pose_texture_cache := {}

func _ready() -> void:
	z_as_relative = false
	_update_depth_z_index()
	_build_visuals()

func _process(delta: float) -> void:
	_update_depth_z_index()
	_update_pose(delta)
	if under_layer != null:
		under_layer.queue_redraw()

func _update_depth_z_index() -> void:
	# Tourist bodies are centered on their node, so their lower edge is used as
	# the ground contact point for the shared world depth ordering.
	z_index = int(round(global_position.y + BODY_FOOT_OFFSET))

func setup(config: Dictionary) -> void:
	player = config.player
	attractions = config.attractions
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
	view_radius = _param("view_radius")
	fov_degrees = _param("fov_degrees")
	rng.seed = int(config.get("seed", 0))
	_build_body_collider()
	cluster_wander_clock = rng.randf_range(0.0, TAU)
	gimbal_sweep_clock = rng.randf_range(0.0, TAU)
	gimbal_sweep_speed = rng.randf_range(0.75, 1.15)
	if tourist_type == "drunk_orca":
		orca_sway_clock = rng.randf_range(0.0, TAU)
	if tourist_type == "elderly" and not is_cluster_anchor:
		# Assign each tour member a persistent 2D personal spot in a loose crowd
		# cloud behind/around the guide (plus a semi-circle viewing angle at art),
		# rather than marching single-file!
		_assign_cluster_offsets()
	body_color = BODY_COLORS.get(tourist_type, BODY_COLORS.regular)
	walking_speed = (
		rng.randf_range(_param("speed_min"), _param("speed_max"))
		* float(type_params.get("speed_multiplier", 1.0))
	)
	if tourist_type == "elderly" and not is_cluster_anchor and is_instance_valid(group_guide):
		destination = group_guide.destination
		destination_index = group_guide.destination_index
	else:
		_choose_destination()
	travel_photo_timer = rng.randf_range(_param("travel_photo_min"), _param("travel_photo_max"))
	if bool(type_params.get("takes_video", false)):
		state = CameraState.AIM
		_pick_camera_direction()
		aim_angle = aim_target_angle
		video_hit_timer = 0.0
	else:
		_set_travel_direction()
	path_history.append(global_position)
	if character_sprite != null:
		_set_pose(current_pose)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	collision_cooldown = maxf(collision_cooldown - delta, 0.0)
	avoidance_timer = maxf(avoidance_timer - delta, 0.0)
	if _update_kid_behavior(delta):
		return
	timer -= delta
	cluster_wander_clock += delta * 1.15
	if tourist_type == "drunk_orca":
		orca_sway_clock += delta * float(type_params.get("sway_frequency", 2.2))
		if type_params.has("collision_radius"):
			_check_kid_collision()
	_update_camera_state(delta)
	_record_path_point()
	queue_redraw()

## Archetype key used for sprite art (tour guides are elderly-type tourists).
func _art_type() -> String:
	if is_tour_guide:
		return "guide"
	return tourist_type if POSE_NAMES.has(tourist_type) else "regular"

static func _pose_texture(art_type: String, pose: String, city_outfit := "") -> Texture2D:
	var key := (
		"%s/%s_%s" % [city_outfit, art_type, pose]
		if city_outfit != ""
		else "%s_%s" % [art_type, pose]
	)
	if not pose_texture_cache.has(key):
		var path := (
			"res://assets/tourists/%s/%s_%s.png" % [city_outfit, art_type, pose]
			if city_outfit != ""
			else "res://assets/tourists/%s_%s.png" % [art_type, pose]
		)
		if ResourceLoader.exists(path):
			pose_texture_cache[key] = load(path)
		elif city_outfit != "":
			var fallback := "res://assets/tourists/%s_%s.png" % [art_type, pose]
			pose_texture_cache[key] = load(fallback) if ResourceLoader.exists(fallback) else null
		else:
			pose_texture_cache[key] = null
	return pose_texture_cache[key]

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
	var art := _art_type()
	var moving := velocity.length_squared() > 16.0
	var pose := ""
	var face_left := false
	var aim_direction := Vector2.from_angle(aim_angle)
	var camera_up := state == CameraState.AIM or state == CameraState.FLASH
	if art == "kid":
		if kid_dash_timer > 0.0:
			pose = "sprint"
			face_left = kid_dash_direction.x < 0.0
		elif collision_cooldown > float(type_params.get("knockback_cooldown", 1.0)) - 0.45:
			pose = "bump"
	elif (art == "regular" or art == "drunk_orca") and camera_up:
		pose = _directional_pose(aim_direction, "aim_side", "back", "aim_front")
		face_left = aim_direction.x < 0.0 and pose == "aim_side"
	elif art == "influencer" and not moving:
		pose = _directional_pose(aim_direction, "film_side", "back", "film_front")
		face_left = aim_direction.x < 0.0 and pose == "film_side"
	if pose == "":
		if art == "guide" and is_lecturing:
			# Raise the tour flag/paddle in the last second before leading the group onward!
			pose = "flag" if lecture_timer < 1.15 else "point"
			face_left = destination.x < global_position.x
		elif art == "elderly" and is_cluster_anchor and is_lecturing:
			pose = "look"
			face_left = destination.x < global_position.x
		elif moving:
			pose = _directional_pose(velocity, "side", "back", "front")
			face_left = velocity.x < 0.0 and pose == "side"
		elif art == "elderly" and is_instance_valid(group_guide) and (group_guide.is_lecturing or global_position.distance_to(group_guide.destination) < 185.0):
			pose = "look"
			face_left = group_guide.destination.x < global_position.x
		elif art == "elderly" and destination_index >= 0 and global_position.distance_to(destination) < 150.0:
			pose = "look"
		elif art == "guide" and destination_index >= 0 and global_position.distance_to(destination) < 150.0:
			pose = "point"
			face_left = destination.x < global_position.x
		else:
			pose = "front"
	# Step through the facing's walk cycle by distance travelled, with a small
	# bob on each footfall. Guides now and then raise the flag mid-stride.
	var bob := 0.0
	if moving and WALK_CYCLES.has(pose):
		walk_distance += velocity.length() * delta
		var stride: float = WALK_STRIDES.get(art, DEFAULT_WALK_STRIDE)
		var step := int(walk_distance / stride)
		var cycle: Array = WALK_CYCLES[pose]
		var frame_pose: String = cycle[step % cycle.size()]
		if art == "guide" and pose == "front" and step % 16 == 15:
			frame_pose = "flag"
		if _pose_texture(art, frame_pose, outfit_set) != null:
			pose = frame_pose
		bob = -1.5 * absf(sin(walk_distance / stride * PI))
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
	var art := _art_type()
	var texture := _pose_texture(art, pose, outfit_set)
	if texture == null:
		character_sprite.visible = false
		return
	current_pose = pose
	character_sprite.visible = true
	var size := texture.get_size()
	var height := sprite_height_px()
	# Every pose shares the front pose's pixel scale so frames never pop in size.
	var reference := _pose_texture(art, "front", outfit_set)
	var reference_height: float = reference.get_height() if reference != null else size.y
	var scale_factor := height / maxf(reference_height - SPRITE_FOOT_PADDING * 2.0, 1.0)
	character_sprite.texture = texture
	character_sprite.flip_h = face_left
	character_sprite.scale = Vector2.ONE * scale_factor
	character_sprite.offset = Vector2(-size.x * 0.5, -(size.y - SPRITE_FOOT_PADDING))
	# The node origin is the body centre; the sprite stands on the foot point.
	character_sprite.position = Vector2(0.0, BODY_FOOT_OFFSET + bob)
	character_sprite.rotation = sin(orca_sway_clock * 0.85) * 0.085 if tourist_type == "drunk_orca" else 0.0

## Top of the character's head relative to the node origin.
func _head_top() -> float:
	return BODY_FOOT_OFFSET - sprite_height_px()

func _uses_sprite() -> bool:
	return character_sprite != null and character_sprite.visible

func _update_camera_state(delta: float) -> void:
	match state:
		CameraState.TRAVEL:
			_decay_exposure(delta)
			var is_follower := (
				tourist_type == "elderly"
				and not is_cluster_anchor
				and is_instance_valid(group_guide)
			)
			if is_follower:
				_follow_guide(delta)
			else:
				_travel_to_destination(delta)
			if state == CameraState.TRAVEL and bool(type_params.get("takes_photos", true)):
				travel_photo_timer -= delta
				if travel_photo_timer <= 0.0:
					_start_photo(false)
		CameraState.AIM:
			var takes_video := bool(type_params.get("takes_video", false))
			if takes_video:
				_update_video(delta)
			else:
				var target_ang := aim_target_angle
				if tourist_type == "drunk_orca":
					target_ang += sin(orca_sway_clock * 1.35) * 0.34
				aim_angle = rotate_toward(aim_angle, target_ang, delta * 3.8)
				_update_exposure(delta)
			if timer <= 0.0 and not takes_video:
				state = CameraState.FLASH
				timer = _param("flash_duration")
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
					_choose_destination()
				photo_at_destination = false
				state = CameraState.TRAVEL
				travel_photo_timer = rng.randf_range(
					_param("travel_photo_min"),
					_param("travel_photo_max")
				)
				_set_travel_direction()

func _update_video(delta: float) -> void:
	_travel_to_destination(delta)
	gimbal_sweep_clock += delta * gimbal_sweep_speed
	aim_retarget_timer -= delta
	if aim_retarget_timer <= 0.0:
		_pick_camera_direction()
	var sweep_target := aim_target_angle + sin(gimbal_sweep_clock) * deg_to_rad(36.0)
	aim_angle = rotate_toward(aim_angle, sweep_target, delta * 1.65)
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
	var exposure_duration := maxf(_param("exposure_duration"), 0.01)
	exposure_progress = minf(exposure_progress + delta / exposure_duration, 1.0)

func _decay_exposure(delta: float) -> void:
	is_tracking_player = false
	exposure_progress = maxf(
		exposure_progress - _param("exposure_decay_per_second") * delta,
		0.0
	)

func _reset_exposure() -> void:
	exposure_progress = 0.0
	is_tracking_player = false

func _update_kid_behavior(delta: float) -> bool:
	if tourist_type != "kid":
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
	queue_redraw()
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
			_choose_destination()
			_set_travel_direction()
		return
	if tourist_type == "drunk_orca" and orca_pause_timer > 0.0:
		orca_pause_timer -= delta
		desired_velocity = Vector2.ZERO
		velocity = velocity.move_toward(Vector2.ZERO, delta * 80.0)
		if orca_pause_timer <= 0.0:
			_choose_destination()
			_set_travel_direction()
		return
	if tourist_type == "kid" and kid_pause_timer > 0.0:
		kid_pause_timer -= delta
		desired_velocity = Vector2.ZERO
		velocity = velocity.move_toward(Vector2.ZERO, delta * 180.0)
		if kid_pause_timer <= 0.0:
			_choose_destination()
			_set_travel_direction()
		return

	var arrival_radius := _param("destination_arrival_radius") + (22.0 if is_cluster_anchor else 0.0)
	if tourist_type == "drunk_orca":
		arrival_radius = 28.0
	if global_position.distance_to(destination) <= arrival_radius:
		if is_cluster_anchor:
			is_lecturing = true
			lecture_timer = rng.randf_range(
				float(type_params.get("lecture_duration_min", 4.8)),
				float(type_params.get("lecture_duration_max", 7.2))
			)
			desired_velocity = Vector2.ZERO
		elif tourist_type == "drunk_orca":
			orca_pause_timer = rng.randf_range(
				float(type_params.get("stumble_pause_min", 1.6)),
				float(type_params.get("stumble_pause_max", 3.2))
			)
			desired_velocity = Vector2.ZERO
		elif tourist_type == "kid":
			kid_pause_timer = rng.randf_range(0.55, 1.15)
			desired_velocity = Vector2.ZERO
		elif bool(type_params.get("takes_video", false)) or not bool(type_params.get("takes_photos", true)):
			_choose_destination()
			_set_travel_direction()
		else:
			_start_photo(true)
		return
	while travel_path_index < travel_path.size() and global_position.distance_to(travel_path[travel_path_index]) <= 22.0:
		travel_path_index += 1
	var travel_target := _current_travel_target()
	if avoidance_timer <= 0.0:
		var base_dir := global_position.direction_to(travel_target)
		var sway_vec := Vector2.ZERO
		if tourist_type == "drunk_orca":
			var perp := Vector2(-base_dir.y, base_dir.x)
			sway_vec = perp * sin(orca_sway_clock) * float(type_params.get("sway_amplitude", 34.0))
		desired_velocity = base_dir * walking_speed + sway_vec + _separation_force()
		var max_spd := walking_speed * (1.25 if tourist_type == "drunk_orca" else 1.0)
		if desired_velocity.length() > max_spd:
			desired_velocity = desired_velocity.normalized() * max_spd
	_move_with_current_velocity(delta)

func _choose_destination() -> void:
	if tourist_type == "drunk_orca":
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
	var choices: Array[int] = []
	for index in attractions.size():
		if attractions.size() == 1 or index != destination_index:
			choices.append(index)
	destination_index = choices[rng.randi_range(0, choices.size() - 1)]
	destination = attractions[destination_index]
	_plan_path_to_destination()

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

func _start_photo(at_destination: bool) -> void:
	photo_at_destination = at_destination
	var pre_angle := velocity.angle() if velocity.length_squared() > 4.0 else aim_angle
	state = CameraState.AIM
	_reset_exposure()
	desired_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_pick_camera_direction()
	# Start slightly off-target toward the tourist's walking heading so the lens
	# visibly pans into focus rather than snapping in a single frame.
	aim_angle = aim_target_angle - clampf(angle_difference(pre_angle, aim_target_angle) * 0.45, -0.55, 0.55)
	timer = _param("aim_duration")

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
		# Slow down while turning instead of instantly reversing direction.
		velocity *= maxf(1.0 - delta * 3.5, 0.65)
	else:
		position = next_position
	_bounce_inside_bounds()

func _foot_position() -> Vector2:
	return global_position + Vector2(0.0, BODY_FOOT_OFFSET)

func _body_collision_radius() -> float:
	if tourist_type == "kid":
		return KID_COLLISION_RADIUS
	if outfit_set == "north_pole":
		match _art_type():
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
	for child in player.get_children():
		if child is CollisionShape2D:
			return true
	return false

func _avoid_overlapping_player(next_position: Vector2) -> Vector2:
	if tourist_type == "kid" or not is_instance_valid(player) or not _player_has_collider():
		return next_position
	var delta_pos := next_position - position
	var current_foot := _foot_position()
	var next_foot := current_foot + delta_pos
	var player_foot := player.global_position
	var min_clearance := _body_collision_radius() + PLAYER_FOOT_RADIUS
	var next_dist := next_foot.distance_to(player_foot)
	if next_dist >= min_clearance or next_dist >= current_foot.distance_to(player_foot):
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
	var speed := maxf(desired_velocity.length(), _param("speed_min"))
	var forward_angle := velocity.angle()
	var turn_sign := -1.0 if rng.randf() < 0.5 else 1.0
	# Prefer a modest turn, widening it only when the nearby route is blocked.
	for angle_degrees in [28.0, 48.0, 72.0, 105.0, 140.0]:
		for side in [turn_sign, -turn_sign]:
			var direction := Vector2.from_angle(forward_angle + deg_to_rad(angle_degrees) * side)
			if not _inside_wall(position + direction * 34.0):
				desired_velocity = direction * speed
				avoidance_timer = 0.65
				return
	# Only reverse when every gentler direction is obstructed.
	desired_velocity = -velocity.normalized() * speed
	avoidance_timer = 0.8

func _assign_cluster_offsets() -> void:
	var idx := maxi(group_slot_index - 1, 0)
	var tier := idx / 3
	var lane := (idx % 3) - 1 # -1 (left), 0 (middle), +1 (right)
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
		# Gather in a loose two-tier viewing semi-circle around the guide facing the artwork!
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

	# Walking cluster cloud: position behind AND beside the guide (squeezing inward through narrow doors).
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
	if follower_recovery_path.is_empty() and _segment_crosses_wall(global_position, cluster_target):
		_plan_follower_recovery(cluster_target)
	if not follower_recovery_path.is_empty() and not _segment_crosses_wall(global_position, cluster_target):
		follower_recovery_path.clear()
		follower_recovery_index = 0
	while (
		follower_recovery_index < follower_recovery_path.size()
		and global_position.distance_to(follower_recovery_path[follower_recovery_index]) <= 20.0
	):
		follower_recovery_index += 1
	var target := cluster_target
	if follower_recovery_index < follower_recovery_path.size():
		target = follower_recovery_path[follower_recovery_index]

	var settle_dist := 14.0 if leader.is_lecturing else 10.0
	var distance := global_position.distance_to(target)
	if distance > settle_dist:
		var max_catchup_speed := _param("speed_max") * float(type_params.get("catchup_speed_multiplier", 1.85))
		var follow_speed := clampf(distance * 1.95, 16.0, max_catchup_speed)
		var old_position := global_position
		if avoidance_timer <= 0.0:
			desired_velocity = global_position.direction_to(target) * follow_speed + _separation_force()
			if desired_velocity.length() > follow_speed:
				desired_velocity = desired_velocity.normalized() * follow_speed
		_move_with_current_velocity(delta)
		if global_position.distance_to(old_position) < 0.25 and distance > 48.0:
			follower_stuck_timer += delta
		else:
			follower_stuck_timer = maxf(follower_stuck_timer - delta * 2.0, 0.0)
		if follower_stuck_timer >= 0.75:
			_plan_follower_recovery(cluster_target)
			follower_stuck_timer = 0.0
	else:
		# Apply gentle personal-space drift even while settled at a lecture!
		var sep := _separation_force()
		if sep.length_squared() > 25.0:
			desired_velocity = sep.limit_length(walking_speed * 0.65)
			_move_with_current_velocity(delta)
		else:
			desired_velocity = Vector2.ZERO
			velocity = velocity.move_toward(Vector2.ZERO, delta * 80.0)

func _segment_crosses_wall(from: Vector2, to: Vector2) -> bool:
	var distance := from.distance_to(to)
	var samples := maxi(ceili(distance / 8.0), 1)
	for sample_index in range(1, samples + 1):
		if _inside_wall(from.lerp(to, float(sample_index) / samples)):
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
	if tourist_type != "elderly":
		return
	if path_history.is_empty() or path_history.back().distance_to(global_position) >= 4.0:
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
	# Hold position until the predecessor has recorded enough path. This avoids
	# the group collapsing together immediately after spawning.
	return global_position

func _separation_force() -> Vector2:
	var base_radius := _param("separation_radius")
	var force := Vector2.ZERO
	for other in crowd:
		if other == self or not is_instance_valid(other):
			continue
		var same_group := _same_tour_group(other)
		var radius := base_radius * (0.88 if same_group else 1.0)
		var offset: Vector2 = global_position - other.global_position
		var distance := offset.length()
		if distance > 0.01 and distance < radius:
			var weight := 0.82 if same_group else 1.0
			force += offset / distance * (1.0 - distance / radius) * weight
	return force * _param("separation_strength")

func _same_tour_group(other: Node) -> bool:
	if tourist_type == "drunk_orca" and other.tourist_type == "drunk_orca":
		return hangout_anchor.distance_to(other.hangout_anchor) < 10.0
	if tourist_type != "elderly" or other.tourist_type != "elderly":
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

func _build_line_barrier() -> void:
	line_barrier = StaticBody2D.new()
	line_barrier.collision_layer = 1
	line_barrier.collision_mask = 0
	var collision := CollisionShape2D.new()
	line_barrier_shape = RectangleShape2D.new()
	line_barrier_shape.size = Vector2(44.0, 28.0)
	collision.shape = line_barrier_shape
	line_barrier.add_child(collision)
	add_child(line_barrier)

func _update_line_barrier() -> void:
	if not is_instance_valid(previous_group_member):
		line_barrier.collision_layer = 0
		return
	var foot_anchor := Vector2(0.0, BODY_FOOT_OFFSET)
	var prev_foot := to_local(previous_group_member.global_position) + foot_anchor
	var link := prev_foot - foot_anchor
	line_barrier.position = foot_anchor + link * 0.5
	line_barrier.rotation = link.angle()
	line_barrier_shape.size.x = maxf(link.length() + 8.0, 28.0)

func _param(key: String) -> float:
	return float(type_params.get(key, params[key]))

func _check_kid_collision() -> void:
	if collision_cooldown > 0.0:
		return
	var hit_distance := minf(
		global_position.distance_to(player.global_position),
		_foot_position().distance_to(player.global_position)
	)
	if hit_distance <= float(type_params.collision_radius):
		player.apply_knockback(global_position, float(type_params.knockback_speed), float(type_params.knockback_duration))
		collision_cooldown = float(type_params.knockback_cooldown)

func _try_start_kid_dash() -> void:
	if kid_dash_cooldown_timer > 0.0:
		return
	var to_player := player.global_position - global_position
	var player_distance := to_player.length()
	if (
		player_distance <= float(type_params.collision_radius)
		or player_distance > float(type_params.dash_detection_radius)
	):
		return
	var facing := velocity.normalized() if velocity.length_squared() > 1.0 else desired_velocity.normalized()
	if facing.length_squared() < 0.5:
		return
	var half_fov := deg_to_rad(float(type_params.dash_fov_degrees) * 0.5)
	if absf(facing.angle_to(to_player.normalized())) > half_fov or _view_blocked():
		return
	kid_dash_direction = to_player.normalized()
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
	position = next_position
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.y = clampf(position.y, bounds.position.y, bounds.end.y)

func _closest_attraction() -> Vector2:
	if attractions.is_empty():
		return global_position
	var closest := attractions[0]
	var closest_distance := global_position.distance_squared_to(closest)
	for attraction in attractions:
		var distance := global_position.distance_squared_to(attraction)
		if distance < closest_distance:
			closest = attraction
			closest_distance = distance
	return closest

func _pick_camera_direction() -> void:
	var artwork_target := destination if destination_index >= 0 else _closest_attraction()
	var artwork_direction := global_position.direction_to(artwork_target)
	if artwork_direction.length_squared() < 0.5:
		artwork_direction = Vector2.RIGHT
	var random_direction := Vector2.from_angle(rng.randf_range(0.0, TAU))
	var bias := clampf(_param("artwork_aim_bias"), 0.0, 1.0)
	var blended_direction := random_direction.lerp(artwork_direction, bias).normalized()
	var aim_jitter := _param("aim_jitter_degrees")
	aim_target_angle = (
		blended_direction.angle()
		+ deg_to_rad(rng.randf_range(-aim_jitter, aim_jitter))
	)
	aim_retarget_timer = rng.randf_range(_param("aim_retarget_min"), _param("aim_retarget_max"))

func _inside_wall(point: Vector2) -> bool:
	for wall in walls:
		if wall.grow(18.0).has_point(point):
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
	var relative := (player.global_position - global_position).rotated(-aim_angle)
	var half_fov := deg_to_rad(fov_degrees * 0.5)
	var angle_to_player := absf(relative.angle())
	return (
		relative.length() > 18.0
		and relative.length() < view_radius
		and angle_to_player < half_fov
		and not _view_blocked()
	)

func _view_blocked() -> bool:
	for step in range(1, 12):
		if _inside_wall(global_position.lerp(player.global_position, step / 12.0)):
			return true
	return false

func _camera_ray_endpoint(ray_angle: float) -> Vector2:
	var ray_start := global_position
	var ray_end := ray_start + Vector2.from_angle(ray_angle) * view_radius
	var nearest_distance := view_radius
	for wall: Rect2 in walls:
		var top_left := wall.position
		var top_right := Vector2(wall.end.x, wall.position.y)
		var bottom_right := wall.end
		var bottom_left := Vector2(wall.position.x, wall.end.y)
		var edges := [
			[top_left, top_right],
			[top_right, bottom_right],
			[bottom_right, bottom_left],
			[bottom_left, top_left],
		]
		for edge in edges:
			var intersection: Variant = Geometry2D.segment_intersects_segment(
				ray_start,
				ray_end,
				edge[0],
				edge[1]
			)
			if intersection != null:
				nearest_distance = minf(nearest_distance, ray_start.distance_to(intersection))
	return Vector2.from_angle(ray_angle) * nearest_distance

func _draw_camera_cone(canvas: CanvasItem) -> void:
	var takes_video := bool(type_params.get("takes_video", false))
	var is_video := takes_video and state == CameraState.AIM
	var idle_color := (
		CAMERA_CONE_VIDEO_COLOR
		if is_video
		else CAMERA_CONE_IDLE_COLOR
	)
	var color := idle_color.lerp(CAMERA_CONE_LOCKED_COLOR, exposure_progress)
	if state == CameraState.FLASH:
		color = CAMERA_CONE_FLASH_COLOR
	var half_fov := deg_to_rad(fov_degrees * 0.5)
	var cone_origin := Vector2(18, 0).rotated(aim_angle)
	var arc_points := PackedVector2Array()
	var arc_segments := 24
	for index in range(arc_segments + 1):
		var arc_angle := aim_angle - half_fov + half_fov * 2.0 * index / arc_segments
		arc_points.append(_camera_ray_endpoint(arc_angle))
	# Draw a triangle fan because wall-clipped rays may create a concave outline.
	# A single concave polygon can fail Godot's triangulation at sharp corners.
	for index in arc_segments:
		var first := arc_points[index]
		var second := arc_points[index + 1]
		if absf((first - cone_origin).cross(second - cone_origin)) > 0.01:
			canvas.draw_colored_polygon(PackedVector2Array([cone_origin, first, second]), color)
	var outline := PackedVector2Array([cone_origin])
	outline.append_array(arc_points)
	outline.append(cone_origin)
	canvas.draw_polyline(outline, color.lightened(0.35), 2.0)

## Drawn beneath the character sprite: camera cone and ground shadow.
func _draw_under_layer() -> void:
	if state == CameraState.AIM or state == CameraState.FLASH:
		_draw_camera_cone(under_layer)
	if _uses_sprite():
		under_layer.draw_set_transform(Vector2(0.0, BODY_FOOT_OFFSET), 0.0, Vector2(1.0, 0.38))
		var shadow_radius := 13.0 if _art_type() == "kid" else 16.0
		if outfit_set == "north_pole" and _art_type() != "kid":
			shadow_radius = 27.0 if _art_type() in ["regular", "influencer", "guide"] else 22.0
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
		draw_string(
			ThemeDB.fallback_font,
			Vector2(-18, 35),
			type_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			Color("#222536")
		)
	if is_tour_guide:
		# A short pole and bright triangular flag keep the guide readable at a glance.
		draw_line(Vector2(11, -13), Vector2(11, -52), Color("#5a4632"), 3.0)
		draw_colored_polygon(
			PackedVector2Array([Vector2(12, -51), Vector2(34, -44), Vector2(12, -37)]),
			Color("#f04f4f")
		)
	if bool(type_params.get("takes_video", false)) and state == CameraState.AIM:
		draw_circle(Vector2(-25, -30), 5.0, Color("#ff1744"))
		draw_string(
			ThemeDB.fallback_font,
			Vector2(-17, -26),
			"REC",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			Color("#ff1744")
		)
	if state == CameraState.AIM and not bool(type_params.get("takes_video", false)):
		draw_arc(
			Vector2.ZERO,
			23.0,
			-PI / 2.0,
			-PI / 2.0 + TAU * (timer / _param("aim_duration")),
			24,
			Color.WHITE,
			3.0
		)

## Gameplay cues drawn above the character sprite.
func _draw_status_marks() -> void:
	var head := _head_top()
	if tourist_type == "drunk_orca":
		# Floating gouache tipsy hiccup bubbles rising above the Orca's beanie!
		for b_idx in 3:
			var phase := fmod(orca_sway_clock * 0.38 + float(b_idx) * 0.33, 1.0)
			var bx := sin(orca_sway_clock * 1.4 + float(b_idx) * 2.1) * 9.0 + float(b_idx - 1) * 6.0
			var by := head - 6.0 - phase * 22.0
			var br := lerpf(2.2, 4.4, float(b_idx) * 0.45)
			var ba := sin(phase * PI) * 0.82
			draw_circle(Vector2(bx, by), br, Color(0.98, 0.90, 0.62, ba * 0.55))
			draw_arc(Vector2(bx, by), br, 0.0, TAU, 14, Color(0.36, 0.52, 0.64, ba), 1.2)
	if bool(type_params.get("takes_video", false)) and state == CameraState.AIM:
		# Blinking REC tag above the head.
		var blink := int(Time.get_ticks_msec() / 500) % 2 == 0
		var tag_position := Vector2(-15, head - 12)
		draw_circle(tag_position, 4.5, Color("#e0103a") if blink else Color("#e0103a", 0.35))
		draw_string(ThemeDB.fallback_font, tag_position + Vector2(7, 4), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#b0153a"))
	if state == CameraState.AIM and not bool(type_params.get("takes_video", false)):
		# Shutter countdown ring above the head.
		var ring_center := Vector2(0, head - 12)
		draw_circle(ring_center, 9.0, Color(0.13, 0.15, 0.2, 0.55))
		draw_arc(
			ring_center,
			7.0,
			-PI / 2.0,
			-PI / 2.0 + TAU * clampf(timer / _param("aim_duration"), 0.0, 1.0),
			24,
			Color.WHITE,
			2.5
		)
