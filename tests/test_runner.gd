extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const MENU_SCENE := preload("res://menu.tscn")
const STAGE_CATALOG := preload("res://scripts/stage_catalog.gd")
const TOURIST_SCRIPT := preload("res://scripts/tourist.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")

var failures := 0
var assertions := 0
var game_params: Dictionary

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var suite_temp_save := "user://_test_stage_progress.json"
	STAGE_CATALOG.save_path_override = suite_temp_save
	STAGE_CATALOG.reset_progress()
	game_params = JSON.parse_string(FileAccess.get_file_as_string("res://config/game_params.json"))
	await _test_tourist_archetypes()
	await _test_travel_and_photo_cycle()
	await _test_camera_exposure_fairness()
	await _test_separation()
	await _test_tourist_body_collision()
	await _test_elderly_follow_guide()
	await _test_seeded_crowd_is_reproducible()
	await _test_density_controls_crowd_size()
	await _test_astar_travel_paths()
	await _test_player_starts_outside_camera_frames()
	await _test_elderly_group_size_distribution()
	await _test_crowd_reaches_photo_state()
	await _test_structures_block_camera_view()
	await _test_controls()
	await _test_artwork_and_entry_exit()
	await _test_sanity_system()
	await _test_level_geometry_and_floor_switch()
	await _test_player_poses()
	await _test_tourist_poses()
	await _test_editorial_scene_and_hud()
	await _test_stage_menu_and_progression()
	await _test_collection_gallery()
	await _test_ending_photo_scrapbook()
	await _test_north_pole_stage_and_ice_physics()
	await _test_smart_camera_framing_and_itineraries()
	await _test_difficulty_quota_fail_and_paparazzi()
	await _test_hawaii_rainforest_side_scroller()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(suite_temp_save))
	STAGE_CATALOG.save_path_override = ""
	if failures == 0:
		print("PASS: %d assertions" % assertions)
		quit(0)
	else:
		printerr("FAIL: %d of %d assertions failed" % [failures, assertions])
		quit(1)

func _expect(condition: bool, message: String) -> void:
	assertions += 1
	if condition:
		print("  ✓ %s" % message)
	else:
		failures += 1
		printerr("  ✗ %s" % message)

func _spawn_config(player: CharacterBody2D, archetype: String, type_params: Dictionary, agents: Array, seed_value := 7) -> Dictionary:
	return {
		"player": player,
		"attractions": PackedVector2Array([Vector2(300, 100), Vector2(600, 300), Vector2(200, 600)]),
		"seed": seed_value,
		"bounds": Rect2(0, 0, 900, 900),
		"walls": [],
		"params": game_params.tourist,
		"archetype": archetype,
		"type_params": type_params,
		"crowd": agents
	}

func _add_tourist(config: Dictionary, position: Vector2) -> CameraTourist:
	var tourist := TOURIST_SCRIPT.new()
	tourist.position = position
	tourist.setup(config)
	get_root().add_child(tourist)
	tourist.set_physics_process(false)
	return tourist

func _test_tourist_archetypes() -> void:
	print("Tourist archetypes")
	var player := _make_player()
	var agents: Array = []
	var kid := TOURIST_SCRIPT.new()
	var influencer := TOURIST_SCRIPT.new()
	agents.assign([kid, influencer])
	kid.position = Vector2(100, 100)
	influencer.position = Vector2(200, 100)
	kid.setup(_spawn_config(player, "kid", game_params.tourist_types.kid, agents, 30))
	influencer.setup(_spawn_config(player, "influencer", game_params.tourist_types.influencer, agents, 31))
	get_root().add_child(kid)
	get_root().add_child(influencer)
	kid.set_physics_process(false)
	influencer.set_physics_process(false)
	_expect(not bool(kid.type_params.takes_photos), "kid travels without taking photos")
	_expect(kid.walking_speed > float(game_params.tourist.speed_max), "kid receives its fast speed multiplier")
	kid.velocity = Vector2.RIGHT * kid.walking_speed
	player.position = kid.position + Vector2(120, 0)
	kid._try_start_kid_dash()
	_expect(kid.kid_dash_timer > 0.0, "kid dashes when the player is close and inside its view cone")
	_expect(kid.kid_dash_direction.is_equal_approx(Vector2.RIGHT), "kid locks its dash toward the detected player")
	var first_cooldown := kid.kid_dash_cooldown_timer
	kid.kid_dash_timer = 0.0
	kid._try_start_kid_dash()
	_expect(is_equal_approx(kid.kid_dash_cooldown_timer, first_cooldown), "kid cannot dash again during cooldown")
	player.position = kid.position + Vector2(20, 0)
	kid.collision_cooldown = 0.0
	kid._check_kid_collision()
	_expect(player.knockback_timer > 0.0, "kid knocks the player over on contact")
	_expect(bool(influencer.type_params.takes_video), "influencer records continuous video")
	_expect(influencer.state == CameraTourist.CameraState.AIM, "influencer starts in its camera state")
	_expect(is_equal_approx(influencer.view_radius, 260.0), "influencer uses its extended view radius")
	var artwork_angle := influencer.global_position.angle_to_point(influencer.destination)
	var aim_difference := absf(angle_difference(artwork_angle, influencer.aim_target_angle))
	_expect(aim_difference > 0.001, "camera direction is not locked exactly onto artwork")
	_expect(aim_difference < deg_to_rad(70.0), "camera direction remains biased toward artwork")
	kid.queue_free()
	influencer.queue_free()
	player.queue_free()
	await process_frame

func _test_travel_and_photo_cycle() -> void:
	print("Travel and photo cycle")
	var player := CharacterBody2D.new()
	get_root().add_child(player)
	var agents: Array = []
	var tourist := TOURIST_SCRIPT.new()
	agents.append(tourist)
	tourist.position = Vector2(100, 100)
	tourist.setup(_spawn_config(player, "regular", game_params.tourist_types.regular, agents, 55))
	get_root().add_child(tourist)
	tourist.set_physics_process(false)
	_expect(tourist.state == CameraTourist.CameraState.TRAVEL, "regular tourist starts by travelling toward art")
	var first_destination := tourist.destination_index
	tourist.travel_photo_timer = 0.0
	tourist._physics_process(0.016)
	_expect(tourist.state == CameraTourist.CameraState.AIM and not tourist.photo_at_destination, "tourist can stop for a picture along the route")
	tourist.state = CameraTourist.CameraState.COOLDOWN
	tourist.timer = 0.0
	tourist._physics_process(0.016)
	_expect(tourist.state == CameraTourist.CameraState.TRAVEL and tourist.destination_index == first_destination, "tourist resumes the same trip after a route photo")
	tourist.global_position = tourist.destination
	tourist._physics_process(0.016)
	_expect(tourist.state == CameraTourist.CameraState.AIM and tourist.photo_at_destination, "tourist takes a picture after reaching artwork")
	tourist.state = CameraTourist.CameraState.COOLDOWN
	tourist.timer = 0.0
	tourist._physics_process(0.016)
	_expect(tourist.state == CameraTourist.CameraState.TRAVEL and tourist.destination_index != first_destination, "tourist chooses another artwork after the destination photo")
	tourist.queue_free()
	player.queue_free()
	await process_frame

func _test_camera_exposure_fairness() -> void:
	print("Camera exposure fairness")
	var player := _make_player()
	var agents: Array = []
	var tourist := _add_tourist(
		_spawn_config(player, "regular", game_params.tourist_types.regular, agents, 57),
		Vector2(100, 100)
	)
	agents.append(tourist)
	tourist.state = CameraTourist.CameraState.AIM
	tourist.aim_angle = 0.0
	tourist.aim_target_angle = 0.0
	player.global_position = tourist.global_position + Vector2(120, 0)
	tourist._reset_exposure()
	var exposure_duration := float(game_params.tourist.exposure_duration)
	tourist._update_exposure(exposure_duration * 0.5)
	_expect(tourist.is_tracking_player, "camera reports when it is actively tracking the player")
	_expect(
		is_equal_approx(tourist.exposure_progress, 0.5),
		"time inside a camera frame builds gradual exposure"
	)
	player.global_position = tourist.global_position + Vector2(-120, 0)
	var exposure_before_decay := tourist.exposure_progress
	tourist._update_exposure(0.1)
	_expect(not tourist.is_tracking_player, "leaving the frame breaks the camera lock")
	_expect(
		tourist.exposure_progress < exposure_before_decay,
		"exposure cools down after the player escapes"
	)

	var photo_events: Array[int] = [0]
	tourist.photographed.connect(func(): photo_events[0] += 1)
	tourist.exposure_progress = 0.99
	tourist.timer = 0.0
	tourist._update_camera_state(0.0)
	_expect(photo_events[0] == 0, "an incomplete camera lock does not damage the player")
	tourist.state = CameraTourist.CameraState.AIM
	tourist.exposure_progress = 1.0
	tourist.timer = 0.0
	tourist._update_camera_state(0.0)
	_expect(photo_events[0] == 1, "a completed camera lock triggers the photograph")
	tourist.queue_free()
	player.queue_free()
	await process_frame

func _test_separation() -> void:
	print("Crowd separation")
	var player := CharacterBody2D.new()
	get_root().add_child(player)
	var agents: Array = []
	var first := TOURIST_SCRIPT.new()
	var second := TOURIST_SCRIPT.new()
	agents.assign([first, second])
	first.position = Vector2(100, 100)
	second.position = Vector2(115, 100)
	first.setup(_spawn_config(player, "regular", game_params.tourist_types.regular, agents, 10))
	second.setup(_spawn_config(player, "regular", game_params.tourist_types.regular, agents, 11))
	get_root().add_child(first)
	get_root().add_child(second)
	first.set_physics_process(false)
	second.set_physics_process(false)
	_expect(first._separation_force().x < 0.0, "nearby tourist pushes the first tourist away")
	_expect(second._separation_force().x > 0.0, "separation force is reciprocal")
	first.queue_free()
	second.queue_free()
	player.queue_free()
	await process_frame

func _test_tourist_body_collision() -> void:
	print("Player-tourist body collision across all archetypes")
	var archetypes := [
		["regular", game_params.tourist_types.regular, false],
		["influencer", game_params.tourist_types.influencer, false],
		["kid", game_params.tourist_types.kid, false],
		["elderly", game_params.tourist_types.elderly, true],
	]
	for entry in archetypes:
		var arch_name: String = entry[0]
		var arch_params: Dictionary = entry[1]
		var as_guide: bool = entry[2]
		var player := _make_player()
		var agents: Array = []
		var cfg := _spawn_config(player, arch_name, arch_params, agents, 77)
		cfg.is_tour_guide = as_guide
		var tourist := _add_tourist(cfg, Vector2(300, 300))
		agents.append(tourist)
		await physics_frame
		await physics_frame
		_expect(tourist.body_collider != null, "%s builds a solid foot StaticBody2D" % ("guide" if as_guide else arch_name))
		# Place player to the left of the tourist's foot point and try to walk straight through.
		var foot_pos := tourist._foot_position()
		player.global_position = foot_pos + Vector2(-46.0, 0.0)
		for _step in 20:
			player.velocity = Vector2(220.0, 0.0)
			player.move_and_slide()
		_expect(
			player.global_position.x < foot_pos.x - 10.0,
			"player cannot walk through %s tourist" % ("tour guide" if as_guide else arch_name)
		)
		tourist.queue_free()
		player.queue_free()
		await process_frame

	# Also verify a walking non-kid tourist does not step onto a stationary player.
	var still_player := _make_player()
	still_player.global_position = Vector2(360, 316)
	var walkers: Array = []
	var walker := _add_tourist(_spawn_config(still_player, "regular", game_params.tourist_types.regular, walkers, 88), Vector2(300, 300))
	walkers.append(walker)
	walker.desired_velocity = Vector2(60.0, 0.0)
	walker.velocity = Vector2(60.0, 0.0)
	for _step in 30:
		walker._move_with_current_velocity(0.05)
	var min_clearance := walker._body_collision_radius() + CameraTourist.PLAYER_FOOT_RADIUS
	_expect(
		walker._foot_position().distance_to(still_player.global_position) >= min_clearance - 0.5,
		"walking tourist yields/slides instead of overlapping a stationary player"
	)
	walker.queue_free()
	still_player.queue_free()
	await process_frame

func _test_elderly_follow_guide() -> void:
	print("Tour group 2D cluster flocking and lecture stops")
	var player := CharacterBody2D.new()
	get_root().add_child(player)
	var agents: Array = []
	var guide := TOURIST_SCRIPT.new()
	var follower_a := TOURIST_SCRIPT.new()
	var follower_b := TOURIST_SCRIPT.new()
	agents.assign([guide, follower_a, follower_b])
	var guide_config := _spawn_config(player, "elderly", game_params.tourist_types.elderly, agents, 20)
	guide_config.is_tour_guide = true
	guide.position = Vector2(220, 220)
	guide.setup(guide_config)

	var fa_config := _spawn_config(player, "elderly", game_params.tourist_types.elderly, agents, 21)
	fa_config.group_guide = guide
	fa_config.previous_group_member = guide
	fa_config.group_slot_index = 1
	fa_config.group_member_total = 6
	follower_a.position = Vector2(180, 195)
	follower_a.setup(fa_config)

	var fb_config := _spawn_config(player, "elderly", game_params.tourist_types.elderly, agents, 22)
	fb_config.group_guide = guide
	fb_config.previous_group_member = follower_a
	fb_config.group_slot_index = 3
	fb_config.group_member_total = 6
	follower_b.position = Vector2(190, 202)
	follower_b.setup(fb_config)

	get_root().add_child(guide)
	get_root().add_child(follower_a)
	get_root().add_child(follower_b)
	guide.set_physics_process(false)
	follower_a.set_physics_process(false)
	follower_b.set_physics_process(false)

	_expect(follower_a.group_guide == guide, "tour group follower is linked to its guide")
	_expect(
		follower_a.line_barrier == null and follower_a.body_collider != null,
		"tour group uses individual body colliders instead of an invisible line wall"
	)
	_expect(
		not is_equal_approx(follower_a.cluster_side_offset, follower_b.cluster_side_offset),
		"followers receive distinct 2D lateral offsets around the guide"
	)
	_expect(
		follower_a._separation_force().length() > 0.0,
		"nearby tour groupmates maintain personal-space separation instead of stacking"
	)

	guide.path_history.assign([Vector2(0, 0), Vector2(40, 0), Vector2(40, 40)])
	var curved_target := follower_a._path_target_behind(guide, 36.0)
	_expect(curved_target.is_equal_approx(Vector2(40, 4)), "cluster spine follows the guide's curved path")

	# Reaching an artwork makes the guide stop and lecture while followers fan into a viewing arc!
	guide.global_position = guide.destination + Vector2(0.0, 50.0)
	guide._travel_to_destination(0.016)
	_expect(guide.is_lecturing and guide.lecture_timer > 3.0, "tour guide pauses at exhibits to give a lecture")
	var lec_a := follower_a._compute_cluster_target(guide)
	var lec_b := follower_b._compute_cluster_target(guide)
	_expect(lec_a.distance_to(lec_b) > 25.0, "followers fan out into a 2D viewing arc during a guide lecture")

	guide.queue_free()
	follower_a.queue_free()
	follower_b.queue_free()
	player.queue_free()
	await process_frame

	# Also verify spawned tour groups in Main form a real 2D cluster (non-collinear) rather than a 1D ray.
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	for t in game.crowd_nodes:
		t.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var existing: Array[Vector2] = []
	var cluster_pts: Array[Vector2] = game._sample_elderly_cluster_positions(rng, existing, 7)
	var axis := (cluster_pts[1] - cluster_pts[0]).normalized()
	var max_perp_spread := 0.0
	for idx in range(2, cluster_pts.size()):
		var rel := cluster_pts[idx] - cluster_pts[0]
		max_perp_spread = maxf(max_perp_spread, absf(axis.cross(rel)))
	_expect(cluster_pts.size() == 7 and max_perp_spread > 22.0, "spawned tour group forms a 2D crowd cluster rather than a straight line")
	game.queue_free()
	await process_frame

func _test_seeded_crowd_is_reproducible() -> void:
	print("Seeded crowd spawning")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	game.game_params.crowd.seed = 424242
	var first_layout := await _respawn_and_capture(game)
	var second_layout := await _respawn_and_capture(game)
	_expect(first_layout == second_layout, "same master seed reproduces tourist types and positions")
	_expect(first_layout.size() == game.crowd_count, "seeded spawn still creates the configured crowd size")
	var regular_count := 0
	for tourist_data in first_layout:
		if tourist_data[0] == "regular":
			regular_count += 1
	_expect(regular_count >= int(game.game_params.crowd.minimum_regular_photographers), "crowd always includes regular photographers")
	game.queue_free()
	await process_frame

func _test_density_controls_crowd_size() -> void:
	print("Area-based crowd density")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var base_count: int = game._crowd_count_for_current_floor()
	var base_density := float(game.game_params.crowd.tourists_per_100k_pixels)
	game.game_params.crowd.tourists_per_100k_pixels = base_density * 2.0
	var doubled_count: int = game._crowd_count_for_current_floor()
	_expect(base_count > 0, "configured density creates tourists from usable floor area")
	_expect(abs(doubled_count - base_count * 2) <= 1, "doubling density approximately doubles tourist count")
	_expect(not game.game_params.crowd.has("count"), "crowd size no longer uses a fixed count")
	game.queue_free()
	await process_frame

func _test_astar_travel_paths() -> void:
	print("A* tourist navigation")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var routed_tourist: CameraTourist
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
		if tourist.travel_path.size() > 2:
			routed_tourist = tourist
			break
	_expect(game.tourist_navigation != null, "floor builds one shared A* navigation grid")
	_expect(routed_tourist != null, "tourists receive waypoint paths to artwork")
	if routed_tourist != null:
		var all_waypoints_walkable := true
		for waypoint in routed_tourist.travel_path:
			var cell: Vector2i = routed_tourist._navigation_cell_for(waypoint)
			if game.tourist_navigation.is_point_solid(cell):
				all_waypoints_walkable = false
				break
		_expect(all_waypoints_walkable, "A* path avoids wall and cover clearance cells")
		var desk: MuseumWall = game.get_node("Level0/Walls/RegistrationDesk")
		var desk_rect := desk.world_rect()
		routed_tourist.global_position = Vector2(desk_rect.position.x - 45.0, desk.global_position.y)
		var recovery_target := Vector2(desk_rect.end.x + 45.0, desk.global_position.y)
		_expect(routed_tourist._segment_crosses_wall(routed_tourist.global_position, recovery_target), "follower detects a wall cutting across its trail target")
		routed_tourist._plan_follower_recovery(recovery_target)
		_expect(routed_tourist.follower_recovery_path.size() > 2, "stuck follower receives an A* recovery route around the wall")
	game.queue_free()
	await process_frame

func _test_player_starts_outside_camera_frames() -> void:
	print("Safe entrance spawning")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var all_cameras_safe := true
	var all_tourists_outside_safe_radius := true
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
		if tourist.global_position.distance_to(game.player.global_position) < game.start_exclusion_radius:
			all_tourists_outside_safe_radius = false
		if tourist.state == CameraTourist.CameraState.AIM and tourist._player_is_in_frame():
			all_cameras_safe = false
	_expect(all_tourists_outside_safe_radius, "tourists spawn outside the entrance safe radius")
	_expect(all_cameras_safe, "player starts outside every active camera frame")
	game.queue_free()
	await process_frame

func _test_elderly_group_size_distribution() -> void:
	print("Elderly group size distribution")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var sample_rng := RandomNumberGenerator.new()
	sample_rng.seed = 9001
	var sample_total := 0.0
	var observed_sizes: Dictionary = {}
	for index in 2000:
		var sample: int = game._sample_elderly_group_size(sample_rng, game.game_params.tourist_types.elderly, 20)
		sample_total += sample
		observed_sizes[sample] = true
	var sample_mean := sample_total / 2000.0
	_expect(absf(sample_mean - float(game.game_params.tourist_types.elderly.group_size)) < 0.25, "random group length is centered on configured group_size")
	_expect(observed_sizes.size() > 3, "elderly groups spawn with varied lengths")
	_expect(not observed_sizes.has(int(game.game_params.tourist_types.elderly.group_size_min) - 1), "group length respects configured minimum")
	_expect(not observed_sizes.has(int(game.game_params.tourist_types.elderly.group_size_max) + 1), "group length respects configured maximum")
	game.queue_free()
	await process_frame

func _test_crowd_reaches_photo_state() -> void:
	print("Live crowd photo cycle")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var saw_camera_state := false
	var saw_photo_flash := false
	var first_camera_time := 0.0
	for step in 900:
		for tourist in game.crowd_nodes:
			tourist.set_physics_process(false)
			tourist._physics_process(0.1)
			if tourist.state == CameraTourist.CameraState.AIM or tourist.state == CameraTourist.CameraState.FLASH:
				saw_camera_state = true
				first_camera_time = step * 0.1
			if tourist.state == CameraTourist.CameraState.FLASH:
				saw_photo_flash = true
		if saw_camera_state and saw_photo_flash:
			break
	_expect(saw_camera_state, "a live crowd reaches a camera state within 90 seconds")
	if saw_camera_state:
		print("    first camera state: %.1fs" % first_camera_time)
	_expect(saw_photo_flash, "a regular photographer reaches the flash state")
	game.queue_free()
	await process_frame

func _test_structures_block_camera_view() -> void:
	print("Camera cover structures")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	var cover_count := 0
	for structure in game.get_node("Level0/Walls").get_children():
		if structure.structure_type != "wall":
			cover_count += 1
	_expect(cover_count >= 4, "museum floor contains desks, kiosks, and columns")
	var desk: MuseumWall = game.get_node("Level0/Walls/RegistrationDesk")
	var desk_rect := desk.world_rect()
	var player := CharacterBody2D.new()
	player.position = Vector2(desk_rect.end.x + 25.0, desk.global_position.y)
	get_root().add_child(player)
	var tourist := TOURIST_SCRIPT.new()
	tourist.position = Vector2(desk_rect.position.x - 25.0, desk.global_position.y)
	var agents: Array = [tourist]
	var cover_config := _spawn_config(player, "influencer", game_params.tourist_types.influencer, agents, 80)
	cover_config.walls = game.get_node("Level0").wall_rects()
	tourist.setup(cover_config)
	get_root().add_child(tourist)
	tourist.set_physics_process(false)
	tourist.aim_angle = tourist.global_position.angle_to_point(player.global_position)
	_expect(not tourist._player_is_in_frame(), "registration desk hides the player from the camera")
	var clipped_endpoint := tourist._camera_ray_endpoint(0.0)
	_expect(clipped_endpoint.length() < tourist.view_radius, "rendered camera cone stops at the registration desk")
	tourist.walls = []
	_expect(tourist._player_is_in_frame(), "same camera sees the player when cover is removed")
	_expect(is_equal_approx(tourist._camera_ray_endpoint(0.0).length(), tourist.view_radius), "camera cone reaches full range without cover")
	tourist.queue_free()
	player.queue_free()
	game.queue_free()
	await process_frame

func _make_player() -> CharacterBody2D:
	var player := CharacterBody2D.new()
	player.set_script(PLAYER_SCRIPT)
	player.configure(game_params.player)
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 17.0
	collision.shape = shape
	player.add_child(collision)
	get_root().add_child(player)
	player.set_physics_process(false)
	return player

func _test_controls() -> void:
	print("Controls")
	var player := _make_player()
	var start := player.position
	Input.action_press("ui_right")
	player._physics_process(0.1)
	Input.action_release("ui_right")
	_expect(player.position.x > start.x, "directional input moves the player")
	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
	player.velocity = Vector2.ZERO
	player.last_move_direction = Vector2.RIGHT
	Input.action_press("dash")
	player._physics_process(0.016)
	Input.action_release("dash")
	player._physics_process(0.016)
	_expect(player.dash_timer > 0.0, "dash input starts a dash")
	_expect(player.velocity.length() >= player.dash_speed - 0.1, "dash reaches configured speed")
	var dash_trails := get_nodes_in_group("dash_trails")
	_expect(not dash_trails.is_empty(), "dashing creates a fading player trail")
	for trail in dash_trails:
		trail.queue_free()
	player.queue_free()
	await process_frame

func _test_artwork_and_entry_exit() -> void:
	print("Artwork, entrance, and exit")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	game.player.set_physics_process(false)
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(game.player.position.is_equal_approx(game.start_position), "player enters at the entrance marker")
	var artwork_index := -1
	for index in game.attractions.size():
		if game.attractions[index].floor == game.current_floor:
			artwork_index = index
			break
	_expect(artwork_index >= 0, "current floor contains artwork")
	if artwork_index >= 0:
		var artwork: MuseumArtwork = game.attractions[artwork_index].node
		game.player.global_position = artwork.global_position
		game._process(0.05)
		_expect(not game.visited_attractions[artwork_index], "standing at the artwork does not count as viewing")
		game.player.global_position = artwork.viewing_position()
		_expect(artwork.contains_world_point(game.player.global_position), "standing on the carpet counts as viewing")
		game._process(game.artwork_view_duration + 0.05)
		_expect(game.visited_attractions[artwork_index], "viewing for the required duration visits artwork")
		_expect(artwork.visited, "visited artwork updates its visual state")
	game.player.position = game.exit_position
	game._process(0.016)
	_expect(not game.game_over, "exit stays locked until every exhibit is photographed")
	game.visited_attractions.fill(true)
	game._sync_exit_marker()
	game._process(0.016)
	_expect(game.game_over and not game.stage_failed, "reaching the exit after photographing all exhibits completes the visit")
	_expect(not game.player.is_physics_processing(), "controls stop after exiting")
	game.queue_free()
	await process_frame

func _test_sanity_system() -> void:
	print("Sanity system")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
	var initial_sanity: float = game.sanity
	for exposure in 2:
		game.player.invulnerable = false
		game._on_photographed()
	_expect(game.sanity < initial_sanity, "photos reduce sanity")
	_expect(game.camera_shake_timer > 0.0, "a photo impact starts camera shake")
	_expect(game.flash_overlay.color.a >= 0.8, "a photo creates a strong screen flash")
	_expect(game.damage_tint_overlay.color.a > 0.0, "a photo adds a lingering damage tint")
	_expect(game.sanity_vignette.damage_pulse > 0.0, "sanity damage pulses the screen edges")
	_expect(not get_nodes_in_group("impact_effects").is_empty(), "a photo creates impact particles")
	_expect(game.sanity < game.sanity_impaired_threshold, "repeated photos push sanity below the critical impairment threshold")
	game._update_sanity_ui()
	_expect(game.player.sanity_impaired, "critical sanity impairs the player")
	_expect(game.player.sanity_reverse_controls, "impaired controls are reversed")
	var damaged_sanity: float = game.sanity
	game._process(1.0)
	_expect(game.sanity > damaged_sanity, "sanity recovers over time")
	game.player.invulnerable = false
	game._on_photographed()
	_expect(is_zero_approx(game.sanity) and game.game_over and game.stage_failed, "hitting 0 sanity triggers Sanity Collapse game over")
	game.queue_free()
	await process_frame

func _test_level_geometry_and_floor_switch() -> void:
	print("Level geometry and floor switching")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
	for floor_index in 2:
		var walls: Node = game.get_node("Level%d/Walls" % floor_index)
		var has_nested_structure := false
		for wall in walls.get_children():
			for child in wall.get_children():
				if child is StaticBody2D:
					has_nested_structure = true
		_expect(not has_nested_structure, "level %d has no structures nested inside other structures" % floor_index)
		var all_bodies := game.get_node("Level%d" % floor_index).find_children("*", "StaticBody2D", true, false)
		var stray_bodies := all_bodies.filter(func(body): return body.get_parent() != walls)
		_expect(stray_bodies.is_empty(), "level %d keeps every solid structure under Walls" % floor_index)
		for rect: Rect2 in game.get_node("Level%d" % floor_index).wall_rects():
			if not Rect2(Vector2.ZERO, game.WORLD_SIZE).intersects(rect):
				_expect(false, "level %d structure at %s lies inside the world" % [floor_index, rect.position])
	_expect(game.player_camera.limit_left == 0 and game.player_camera.limit_top == 0, "camera is clamped at the left and top world edges")
	var safe_radius: float = game.start_exclusion_radius
	# Crowd placement is random, so travel the stairs several times.
	var closest := INF
	for trip in 30:
		game.player.global_position = game.stairs_position
		game._switch_floor()
		await process_frame
		for tourist in game.crowd_nodes:
			tourist.set_physics_process(false)
		var arrival: Vector2 = game.player.global_position
		for tourist in game.crowd_nodes:
			closest = minf(closest, tourist.global_position.distance_to(arrival))
	_expect(closest >= safe_radius - 1.0, "after the stairs no tourist spawns inside the arrival safe zone (closest %.0f)" % closest)
	if game.current_floor != 1:
		game.player.global_position = game.stairs_position
		game._switch_floor()
		await process_frame
	_expect(game.water_shop != null, "the level 1 water shop is usable")
	if game.water_shop != null:
		var coins_before: int = game.coins
		game.player.global_position = game.water_shop.world_rect().get_center() + Vector2(0, game.water_shop.world_rect().size.y * 0.5 + 10.0)
		game._update_shops(float(game.game_params.shop.water_purchase_duration) + 0.05)
		_expect(game.coins == coins_before - int(game.game_params.shop.water_price), "buying water on level 1 spends a coin")
	game.queue_free()
	await process_frame

func _test_player_poses() -> void:
	print("Player poses")
	var player := _make_player()
	player._update_pose(0.016)
	_expect(player.current_pose == "front", "idle player faces the viewer")
	player.velocity = Vector2(-150, 0)
	player._update_pose(0.016)
	_expect(player.current_pose.begins_with("side") and player.character_sprite.flip_h, "walking left shows the mirrored side pose")
	player.velocity = Vector2(0, -150)
	player._update_pose(0.016)
	_expect(player.current_pose.begins_with("back"), "walking up shows the back pose")
	var side_frames := {}
	player.velocity = Vector2(200, 0)
	for step in 40:
		player._update_pose(0.02)
		side_frames[player.current_pose] = true
	_expect(side_frames.size() >= 3, "walking sideways cycles through leg frames (%s)" % ", ".join(side_frames.keys()))
	player.velocity = Vector2.ZERO
	player.set_camera_threat(0.8)
	player._update_pose(0.016)
	_expect(player.current_pose == "hide", "a locked-on camera makes the player hide behind the brochure")
	player.set_camera_threat(0.0)
	player.dash_timer = 0.1
	player.dash_direction = Vector2.LEFT
	player._update_pose(0.016)
	_expect(player.current_pose == "dash" and player.character_sprite.flip_h, "dashing left shows the mirrored dash pose")
	var sprite_bottom: float = player.character_sprite.position.y + (player.character_sprite.offset.y + player.character_sprite.texture.get_height() - player.SPRITE_FOOT_PADDING) * player.character_sprite.scale.y
	_expect(absf(sprite_bottom) < 1.0, "sprite feet sit on the collision origin")
	player.queue_free()
	await process_frame

func _test_tourist_poses() -> void:
	print("Tourist poses")
	var player := _make_player()
	player.global_position = Vector2(2000, 2000)
	var agents: Array = []
	var regular := _add_tourist(_spawn_config(player, "regular", game_params.tourist_types.regular, agents, 41), Vector2(300, 300))
	regular.set_process(false)
	_expect(regular.character_sprite != null and regular.character_sprite.visible, "tourists render with sprite art")
	regular.state = CameraTourist.CameraState.AIM
	regular.aim_angle = PI
	regular._update_pose(0.016)
	_expect(regular.current_pose == "aim_side" and regular.character_sprite.flip_h, "a photographer aiming left shows the mirrored aiming pose")
	regular.aim_angle = PI * 0.5
	regular._update_pose(0.016)
	_expect(regular.current_pose == "aim_front", "a photographer aiming down faces the viewer with the camera raised")
	var kid := _add_tourist(_spawn_config(player, "kid", game_params.tourist_types.kid, agents, 42), Vector2(500, 300))
	kid.set_process(false)
	kid.kid_dash_timer = 0.2
	kid.kid_dash_direction = Vector2.RIGHT
	kid._update_pose(0.016)
	_expect(kid.current_pose == "sprint" and not kid.character_sprite.flip_h, "a dashing kid shows the sprint pose")
	var influencer := _add_tourist(_spawn_config(player, "influencer", game_params.tourist_types.influencer, agents, 43), Vector2(700, 300))
	influencer.set_process(false)
	influencer.aim_angle = 0.0
	influencer._update_pose(0.016)
	_expect(influencer.current_pose == "film_side", "an influencer filming sideways shows the filming pose")
	var guide_config := _spawn_config(player, "elderly", game_params.tourist_types.elderly, agents, 44)
	guide_config.is_tour_guide = true
	var guide := _add_tourist(guide_config, Vector2(300, 600))
	guide.set_process(false)
	_expect(guide._art_type() == "guide" and guide.character_sprite.texture != null, "the tour guide uses guide art")
	for tourist in [regular, kid, influencer, guide]:
		var sprite: Sprite2D = tourist.character_sprite
		var bottom: float = sprite.position.y + (sprite.offset.y + sprite.texture.get_height() - tourist.SPRITE_FOOT_PADDING) * sprite.scale.y
		if absf(bottom - tourist.BODY_FOOT_OFFSET) > 2.0:
			_expect(false, "%s sprite feet sit on its foot point" % tourist.tourist_type)
		tourist.queue_free()

	# Verify all 180 city-specific local NPC sprites (3 cities x 5 human archetypes x 12 frames).
	var all_city_sprites_exist := true
	for city_id in ["paris", "la", "ny"]:
		for art_type in ["regular", "kid", "influencer", "guide", "elderly"]:
			var required_poses: Array = CameraTourist.POSE_NAMES[art_type] + ["side_a", "side_b", "side_c", "side_d", "back_a", "back_b"]
			for p_name in required_poses:
				var p_path := "res://assets/tourists/%s/%s_%s.png" % [city_id, art_type, p_name]
				if not ResourceLoader.exists(p_path):
					all_city_sprites_exist = false
					printerr("Missing city sprite: ", p_path)
	_expect(all_city_sprites_exist, "all 180 local city NPC pose and walk-cycle sprites exist for Paris, LA, and NY")
	_expect(
		CameraTourist._pose_texture("regular", "front", "paris") != CameraTourist._pose_texture("regular", "front", "la")
		and CameraTourist._pose_texture("regular", "front", "la") != CameraTourist._pose_texture("regular", "front", "ny"),
		"Paris, LA, and NY tourists load distinct city-specific outfit textures"
	)
	player.queue_free()
	await process_frame

func _test_editorial_scene_and_hud() -> void:
	print("Editorial scene and widescreen HUD")
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(game.energy_bar.size.y <= 8.0 and game.sanity_bar.size.y <= 8.0, "HUD energy and sanity meters render as slim hairline bars")
	_expect(game.energy_bar.get_rect().end.y < game.sanity_bar.position.y, "energy and sanity bars do not overlap vertically")
	var hud_rect := Rect2(game.hud_card.position, game.hud_card.size)
	var warning_rect := Rect2(game.camera_warning_card.position, game.camera_warning_card.size)
	var minimap_rect := Rect2(game.minimap.position, game.minimap.size)
	_expect(not hud_rect.intersects(warning_rect) and not warning_rect.intersects(minimap_rect), "top HUD card, camera warning banner, and floor-plan minimap do not overlap")
	var sample_artwork: MuseumArtwork = game.attractions[0].node
	var carpet := sample_artwork.get_node("Carpet") as Polygon2D
	_expect(is_zero_approx(carpet.self_modulate.a) and sample_artwork.contains_world_point(sample_artwork.viewing_position()), "legacy carpet texture is hidden while viewing polygon remains active")
	_expect(WaterShop.CART_TEXTURE != null and IceCreamShop.CART_TEXTURE != null and MuseumWall.COLUMN_TEXTURE != null, "illustrated museum prop textures are loaded")
	var l0_stairs: MuseumLocationMarker = game.get_node("Level0/Markers/Stairs")
	var l1_stairs: MuseumLocationMarker = game.get_node("Level1/Markers/Stairs")
	_expect(l0_stairs.is_stairs_going_up() and not l1_stairs.is_stairs_going_up(), "level 0 stairs ascend upward while level 1 stairs descend downward")
	game.queue_free()
	await process_frame

func _test_stage_menu_and_progression() -> void:
	print("World globe stage menu and sequential destination unlocking")
	var temp_save := "user://_test_stage_progress.json"
	STAGE_CATALOG.save_path_override = temp_save
	STAGE_CATALOG.reset_progress()
	STAGE_CATALOG.selected_stage_id = ""

	var menu := MENU_SCENE.instantiate()
	get_root().add_child(menu)
	await process_frame
	_expect(menu.globe_view != null and menu.globe_view.earth_mesh_instance != null, "stage menu renders the 3D rotatable Earth globe")
	_expect(menu.city_tab_buttons.size() == 5 and menu.dossier_card != null and menu.enter_button != null, "stage menu renders 5 destination tabs and the museum dossier card")
	var preview := menu.dossier_card.find_child("ArtworkPreview", true, false) as TextureRect
	var desc_lbl := menu.dossier_card.find_child("StageDescription", true, false) as Label
	_expect(preview != null and preview.clip_contents and preview.size.x <= 220.0 and preview.size.y <= 170.0, "dossier artwork preview fits and clips inside its gilt frame")
	_expect(desc_lbl != null and desc_lbl.size.x <= menu.dossier_card.size.x - 40.0, "dossier description wraps cleanly within card bounds")

	var before_basis: Basis = menu.globe_view.earth_mesh_instance.transform.basis
	menu.globe_view.rotate_by(0.5, -0.1)
	_expect(not menu.globe_view.earth_mesh_instance.transform.basis.is_equal_approx(before_basis), "dragging/rotating the 3D globe updates the Earth sphere orientation")

	_expect(
		STAGE_CATALOG.is_stage_unlocked(0)
		and STAGE_CATALOG.is_stage_unlocked(1)
		and STAGE_CATALOG.is_stage_unlocked(2)
		and STAGE_CATALOG.is_stage_unlocked(3)
		and STAGE_CATALOG.is_stage_unlocked(4),
		"all five world destinations (Paris, Los Angeles, New York, North Pole, and Hawaii) are unlocked from the beginning"
	)
	for dest_idx in 5:
		menu.select_destination(dest_idx)
		await process_frame
		_expect(not menu.enter_button.disabled, "Stage %d Enter Museum button is enabled from the start" % (dest_idx + 1))
	menu.queue_free()
	await process_frame

	# Launch Stage I (Paris · Musée du Louvre: Cour Carrée + Denon Wing, 2 floors, 10 masterpieces).
	STAGE_CATALOG.selected_stage_id = "stage_1"
	var stage1 := MAIN_SCENE.instantiate()
	get_root().add_child(stage1)
	await process_frame
	stage1.set_process(false)
	stage1.player.set_physics_process(false)
	for tourist in stage1.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(
		stage1.current_floor == 0
		and stage1.attractions.size() == 10
		and stage1.get_node("Level0").plan_style == "louvre_cour_carree"
		and stage1.get_node("Level1").plan_style == "louvre_denon",
		"Stage I loads Louvre Cour Carrée (0F) and Denon Wing / Salle des États (1F) real floor plans"
	)
	_expect(
		stage1.get_node_or_null("Level1/Walls/MonaLisaCentralPartition") != null,
		"Louvre Level 1 Salle des États includes Mona Lisa's freestanding central partition wall"
	)
	_expect(
		not stage1.crowd_nodes.is_empty() and (stage1.crowd_nodes[0] as CameraTourist).outfit_set == "paris",
		"Paris Louvre stage dresses tourists in the local 'paris' outfit set"
	)
	_validate_stage_floor_geometry(stage1, "Paris Louvre")
	_expect(stage1.menu_button != null and stage1.menu_button.focus_mode == Control.FOCUS_NONE, "in-game HUD has a Menu button that cannot steal Space-dash focus")
	stage1.visited_attractions.fill(true)
	stage1.player.position = stage1.exit_position
	stage1._check_level_transitions()
	_expect(stage1.game_over and bool(STAGE_CATALOG.load_progress().records.get("stage_1", {}).get("completed", false)), "completing Paris records Stage I visit stats")
	stage1.queue_free()
	await process_frame

	# Launch Stage II (Los Angeles · The Broad, 1 floor, 6 installations + enclosed Infinity Mirror Room).
	STAGE_CATALOG.selected_stage_id = "stage_2"
	var stage2 := MAIN_SCENE.instantiate()
	get_root().add_child(stage2)
	await process_frame
	stage2.set_process(false)
	stage2.player.set_physics_process(false)
	for tourist in stage2.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(
		stage2.current_floor == 0
		and stage2.attractions.size() == 6
		and stage2.get_node("Level0").plan_style == "broad_veil"
		and stage2.get_node_or_null("Level0/Walls/MirrorRoomNorth") != null,
		"Stage II loads The Broad 3F Veil Gallery floor plan with the enclosed Infinity Mirror Room"
	)
	_expect(
		not stage2.crowd_nodes.is_empty() and (stage2.crowd_nodes[0] as CameraTourist).outfit_set == "la",
		"Los Angeles Broad stage dresses tourists in the local 'la' outfit set"
	)
	_validate_stage_floor_geometry(stage2, "LA The Broad")
	stage2.player.position = stage2.stairs_position
	stage2._check_level_transitions()
	_expect(stage2.current_floor == 0, "stairs are closed during single-floor Los Angeles stage")
	var la_art_node: MuseumArtwork = stage2.attractions[0].node
	stage2._complete_artwork_visit(0, la_art_node)
	_expect(STAGE_CATALOG.is_discovered("SUNSET COLOR FIELD"), "visiting an LA installation records it in the world archive")
	stage2.player.position = stage2.exit_position
	stage2._check_level_transitions()
	_expect(not stage2.game_over, "Los Angeles exit remains locked with only 1 of 6 installations photographed")
	stage2.visited_attractions.fill(true)
	stage2._sync_exit_marker()
	stage2._check_level_transitions()
	_expect(stage2.game_over and bool(STAGE_CATALOG.load_progress().records.get("stage_2", {}).get("completed", false)), "completing Los Angeles records Stage II visit stats")
	stage2.queue_free()
	await process_frame

	# Launch Stage III (New York · Natural History Museum: 1F Ocean/Dioramas/Gems + 4F Dinosaur Fossil Loop).
	STAGE_CATALOG.selected_stage_id = "stage_3"
	var stage3 := MAIN_SCENE.instantiate()
	get_root().add_child(stage3)
	await process_frame
	stage3.set_process(false)
	stage3.player.set_physics_process(false)
	for tourist in stage3.crowd_nodes:
		tourist.set_physics_process(false)
	var has_trex_on_4f := false
	for attr in stage3.attractions:
		if String(attr.name) == "TYRANNOSAURUS REX" and int(attr.floor) == 1:
			has_trex_on_4f = true
	_expect(
		stage3.attractions.size() == 6
		and stage3.get_node("Level0").plan_style == "amnh_ocean"
		and stage3.get_node("Level1").plan_style == "amnh_fossil_loop"
		and has_trex_on_4f,
		"Stage III loads AMNH 1F Ocean/Diorama Alcoves and 4F Dinosaur Fossil Loop with T. rex"
	)
	_expect(
		not stage3.crowd_nodes.is_empty() and (stage3.crowd_nodes[0] as CameraTourist).outfit_set == "ny",
		"New York Natural History stage dresses tourists in the local 'ny' outfit set"
	)
	_validate_stage_floor_geometry(stage3, "NY Natural History")
	# Test riding the North Rotunda stairs up to the 4F Dinosaur Fossil Loop!
	stage3.player.global_position = stage3.stairs_position
	stage3._switch_floor()
	await process_frame
	for tourist in stage3.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(
		stage3.current_floor == 1 and not stage3._inside_wall(stage3.player.global_position),
		"climbing AMNH Rotunda stairs places player cleanly onto the 4F Dinosaur Fossil Loop"
	)
	stage3.queue_free()
	await process_frame

	# Verify Reset Progress clears visit records while keeping all destinations open.
	var unlocked_menu := MENU_SCENE.instantiate()
	get_root().add_child(unlocked_menu)
	await process_frame
	unlocked_menu._on_reset_pressed()
	await process_frame
	unlocked_menu.select_destination(2)
	await process_frame
	_expect(
		not unlocked_menu.enter_button.disabled and STAGE_CATALOG.load_progress().records.is_empty(),
		"Reset Progress clears visit records while keeping all destinations unlocked"
	)
	unlocked_menu.queue_free()
	await process_frame
	STAGE_CATALOG.selected_stage_id = ""

func _test_collection_gallery() -> void:
	print("Collection gallery (39 world exhibits and museum spots)")
	STAGE_CATALOG.reset_progress()
	STAGE_CATALOG.selected_stage_id = ""
	_expect(
		STAGE_CATALOG.gallery_entries("all").size() == 39
		and STAGE_CATALOG.gallery_entries("louvre").size() == 10
		and STAGE_CATALOG.gallery_entries("la_modern").size() == 6
		and STAGE_CATALOG.gallery_entries("ny_natural_history").size() == 6
		and STAGE_CATALOG.gallery_entries("north_pole").size() == 6
		and STAGE_CATALOG.gallery_entries("hawaii_rainforest").size() == 6
		and STAGE_CATALOG.gallery_entries("spot").size() == 5,
		"gallery catalog lists 10 Paris, 6 LA, 6 NY, 6 North Pole, 6 Hawaii exhibits, and 5 museum spots (39 total)"
	)
	_expect(STAGE_CATALOG.discovered_count() == 0, "all gallery entries begin undiscovered")

	# Simulate visiting an artwork and several museum spots during gameplay.
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	game.player.set_physics_process(false)
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)

	var first_art_name := String(game.attractions[0].name)
	var first_art_node: MuseumArtwork = game.attractions[0].node
	game._complete_artwork_visit(0, first_art_node)
	_expect(STAGE_CATALOG.is_discovered(first_art_name), "visiting an artwork records it in the collection gallery")

	var desk: MuseumWall = game.get_node("Level0/Walls/RegistrationDesk")
	game.player.global_position = desk.global_position
	game._check_map_pickup()
	_expect(STAGE_CATALOG.is_discovered("SPOT_REGISTRATION_DESK"), "visiting the Reception Desk records that spot")

	var kiosk: MuseumWall = game.get_node("Level0/Walls/InformationKiosk")
	game.player.global_position = kiosk.global_position
	game._check_map_pickup()
	_expect(STAGE_CATALOG.is_discovered("SPOT_INFO_KIOSK"), "visiting the Information Kiosk records that spot even after map pickup")

	game.player.global_position = game.water_shop.world_rect().get_center() + Vector2(0, game.water_shop.world_rect().size.y * 0.5 + 10.0)
	game._update_shops(float(game.game_params.shop.water_purchase_duration) + 0.05)
	_expect(STAGE_CATALOG.is_discovered("SPOT_WATER_CART"), "buying water records the Water Cart spot")

	game._switch_floor()
	await process_frame
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
	_expect(STAGE_CATALOG.is_discovered("SPOT_GRAND_STAIRCASE"), "climbing the stairs records the Grand Marble Staircase spot")
	game.queue_free()
	await process_frame

	# Inspect the Collection Gallery UI inside StageMenu.
	var menu := MENU_SCENE.instantiate()
	get_root().add_child(menu)
	await process_frame
	menu.show_gallery("all")
	await process_frame
	_expect(menu.view_mode == "gallery" and menu.gallery_tiles.size() == 39, "Collection Gallery view renders all 39 archive tiles")

	# Index 0 (CODE OF HAMMURABI) was visited; index 1 (THE SEATED SCRIBE) was not.
	menu.select_gallery_entry(0)
	await process_frame
	var visited_title := menu.detail_panel.find_child("DetailTitle", true, false) as Label
	var visited_tex := menu.detail_panel.find_child("DetailTexture", true, false) as TextureRect
	_expect(visited_title != null and visited_title.text == "Code of Hammurabi" and visited_tex != null, "selecting a visited artwork unveils its framed plate and title")

	menu.select_gallery_entry(1)
	await process_frame
	var unvisited_title := menu.detail_panel.find_child("DetailTitle", true, false) as Label
	var unvisited_tex: Node = menu.detail_panel.find_child("DetailTexture", true, false)
	_expect(unvisited_title != null and unvisited_title.text.begins_with("Undiscovered") and unvisited_tex == null, "unvisited entries remain veiled with discovery hints instead of spoilers")

	menu.set_gallery_filter("la_modern")
	await process_frame
	_expect(menu.gallery_tiles.size() == 6, "LA Modern filter narrows the grid to the 6 contemporary installations")

	menu.set_gallery_filter("ny_natural_history")
	await process_frame
	_expect(menu.gallery_tiles.size() == 6, "NY Natural History filter narrows the grid to the 6 specimens and dioramas")

	menu.set_gallery_filter("north_pole")
	await process_frame
	_expect(menu.gallery_tiles.size() == 6, "North Pole Arctic filter narrows the grid to the 6 frozen cave exhibits")

	menu.set_gallery_filter("hawaii_rainforest")
	await process_frame
	_expect(menu.gallery_tiles.size() == 6, "Hawaii Rainforest filter narrows the grid to the 6 rainforest trail viewpoints")

	menu.set_gallery_filter("spot")
	await process_frame
	_expect(menu.gallery_tiles.size() == 5, "spot filter narrows the grid to the 5 museum spots")

	menu._on_reset_pressed()
	await process_frame
	_expect(STAGE_CATALOG.discovered_count() == 0, "Reset Progress clears recorded gallery discoveries")
	menu.queue_free()
	await process_frame

func _test_ending_photo_scrapbook() -> void:
	print("Stage ending photo scrapbook (art photos + funny location photobombs)")
	var all_funny_exist := true
	for idx in 6:
		if not ResourceLoader.exists("res://assets/player/player_funny_%d.png" % idx):
			all_funny_exist = false
	_expect(all_funny_exist, "all 6 funny caught-on-camera player pose sprites exist")

	var player := _make_player()
	player.trigger_funny_pose(2, 0.7)
	player._update_pose(0.016)
	_expect(player.current_pose == "funny_2", "getting photographed switches the player into a funny startled pose")
	player.queue_free()
	await process_frame

	STAGE_CATALOG.selected_stage_id = "stage_2"
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	game.player.set_physics_process(false)
	var sample_influencer: CameraTourist = null
	var sample_regular: CameraTourist = null
	for member in game.crowd_nodes:
		var t := member as CameraTourist
		t.set_physics_process(false)
		if t.tourist_type == "influencer" and sample_influencer == null:
			sample_influencer = t
		elif t.tourist_type == "regular" and sample_regular == null:
			sample_regular = t

	# Photograph all 6 installations as the player to unlock the exit.
	for art_idx in game.attractions.size():
		var art_node: MuseumArtwork = game.attractions[art_idx].node
		game._complete_artwork_visit(art_idx, art_node)
	_expect(game.art_snapshots.size() == 6, "visiting all artworks records 6 player exhibition photos")

	# Simulate bumping into an influencer's livestream inside the Infinity Mirror Room,
	# then getting caught by a regular DSLR tourist near Balloon Hound!
	game.player.invulnerable = false
	game.player.global_position = Vector2(1560.0, 460.0)
	if sample_influencer != null:
		sample_influencer.global_position = Vector2(1560.0, 560.0)
	game._on_photographed(sample_influencer)

	game.player.invulnerable = false
	game.player.global_position = Vector2(1240.0, 940.0)
	if sample_regular != null:
		sample_regular.global_position = Vector2(1310.0, 960.0)
	game._on_photographed(sample_regular)

	_expect(game.photobomb_snapshots.size() == 2, "each camera exposure records a location photobomb snapshot")
	_expect(
		String(game.photobomb_snapshots[0].location) == "Inside Infinity Mirror Room"
		and game.photobomb_snapshots[0].player_pos.is_equal_approx(Vector2(1560.0, 460.0))
		and int(game.photobomb_snapshots[0].funny_pose_index) != int(game.photobomb_snapshots[1].funny_pose_index),
		"photobomb snapshots capture exact world location, room context, and varied funny poses"
	)

	# Complete the stage and inspect the dual-folio Exhibition Photo Scrapbook ending page.
	game.player.position = game.exit_position
	game._check_level_transitions()
	await process_frame
	_expect(
		game.celebration_page_root != null
		and game.art_photo_cards.size() == 6
		and game.photobomb_photo_cards.size() == 2,
		"ending scrapbook page renders 6 art photo prints on the left and 2 funny photobomb Polaroids on the right"
	)

	# Clicking a Polaroid opens the enlarged PhotoLightbox inspection modal.
	game._open_photo_lightbox(game.photobomb_snapshots[0])
	_expect(game.celebration_lightbox != null and game.celebration_lightbox.visible, "clicking a scrapbook Polaroid opens the enlarged lightbox view")
	game.queue_free()
	await process_frame
	STAGE_CATALOG.selected_stage_id = ""

func _test_north_pole_stage_and_ice_physics() -> void:
	print("North Pole Stage IV: Arctic snow parka, slippery ice, giant Bigfoot/Polar Bear, drunk Orcas, leaderless Walruses")
	# 1. Verify all 18 Arctic snow-parka player sprites + all 72 North Pole creature sprites exist.
	var arctic_player_ok := true
	for pose_n in ["front", "back", "side", "walk", "hide", "dash", "side_a", "side_b", "side_c", "side_d", "back_a", "back_b", "funny_0", "funny_1", "funny_2", "funny_3", "funny_4", "funny_5"]:
		if not ResourceLoader.exists("res://assets/player/arctic/player_%s.png" % pose_n):
			arctic_player_ok = false
			printerr("Missing arctic player sprite: ", pose_n)
	_expect(arctic_player_ok, "all 18 Arctic snow-parka player pose, walk, and photobomb sprites exist")

	var arctic_npcs_ok := true
	for art_type in CameraTourist.POSE_NAMES.keys():
		var req: Array = CameraTourist.POSE_NAMES[art_type] + ["side_a", "side_b", "side_c", "side_d", "back_a", "back_b"]
		for p_name in req:
			var p_path := "res://assets/tourists/north_pole/%s_%s.png" % [art_type, p_name]
			if not ResourceLoader.exists(p_path):
				arctic_npcs_ok = false
				printerr("Missing north_pole sprite: ", p_path)
	_expect(arctic_npcs_ok, "all 72 North Pole creature sprites (Polar Bear, Sea Lion Pup, Bigfoot, Drunk Orca, Senior Walrus) exist")

	# 2. Verify slippery-ice momentum sliding vs dry-floor braking on Player.
	var dry_player := _make_player()
	dry_player.velocity = Vector2(205.0, 0.0)
	for _step in 5:
		dry_player._update_velocity(Vector2.ZERO, 0.05)
	var dry_remaining := dry_player.velocity.x
	dry_player.queue_free()

	var ice_player := _make_player()
	ice_player.set_outfit("arctic")
	ice_player.set_slippery_ice(true)
	ice_player.velocity = Vector2(205.0, 0.0)
	for _step in 5:
		ice_player._update_velocity(Vector2.ZERO, 0.05)
	var ice_remaining := ice_player.velocity.x
	_expect(
		is_zero_approx(dry_remaining) and ice_remaining > 140.0 and ice_player.ice_sliding,
		"slippery-ice floor causes player to glide smoothly (%.1f px/s left after 0.25s vs %.1f on dry floor)" % [ice_remaining, dry_remaining]
	)
	_expect(
		ice_player.character_sprite.texture != PLAYER_SCRIPT.POSE_TEXTURES.front
		and ice_player.get_funny_pose_texture(0) != PLAYER_SCRIPT.funny_pose_texture(0, ""),
		"Arctic player outfit switches both gameplay and funny photobomb sprites into the snow parka"
	)
	ice_player.queue_free()
	await process_frame

	# 3. Launch Stage IV (North Pole · Arctic Ice Cave) and verify 6 exhibits, slippery ice, giant scale, drunk Orcas, and Walruses with NO tour guide.
	STAGE_CATALOG.selected_stage_id = "stage_4"
	var stage4 := MAIN_SCENE.instantiate()
	stage4.effects_rng.seed = 42
	get_root().add_child(stage4)
	await process_frame
	stage4.set_process(false)
	stage4.player.set_physics_process(false)

	_expect(
		stage4.attractions.size() == 6
		and stage4.get_node("Level0").plan_style == "arctic_ice_cave"
		and stage4.player.outfit_set == "arctic"
		and stage4.player.slippery_ice,
		"Stage IV loads the 6-exhibit Arctic Ice Cave with snow-parka player and slippery-ice physics"
	)
	_validate_stage_floor_geometry(stage4, "North Pole Arctic Ice Cave")

	var tour_guides_found := 0
	var walrus_count := 0
	var orca_count := 0
	var bear_height := 0.0
	var bigfoot_height := 0.0
	for member in stage4.crowd_nodes:
		var t := member as CameraTourist
		t.set_physics_process(false)
		if t.is_tour_guide:
			tour_guides_found += 1
		if t.tourist_type == "elderly":
			walrus_count += 1
			if t._art_type() != "elderly":
				tour_guides_found += 1
		elif t.tourist_type == "drunk_orca":
			orca_count += 1
		elif t.tourist_type == "regular":
			bear_height = t.sprite_height_px()
		elif t.tourist_type == "influencer":
			bigfoot_height = t.sprite_height_px()

	_expect(
		tour_guides_found == 0,
		"North Pole spawns senior Walrus clusters with zero tour guides"
	)
	# Also verify Polar Bear & Bigfoot scale directly even if a random seed omitted one archetype:
	var dummy_agents: Array = []
	var test_bear_cfg := _spawn_config(stage4.player, "regular", game_params.tourist_types.regular, dummy_agents, 91)
	test_bear_cfg["outfit_set"] = "north_pole"
	var test_bear := _add_tourist(test_bear_cfg, Vector2(900, 900))
	var test_bf_cfg := _spawn_config(stage4.player, "influencer", game_params.tourist_types.influencer, dummy_agents, 92)
	test_bf_cfg["outfit_set"] = "north_pole"
	var test_bf := _add_tourist(test_bf_cfg, Vector2(1050, 900))
	var test_orca_cfg := _spawn_config(stage4.player, "drunk_orca", game_params.tourist_types.drunk_orca, dummy_agents, 93)
	test_orca_cfg["outfit_set"] = "north_pole"
	test_orca_cfg["hangout_anchor"] = Vector2(450, 450)
	var test_orca := _add_tourist(test_orca_cfg, Vector2(460, 455))
	test_orca._physics_process(0.1)
	test_orca._update_pose(0.1)

	_expect(
		test_bear.sprite_height_px() >= stage4.player.SPRITE_HEIGHT * 1.75
		and test_bf.sprite_height_px() >= stage4.player.SPRITE_HEIGHT * 1.90,
		"Polar Bear (%.0fpx) and Bigfoot (%.0fpx) tower way bigger than the 80px player" % [test_bear.sprite_height_px(), test_bf.sprite_height_px()]
	)
	_expect(
		test_orca.destination.distance_to(Vector2(450, 450)) <= 145.0
		and not is_zero_approx(test_orca.character_sprite.rotation),
		"Drunk Orca hangs out locally around its pod anchor while swaying tipsily (spawned %d orcas, %d walruses)" % [orca_count, walrus_count]
	)
	test_bear.queue_free()
	test_bf.queue_free()
	test_orca.queue_free()
	stage4.queue_free()
	await process_frame
	STAGE_CATALOG.selected_stage_id = ""

func _test_smart_camera_framing_and_itineraries() -> void:
	print("Smart NPC AI: unobstructed camera framing, vantage distance, personal itineraries & crowd balancing")
	var player := _make_player()
	player.global_position = Vector2(2000, 2000)

	# 1. Boxed-in blank-wall suppression: tourist enclosed by close walls (<80px) with no visible exhibit defers route photos!
	var boxed_agents: Array = []
	var boxed_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, boxed_agents, 101)
	boxed_cfg["attractions"] = PackedVector2Array([Vector2(700, 700)])
	boxed_cfg["walls"] = [
		Rect2(140, 140, 120, 20), # North wall 40px away
		Rect2(140, 240, 120, 20), # South wall 40px away
		Rect2(140, 140, 20, 120), # West wall 40px away
		Rect2(240, 140, 20, 120), # East wall 40px away
	]
	var boxed := _add_tourist(boxed_cfg, Vector2(200, 200))
	boxed.travel_photo_timer = 0.0
	boxed._physics_process(0.016)
	_expect(
		boxed.state == CameraTourist.CameraState.TRAVEL and boxed.travel_photo_timer > 0.0,
		"photographer boxed in by close blank walls defers route photo instead of shooting plaster"
	)
	boxed.queue_free()

	# 2. Sightline-aware aiming: wall right in front of east side (x=235), open gallery vista & exhibit to the west!
	var aim_agents: Array = []
	var aim_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, aim_agents, 102)
	aim_cfg["attractions"] = PackedVector2Array([Vector2(340, 200), Vector2(60, 200)])
	aim_cfg["walls"] = [Rect2(232, 120, 28, 160)] # Blocks east exhibit (340, 200) at 32px distance!
	var smart_shooter := _add_tourist(aim_cfg, Vector2(200, 200))
	smart_shooter.destination_index = 0
	smart_shooter.destination = Vector2(340, 200)
	var never_aimed_into_wall := true
	for _trial in 12:
		smart_shooter._pick_camera_direction()
		if smart_shooter._sightline_distance(smart_shooter.aim_target_angle) < 90.0:
			never_aimed_into_wall = false
	_expect(
		never_aimed_into_wall,
		"camera framing steers away from a 32px blocking wall toward an unobstructed exhibit/vista"
	)

	# 3. Influencer gimbal auto-retargets immediately when facing a nearby blank wall.
	var vlogger_cfg := _spawn_config(player, "influencer", game_params.tourist_types.influencer, aim_agents, 103)
	vlogger_cfg["attractions"] = PackedVector2Array([Vector2(60, 200)])
	vlogger_cfg["walls"] = [Rect2(232, 120, 28, 160)]
	var vlogger := _add_tourist(vlogger_cfg, Vector2(200, 200))
	vlogger.aim_angle = 0.0 # Pointing straight into the east wall 32px away!
	vlogger.aim_target_angle = 0.0
	vlogger.aim_retarget_timer = 2.5
	vlogger._update_video(0.016)
	_expect(
		vlogger._sightline_distance(vlogger.aim_target_angle) >= 120.0,
		"influencer livestream immediately pans away when facing a close wall"
	)
	smart_shooter.queue_free()
	vlogger.queue_free()

	# 4. Photographer vantage distance: stops ~115-132px back once exhibit sightline is clear.
	var van_agents: Array = []
	var van_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, van_agents, 104)
	van_cfg["attractions"] = PackedVector2Array([Vector2(500, 300)])
	van_cfg["walls"] = [Rect2(0, 0, 900, 20)] # Non-empty level walls enable vantage framing
	var van_tourist := _add_tourist(van_cfg, Vector2(376, 300)) # 124px away with clear line of sight
	van_tourist.destination_index = 0
	van_tourist.destination = Vector2(500, 300)
	van_tourist._physics_process(0.016)
	_expect(
		van_tourist.state == CameraTourist.CameraState.AIM and van_tourist.photo_at_destination,
		"photographer stops ~124px back at a realistic vantage point instead of walking onto the frame"
	)
	van_tourist.queue_free()

	# 5. Personal Exhibit Itinerary: across 4 consecutive stops, tourist visits all 4 distinct exhibits with zero repeats!
	var tour_agents: Array = []
	var tour_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, tour_agents, 105)
	tour_cfg["attractions"] = PackedVector2Array([
		Vector2(180, 180),
		Vector2(420, 180),
		Vector2(420, 420),
		Vector2(180, 420),
	])
	var tour_visitor := _add_tourist(tour_cfg, Vector2(150, 180))
	var seen_order: Array[int] = [tour_visitor.destination_index]
	for _stop in 3:
		tour_visitor._mark_current_exhibit_visited()
		tour_visitor.global_position = tour_visitor.destination
		tour_visitor._choose_destination()
		if not seen_order.has(tour_visitor.destination_index):
			seen_order.append(tour_visitor.destination_index)
	_expect(
		seen_order.size() == 4,
		"personal itinerary visits all 4 exhibits in a full circuit before repeating any (%s)" % str(seen_order)
	)
	tour_visitor.queue_free()

	# 6. Crowd Load-Balancing: equidistant Exhibit 0 (crowded by 6 tourists) vs Exhibit 1 (empty).
	var crowd_pool: Array = []
	var two_exhibits := PackedVector2Array([Vector2(250, 200), Vector2(650, 200)])
	for c_i in 6:
		var blocker_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, crowd_pool, 200 + c_i)
		blocker_cfg["attractions"] = two_exhibits
		var blocker := _add_tourist(blocker_cfg, Vector2(250 + c_i * 5, 220))
		blocker.destination_index = 0
		blocker.destination = two_exhibits[0]
		crowd_pool.append(blocker)

	var quiet_picks := 0
	for trial in 20:
		var chooser_cfg := _spawn_config(player, "regular", game_params.tourist_types.regular, crowd_pool, 300 + trial)
		chooser_cfg["attractions"] = two_exhibits
		var chooser := _add_tourist(chooser_cfg, Vector2(450, 450)) # Equidistant to (250,200) and (650,200)
		if chooser.destination_index == 1:
			quiet_picks += 1
		chooser.queue_free()
	_expect(
		quiet_picks >= 16,
		"crowd load-balancing steers %d / 20 tourists toward the uncrowded exhibit" % quiet_picks
	)
	for b in crowd_pool:
		b.queue_free()
	player.queue_free()
	await process_frame

func _test_difficulty_quota_fail_and_paparazzi() -> void:
	print("Difficulty upgrades: locked exit quota, 0-sanity collapse, gimbal dash tracking & paparazzi chain alert")
	STAGE_CATALOG.reset_progress()
	STAGE_CATALOG.selected_stage_id = "stage_2"
	var game := MAIN_SCENE.instantiate()
	get_root().add_child(game)
	await process_frame
	game.set_process(false)
	game.player.set_physics_process(false)
	for member in game.crowd_nodes:
		member.set_physics_process(false)

	# 1. Exit marker starts locked and unlocks only when the final exhibit is photographed.
	_expect(
		game.exit_marker_node != null and game.exit_marker_node.exit_locked,
		"exit marker starts locked before exhibits are photographed"
	)
	for i in range(game.attractions.size() - 1):
		var art_n: MuseumArtwork = game.attractions[i].node
		game._complete_artwork_visit(i, art_n)
	_expect(game.exit_marker_node.exit_locked, "exit marker stays locked at N-1 exhibits")
	var final_art: MuseumArtwork = game.attractions[game.attractions.size() - 1].node
	game._complete_artwork_visit(game.attractions.size() - 1, final_art)
	_expect(not game.exit_marker_node.exit_locked, "photographing the final exhibit unlocks the exit marker")
	game.queue_free()
	await process_frame

	# 2. Hitting 0 Sanity triggers Sanity Collapse fail screen without recording stage completion.
	STAGE_CATALOG.reset_progress()
	STAGE_CATALOG.selected_stage_id = "stage_2"
	var fail_game := MAIN_SCENE.instantiate()
	get_root().add_child(fail_game)
	await process_frame
	fail_game.set_process(false)
	fail_game.player.set_physics_process(false)
	for member in fail_game.crowd_nodes:
		member.set_physics_process(false)
	for _hit in 3:
		fail_game.player.invulnerable = false
		fail_game._on_photographed()
	await process_frame
	_expect(
		fail_game.game_over
		and fail_game.stage_failed
		and fail_game.celebration_page_root != null
		and not bool(STAGE_CATALOG.load_progress().records.get("stage_2", {}).get("completed", false)),
		"Sanity Collapse aborts the visit without recording stage completion"
	)
	fail_game.queue_free()
	await process_frame
	STAGE_CATALOG.selected_stage_id = ""

	# 3. Influencer Gimbal Tracking: dashing near an influencer pulls their gimbal onto the player (unless behind cover).
	var track_player := _make_player()
	var track_agents: Array = []
	var inf_cfg := _spawn_config(track_player, "influencer", game_params.tourist_types.influencer, track_agents, 401)
	inf_cfg["attractions"] = PackedVector2Array([Vector2(100, 300)])
	var tracker := _add_tourist(inf_cfg, Vector2(400, 300))
	tracker.aim_angle = PI # Aiming left (-X)
	tracker.aim_target_angle = PI
	tracker.aim_retarget_timer = 3.0
	# Player dashes above-right (+90 deg off left aim, well within 145-deg dash awareness, 260px away):
	track_player.global_position = Vector2(400, 60)
	track_player.dash_timer = 0.15
	track_player.velocity = Vector2(560.0, 0.0)
	tracker._update_video(0.05)
	var desired_to_player := tracker.global_position.angle_to_point(track_player.global_position)
	_expect(
		tracker.alert_timer > 1.0 and absf(angle_difference(tracker.aim_target_angle, desired_to_player)) < 0.05,
		"dashing near an influencer alerts their gimbal toward the player"
	)
	# Behind a solid wall, dash does NOT alert an influencer:
	var walled_cfg := _spawn_config(track_player, "influencer", game_params.tourist_types.influencer, track_agents, 402)
	walled_cfg["walls"] = [Rect2(300, 170, 200, 30)]
	var walled_tracker := _add_tourist(walled_cfg, Vector2(400, 300))
	walled_tracker.aim_angle = -PI * 0.5
	walled_tracker.aim_target_angle = -PI * 0.5
	walled_tracker._update_video(0.05)
	_expect(
		is_zero_approx(walled_tracker.alert_timer),
		"wall cover blocks influencer dash tracking"
	)
	tracker.queue_free()
	walled_tracker.queue_free()

	# 4. Paparazzi Flash Chain Reaction: getting flashed alerts nearby unobstructed cameras, but not walled-off ones!
	var flash_pos := Vector2(450, 450)
	var pap_agents: Array = []
	var near_reg_cfg := _spawn_config(track_player, "regular", game_params.tourist_types.regular, pap_agents, 403)
	near_reg_cfg["walls"] = [Rect2(620, 340, 30, 220)] # Wall between x=620..650
	var near_reg := _add_tourist(near_reg_cfg, Vector2(260, 450)) # Unobstructed, 190px west of flash
	var blocked_reg := _add_tourist(near_reg_cfg, Vector2(730, 450)) # 280px east, blocked by wall at x=620!
	var did_alert_open := near_reg.notify_paparazzi_flash(flash_pos)
	var did_alert_walled := blocked_reg.notify_paparazzi_flash(flash_pos)
	_expect(
		did_alert_open
		and near_reg.state == CameraTourist.CameraState.AIM
		and near_reg.alert_timer > 1.5
		and absf(angle_difference(near_reg.aim_target_angle, 0.0)) < 0.05
		and not did_alert_walled
		and blocked_reg.state == CameraTourist.CameraState.TRAVEL,
		"paparazzi flash turns unobstructed nearby photographers toward the flash while walls block the alert"
	)
	near_reg.queue_free()
	blocked_reg.queue_free()
	track_player.queue_free()
	await process_frame

func _test_hawaii_rainforest_side_scroller() -> void:
	print("Hawaii Stage V: 4800x900 side-scrolling rainforest trail, rope bridge, creek splash & local outfits")
	var hw_player_ok := true
	for pose_n in ["front", "back", "side", "walk", "hide", "dash", "side_a", "side_b", "side_c", "side_d", "back_a", "back_b", "funny_0", "funny_1", "funny_2", "funny_3", "funny_4", "funny_5"]:
		if not ResourceLoader.exists("res://assets/player/hawaii/player_%s.png" % pose_n):
			hw_player_ok = false
			printerr("Missing hawaii player sprite: ", pose_n)
	_expect(hw_player_ok, "all 18 Hawaii tropical-hiker player pose, walk, and photobomb sprites exist")

	var hw_npcs_ok := true
	for art_type in ["regular", "kid", "influencer", "guide", "elderly"]:
		var req: Array = CameraTourist.POSE_NAMES[art_type] + ["side_a", "side_b", "side_c", "side_d", "back_a", "back_b"]
		for p_name in req:
			var p_path := "res://assets/tourists/hawaii/%s_%s.png" % [art_type, p_name]
			if not ResourceLoader.exists(p_path):
				hw_npcs_ok = false
				printerr("Missing hawaii NPC sprite: ", p_path)
	_expect(hw_npcs_ok, "all 60 Hawaii trail NPC sprites (Aloha photographer, trail sprinter, selfie influencer, ranger guide, sun-hat hiker) exist")

	STAGE_CATALOG.selected_stage_id = "stage_5"
	var stage5 := MAIN_SCENE.instantiate()
	get_root().add_child(stage5)
	await process_frame
	stage5.set_process(false)
	stage5.player.set_physics_process(false)
	for member in stage5.crowd_nodes:
		member.set_physics_process(false)

	_expect(
		stage5.world_size.is_equal_approx(Vector2(4800.0, 900.0))
		and stage5.player_camera.limit_right == 4800
		and stage5.player_camera.limit_bottom == 900
		and stage5.attractions.size() == 6
		and stage5.get_node("Level0").plan_style == "hawaii_rainforest_trail"
		and stage5.player.outfit_set == "hawaii"
		and not stage5.crowd_nodes.is_empty()
		and (stage5.crowd_nodes[0] as CameraTourist).outfit_set == "hawaii",
		"Stage V loads the 4800x900 horizontal side-scrolling Hawaii Rainforest Trail with tropical outfits"
	)
	_validate_stage_floor_geometry(stage5, "Hawaii Rainforest Trail")

	# Verify A* navigation connects west Banyan Trailhead across the Rope Bridge & Split Ridge to east Manoa Twin Falls!
	var west_cell: Vector2i = stage5._nearest_nav_cell(Vector2(240.0, 465.0))
	var east_cell: Vector2i = stage5._nearest_nav_cell(Vector2(4320.0, 340.0))
	var full_trail_path: PackedVector2Array = stage5.tourist_navigation.get_point_path(west_cell, east_cell)
	_expect(
		full_trail_path.size() > 60,
		"A* trail navigation connects Banyan Trailhead across the Rope Bridge to Manoa Twin Falls (%d waypoints)" % full_trail_path.size()
	)

	# Verify unrailed Rope Bridge / Creek hazard splashes the player back to the trail bank checkpoint (-15 Energy).
	var energy_before: float = stage5.player.energy
	var hazard: Dictionary = stage5._floor_creek_hazards[0]
	stage5.player.invulnerable = false
	stage5.player.global_position = (hazard.rect as Rect2).get_center()
	stage5._check_creek_hazards()
	_expect(
		stage5.player.global_position.is_equal_approx(hazard.respawn)
		and is_equal_approx(stage5.player.energy, energy_before - 15.0),
		"stepping off the unrailed rope-bridge ravine splashes the player back to the bank checkpoint (-15 Energy)"
	)

	stage5.queue_free()
	await process_frame
	STAGE_CATALOG.selected_stage_id = ""

func _validate_stage_floor_geometry(game: Node2D, stage_label: String) -> void:
	var all_clean := true
	for floor_index in game.allowed_floors:
		var level: MuseumLevel = game.get_node("Level%d" % floor_index)
		var walls_node := level.get_node("Walls")
		var wall_rects := level.wall_rects()
		for wall in walls_node.get_children():
			for child in wall.get_children():
				if child is StaticBody2D:
					all_clean = false
		for rect: Rect2 in wall_rects:
			if not Rect2(Vector2.ZERO, game.world_size).intersects(rect):
				all_clean = false
		for art: MuseumArtwork in level.artwork_nodes():
			var view_pt := art.viewing_position()
			if not art.contains_world_point(view_pt):
				all_clean = false
			for rect: Rect2 in wall_rects:
				if rect.grow(14.0).has_point(view_pt):
					all_clean = false
	_expect(all_clean, "%s real floor plan(s) have valid walls and unobstructed viewing mats" % stage_label)

func _respawn_and_capture(game: Node2D) -> Array:
	for tourist in game.crowd_nodes:
		if is_instance_valid(tourist):
			tourist.queue_free()
	game.crowd_nodes.clear()
	await process_frame
	game._spawn_crowd()
	var layout: Array = []
	for tourist in game.crowd_nodes:
		tourist.set_physics_process(false)
		layout.append([tourist.tourist_type, tourist.position])
	return layout
