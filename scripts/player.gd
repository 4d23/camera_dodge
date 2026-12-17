extends CharacterBody2D

const POSE_TEXTURES := {
	"front": preload("res://assets/player/player_front.png"),
	"back": preload("res://assets/player/player_back.png"),
	"side": preload("res://assets/player/player_side.png"),
	"walk": preload("res://assets/player/player_walk.png"),
	"hide": preload("res://assets/player/player_hide.png"),
	"dash": preload("res://assets/player/player_dash.png"),
}
# Walk cycles per facing. Frames advance with distance walked, so the feet
# keep pace with the floor at any speed. Missing frames fall back to the
# single standing pose for that facing.
const WALK_CYCLES := {
	"front": ["walk", "front", "walk", "front"],
	"side": ["side_a", "side_b", "side_c", "side_d"],
	"back": ["back_a", "back", "back_b", "back"],
}
# World pixels walked per animation frame.
const WALK_STRIDE := 20.0
static var pose_texture_cache := {}
const FOOT_COLLISION_RADIUS := 17.0
# On-screen height of the character in world pixels.
const SPRITE_HEIGHT := 80.0
# Transparent margin below the feet in the sliced pose images.
const SPRITE_FOOT_PADDING := 6.0
# Camera exposure above which the character raises the brochure to hide.
const HIDE_EXPOSURE_THRESHOLD := 0.35
const ICE_ACCEL_MULTIPLIER := 0.34
const ICE_CARVE_MULTIPLIER := 0.46
const ICE_DECEL_MULTIPLIER := 0.14
const ICE_SPEED_MULTIPLIER := 1.10
const FUNNY_POSE_COUNT := 6
const FUNNY_POSE_CAPTIONS := [
	"Frozen Peace-Sign Panic",
	"Hands-Over-Face Flinch",
	"Caught Mid-Tiptoe",
	"Crooked Brochure Peek",
	"Mid-Stride Stumble",
	"“I’m Definitely a Statue”",
]

var speed: float
var acceleration: float
var deceleration: float
var controller_deadzone: float
var invulnerability_duration: float
var dash_speed: float
var dash_duration: float
var dash_cooldown: float
var dash_trail_sample_interval := 0.035
var dash_trail_fade_duration := 0.28
var maximum_energy: float
var energy_recovery_per_second: float
var dash_energy_cost: float
var energy: float
var debug_show_foot_circle := false
var invulnerable := false
var invulnerability_timer := 0.0
var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var dash_was_pressed := false
var dash_trail_sample_timer := 0.0
var last_move_direction := Vector2.RIGHT
var dash_direction := Vector2.RIGHT
var knockback_timer := 0.0
var knockback_velocity := Vector2.ZERO
var character_sprite: Sprite2D
var sanity_impaired := false
var sanity_speed_multiplier := 1.0
var sanity_reverse_controls := false
var camera_threat := 0.0
var outfit_set := ""
var slippery_ice := false
var ice_sliding := false
var current_pose := "front"
var active_funny_pose := ""
var funny_pose_timer := 0.0
# Visual facing only; starts toward the viewer. Dash still uses last_move_direction.
var facing_direction := Vector2.DOWN
var walk_distance := 0.0

func _ready() -> void:
	z_as_relative = false
	_update_depth_z_index()
	character_sprite = Sprite2D.new()
	character_sprite.name = "CharacterSprite"
	# Anchor the sprite at the feet so the body origin and collision circle
	# stay on the floor contact point for every pose.
	character_sprite.centered = false
	# The pose art is ~4x the on-screen size; mipmaps keep it smooth when shrunk.
	character_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(character_sprite)
	_set_pose("front")

func _process(delta: float) -> void:
	_update_depth_z_index()
	_update_pose(delta)

func _physics_process(delta: float) -> void:
	energy = minf(energy + energy_recovery_per_second * delta, maximum_energy)
	var direction := _movement_input()
	if direction.length_squared() > 0.0:
		last_move_direction = direction.normalized()
		facing_direction = last_move_direction
	_update_dash_input()
	_update_velocity(direction, delta)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	move_and_slide()
	_update_dash_trail(delta)
	_update_invulnerability(delta)
	queue_redraw()

func hit() -> void:
	invulnerable = true
	invulnerability_timer = invulnerability_duration
	queue_redraw()

func trigger_funny_pose(pose_index: int, duration := 0.78) -> String:
	var idx := posmod(pose_index, FUNNY_POSE_COUNT)
	var candidate := "funny_%d" % idx
	active_funny_pose = candidate if _pose_texture(candidate, outfit_set) != null else "hide"
	funny_pose_timer = duration
	queue_redraw()
	return active_funny_pose

static func funny_pose_texture(pose_index: int, outfit := "") -> Texture2D:
	var candidate := "funny_%d" % posmod(pose_index, FUNNY_POSE_COUNT)
	var tex := _pose_texture(candidate, outfit)
	if tex != null:
		return tex
	var hide_tex := _pose_texture("hide", outfit)
	return hide_tex if hide_tex != null else POSE_TEXTURES.hide

func get_funny_pose_texture(pose_index: int) -> Texture2D:
	return funny_pose_texture(pose_index, outfit_set)

func set_outfit(new_outfit: String) -> void:
	outfit_set = new_outfit
	if character_sprite != null:
		_set_pose(current_pose)
	queue_redraw()

func set_slippery_ice(enabled: bool) -> void:
	slippery_ice = enabled
	if not enabled:
		ice_sliding = false
	queue_redraw()

static func funny_pose_caption(pose_index: int) -> String:
	return FUNNY_POSE_CAPTIONS[posmod(pose_index, FUNNY_POSE_CAPTIONS.size())]

func apply_knockback(source_position: Vector2, knockback_speed: float, duration: float) -> void:
	var away := global_position - source_position
	if away.length_squared() < 0.01:
		away = -last_move_direction
	knockback_velocity = away.normalized() * knockback_speed
	knockback_timer = duration

func configure(params: Dictionary) -> void:
	speed = float(params.speed)
	acceleration = float(params.acceleration)
	deceleration = float(params.deceleration)
	controller_deadzone = float(params.controller_deadzone)
	invulnerability_duration = float(params.invulnerability_duration)
	dash_speed = float(params.dash_speed)
	dash_duration = float(params.dash_duration)
	dash_cooldown = float(params.dash_cooldown)
	dash_trail_sample_interval = float(params.dash_trail_sample_interval)
	dash_trail_fade_duration = float(params.dash_trail_fade_duration)
	maximum_energy = float(params.energy_maximum)
	energy_recovery_per_second = float(params.energy_recovery_per_second)
	dash_energy_cost = float(params.dash_energy_cost)
	energy = maximum_energy
	debug_show_foot_circle = bool(params.get("debug_show_foot_circle", false))
	if params.has("outfit_set"):
		set_outfit(String(params.get("outfit_set", "")))
	if params.has("slippery_ice"):
		set_slippery_ice(bool(params.get("slippery_ice", false)))

func restore_energy(amount: float) -> void:
	energy = minf(energy + amount, maximum_energy)

func set_sanity_effect(impaired: bool, speed_multiplier: float, reverse_controls: bool) -> void:
	sanity_impaired = impaired
	sanity_speed_multiplier = speed_multiplier
	sanity_reverse_controls = reverse_controls

## Highest exposure (0..1) of any camera currently tracking the player.
func set_camera_threat(value: float) -> void:
	camera_threat = clampf(value, 0.0, 1.0)

func _update_pose(delta: float) -> void:
	if character_sprite == null:
		return
	funny_pose_timer = maxf(funny_pose_timer - delta, 0.0)
	var moving := velocity.length_squared() > 100.0
	var pose := "front"
	var face_left := false
	if dash_timer > 0.0:
		pose = "dash"
		face_left = dash_direction.x < 0.0
	elif funny_pose_timer > 0.0 and active_funny_pose != "" and _pose_texture(active_funny_pose, outfit_set) != null:
		pose = active_funny_pose
	elif invulnerable or camera_threat >= HIDE_EXPOSURE_THRESHOLD:
		pose = "hide"
	else:
		var facing := velocity if moving else facing_direction
		if absf(facing.x) > absf(facing.y) * 1.2:
			pose = "side"
			face_left = facing.x < 0.0
		elif facing.y < 0.0:
			pose = "back"
		else:
			pose = "front"
	# Walking: step through the facing's walk cycle by distance travelled,
	# with a small bob on each footfall. When coasting passively on slippery ice,
	# hold a smooth boots-together glide instead of pedaling legs!
	var bob := 0.0
	var actively_stepping := not (slippery_ice and _movement_input().length_squared() < 0.01)
	if moving and dash_timer <= 0.0 and WALK_CYCLES.has(pose) and actively_stepping:
		walk_distance += velocity.length() * delta
		var cycle: Array = WALK_CYCLES[pose]
		var frame := int(walk_distance / WALK_STRIDE) % cycle.size()
		if _pose_texture(cycle[frame], outfit_set) != null:
			pose = cycle[frame]
		bob = -2.0 * absf(sin(walk_distance / WALK_STRIDE * PI))
	else:
		walk_distance = 0.0
	_set_pose(pose, face_left, bob)

static func _pose_texture(pose: String, outfit := "") -> Texture2D:
	if outfit != "":
		var key := "%s/%s" % [outfit, pose]
		if not pose_texture_cache.has(key):
			var outfit_path := "res://assets/player/%s/player_%s.png" % [outfit, pose]
			if ResourceLoader.exists(outfit_path):
				pose_texture_cache[key] = load(outfit_path)
			else:
				pose_texture_cache[key] = _pose_texture(pose, "")
		return pose_texture_cache[key]
	if POSE_TEXTURES.has(pose):
		return POSE_TEXTURES[pose]
	if not pose_texture_cache.has(pose):
		var path := "res://assets/player/player_%s.png" % pose
		pose_texture_cache[pose] = load(path) if ResourceLoader.exists(path) else null
	return pose_texture_cache[pose]

func _set_pose(pose: String, face_left := false, bob := 0.0) -> void:
	var texture := _pose_texture(pose, outfit_set)
	if texture == null:
		return
	current_pose = pose
	var size := texture.get_size()
	# Every pose shares the front pose's pixel scale so frames never pop in size.
	var front_ref := _pose_texture("front", outfit_set)
	var reference_height: float = front_ref.get_height() if front_ref != null else POSE_TEXTURES.front.get_height()
	var scale_factor := SPRITE_HEIGHT / maxf(reference_height - SPRITE_FOOT_PADDING * 2.0, 1.0)
	character_sprite.texture = texture
	character_sprite.flip_h = face_left
	character_sprite.scale = Vector2.ONE * scale_factor
	character_sprite.offset = Vector2(-size.x * 0.5, -(size.y - SPRITE_FOOT_PADDING))
	character_sprite.position = Vector2(0.0, bob)

func _movement_input() -> Vector2:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var wasd := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	if wasd.length_squared() > 0.0:
		direction = wasd.normalized()
	var analog_direction := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	if analog_direction.length() >= controller_deadzone:
		direction = analog_direction.limit_length(1.0)
	if sanity_impaired and sanity_reverse_controls:
		direction = -direction
	return direction

func _update_dash_input() -> void:
	var dash_pressed := Input.is_physical_key_pressed(KEY_SPACE)
	dash_pressed = dash_pressed or (
		InputMap.has_action("dash") and Input.is_action_pressed("dash")
	)
	var can_dash := (
		not dash_was_pressed
		and dash_cooldown_timer <= 0.0
		and dash_timer <= 0.0
		and energy >= dash_energy_cost
	)
	if dash_pressed and can_dash:
		dash_direction = last_move_direction
		dash_timer = dash_duration
		dash_cooldown_timer = dash_cooldown
		energy -= dash_energy_cost
	dash_was_pressed = dash_pressed

func _update_velocity(direction: Vector2, delta: float) -> void:
	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity = knockback_velocity
	elif dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_direction * dash_speed
	else:
		var has_input := direction.length_squared() > 0.0
		var speed_mult := (sanity_speed_multiplier if sanity_impaired else 1.0) * (ICE_SPEED_MULTIPLIER if slippery_ice else 1.0)
		var movement_speed := speed * speed_mult
		var target_velocity := direction * movement_speed
		var change_rate := acceleration if has_input else deceleration
		if slippery_ice:
			if not has_input:
				change_rate = deceleration * ICE_DECEL_MULTIPLIER
			elif velocity.length() > 35.0 and velocity.normalized().dot(direction.normalized()) < 0.25:
				change_rate = acceleration * ICE_CARVE_MULTIPLIER
			else:
				change_rate = acceleration * ICE_ACCEL_MULTIPLIER
		velocity = velocity.move_toward(target_velocity, change_rate * delta)
		ice_sliding = (
			slippery_ice
			and velocity.length() > 32.0
			and (not has_input or velocity.normalized().dot(direction.normalized()) < 0.60)
		)

func _update_invulnerability(delta: float) -> void:
	if invulnerable:
		invulnerability_timer -= delta
		if invulnerability_timer <= 0.0:
			invulnerable = false
	character_sprite.visible = not invulnerable or int(invulnerability_timer * 12.0) % 2 != 0

func _update_dash_trail(delta: float) -> void:
	if dash_timer <= 0.0:
		dash_trail_sample_timer = 0.0
		return
	dash_trail_sample_timer -= delta
	if dash_trail_sample_timer > 0.0:
		return
	dash_trail_sample_timer = dash_trail_sample_interval
	_spawn_dash_afterimage()

func _spawn_dash_afterimage() -> void:
	var world_parent := get_parent()
	if world_parent == null or character_sprite == null:
		return
	var afterimage := Sprite2D.new()
	afterimage.name = "DashAfterimage"
	afterimage.texture = character_sprite.texture
	afterimage.centered = false
	afterimage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	afterimage.offset = character_sprite.offset
	afterimage.flip_h = character_sprite.flip_h
	afterimage.modulate = Color(0.25, 0.92, 1.0, 0.34)
	afterimage.z_as_relative = false
	afterimage.z_index = z_index - 1
	afterimage.add_to_group("dash_trails")
	world_parent.add_child(afterimage)
	afterimage.global_transform = character_sprite.global_transform
	var fade := afterimage.create_tween()
	fade.set_parallel(true)
	fade.tween_property(afterimage, "modulate:a", 0.0, dash_trail_fade_duration)
	fade.tween_property(
		afterimage,
		"scale",
		afterimage.scale * 0.88,
		dash_trail_fade_duration
	)
	fade.set_parallel(false)
	fade.tween_callback(afterimage.queue_free)

func _update_depth_z_index() -> void:
	# The player's origin is already aligned with the character's feet.
	z_index = int(round(global_position.y))

func _draw() -> void:
	# Flat ground contact shadow under the feet.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
	var shadow_col := Color(0.20, 0.34, 0.44, 0.24) if outfit_set == "arctic" else Color(0.36, 0.30, 0.22, 0.22)
	draw_circle(Vector2.ZERO, 18.0, shadow_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if debug_show_foot_circle:
		draw_circle(Vector2.ZERO, FOOT_COLLISION_RADIUS, Color(0.1, 1.0, 0.25, 0.2))
		draw_arc(
			Vector2.ZERO,
			FOOT_COLLISION_RADIUS,
			0.0,
			TAU,
			32,
			Color(0.1, 1.0, 0.25, 0.95),
			2.0,
			true
		)
	if invulnerable and int(invulnerability_timer * 12.0) % 2 == 0:
		return
	if dash_timer > 0.0:
		draw_line(
			-dash_direction * 22.0,
			-dash_direction * 48.0,
			Color(1.0, 0.85, 0.3, 0.7),
			8.0
		)
	elif slippery_ice and velocity.length() > 32.0:
		# Subtle glacier skate-skid frost trails & snow puffs behind the boots while sliding!
		var slide_dir := velocity.normalized()
		var perp := Vector2(-slide_dir.y, slide_dir.x)
		var trail_len := clampf(velocity.length() * 0.16, 12.0, 38.0)
		var alpha := clampf((velocity.length() - 32.0) / 180.0, 0.22, 0.68)
		for side_s: float in [-1.0, 1.0]:
			var boot_off: Vector2 = perp * (6.5 * side_s)
			draw_line(
				boot_off - slide_dir * 6.0,
				boot_off - slide_dir * (6.0 + trail_len),
				Color(0.92, 0.98, 1.0, alpha),
				2.4
			)
		if ice_sliding:
			draw_circle(-slide_dir * (10.0 + trail_len * 0.65) + perp * 4.0, 3.2, Color(0.95, 0.99, 1.0, alpha * 0.85))
			draw_circle(-slide_dir * (14.0 + trail_len * 0.90) - perp * 4.5, 2.3, Color(0.95, 0.99, 1.0, alpha * 0.65))
