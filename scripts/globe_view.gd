class_name GlobeView
extends Control
## Interactive rotatable 3D Diorama Earth Globe (Option 3) with miniature museum
## landmarks, pushpins, great-circle flight arcs, and gliding paper airplane.

signal pin_selected(stage_index: int)
signal pin_activated(stage_index: int)

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const SERIF_ITALIC_FONT := preload("res://assets/fonts/LibreBaskerville-Italic.ttf")
const EARTH_MAP_TEXTURE := preload("res://assets/globe/earth_diorama_map.jpg")
const AIRPLANE_TEXTURE := preload("res://assets/globe/paper_airplane.png")

const CAM_DIST := 3.25
const CAM_FOV_DEG := 37.5
const HORIZON_Z := 1.0 / CAM_DIST

const TAN_HALF_FOV := tan(deg_to_rad(CAM_FOV_DEG * 0.5))
const TAN_ALPHA := 1.0 / sqrt(CAM_DIST * CAM_DIST - 1.0)

# Rotation state (radians): yaw rotates around Earth's polar Y axis,
# pitch tilts around the horizontal camera X axis.
var globe_yaw := 0.95
var globe_pitch := 0.42
var target_yaw := 0.95
var target_pitch := 0.42
var auto_tweening := true
var is_dragging := false
var drag_moved_px := 0.0
var yaw_velocity := 0.0
var pitch_velocity := 0.0

var stages: Array = []
var unlocked_flags: Array[bool] = []
var completed_flags: Array[bool] = []
var selected_stage_index := 0
var landmark_textures: Array[Texture2D] = []
var pin_hit_rects: Array[Rect2] = []
var hovered_pin := -1
var plane_phase := 0.0
var _stage_unit_points := PackedVector3Array()
var _rotated_points := PackedVector3Array()
var _draw_order: Array[int] = []
var _pill_style := StyleBoxFlat.new()

var viewport_container: SubViewportContainer
var sub_viewport: SubViewport
var earth_mesh_instance: MeshInstance3D
var overlay_canvas: Control

const EARTH_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float map_u_offset = 0.004;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(local_pos);
	float lon = atan(n.x, n.z);
	float lat = asin(clamp(n.y, -1.0, 1.0));

	float u = fract(lon / (2.0 * 3.14159265) + 0.5 + map_u_offset);
	float v = clamp(0.545 - (lat / 3.14159265) * 0.93, 0.002, 0.998);
	vec3 col = texture(earth_tex, vec2(u, v)).rgb;

	// Subtle cartographic graticule lines every 30 degrees.
	float lon_deg = degrees(lon);
	float lat_deg = degrees(lat);
	float g_lon = abs(fract(lon_deg / 30.0 + 0.5) - 0.5);
	float g_lat = abs(fract(lat_deg / 30.0 + 0.5) - 0.5);
	float line_lon = 1.0 - smoothstep(0.005, 0.016, g_lon * max(cos(lat), 0.22));
	float line_lat = 1.0 - smoothstep(0.005, 0.016, g_lat);
	float graticule = max(line_lon, line_lat) * 0.16;
	col = mix(col, vec3(0.36, 0.44, 0.45), graticule);

	// Soft 3/4 gouache studio daylight from upper-left + warm paper rim.
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 light_dir = normalize(vec3(-0.42, 0.52, 0.74));
	float ndotl = dot(world_n, light_dir);
	float shade = mix(0.80, 1.05, smoothstep(-0.55, 0.75, ndotl));
	col *= shade;

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	col = mix(col, vec3(0.96, 0.94, 0.89), rim * 0.28);

	ALBEDO = col;
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pill_style.set_corner_radius_all(4)
	_pill_style.set_border_width_all(1)
	_build_3d_viewport()
	overlay_canvas = Control.new()
	overlay_canvas.name = "GlobeOverlay"
	overlay_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_canvas.draw.connect(_draw_overlay)
	add_child(overlay_canvas)

func configure(
	stage_list: Array,
	unlocked: Array[bool],
	completed: Array[bool],
	initial_selected: int
) -> void:
	stages = stage_list
	unlocked_flags = unlocked
	completed_flags = completed
	landmark_textures.clear()
	pin_hit_rects.resize(stages.size())
	_stage_unit_points.resize(stages.size())
	_rotated_points.resize(stages.size())
	_draw_order.resize(stages.size())
	for idx in stages.size():
		var st: Dictionary = stages[idx]
		var lpath := String(st.get("landmark_path", ""))
		landmark_textures.append(load(lpath) if lpath != "" else null)
		_stage_unit_points[idx] = lat_lon_to_unit_sphere(float(st.lat), float(st.lon))
		_draw_order[idx] = idx
	focus_stage(initial_selected, true)

func focus_stage(index: int, instant := false) -> void:
	if index < 0 or index >= stages.size():
		return
	selected_stage_index = index
	var st: Dictionary = stages[index]
	var lat := deg_to_rad(float(st.get("lat", 40.0)))
	var lon := deg_to_rad(float(st.get("lon", 0.0)))
	# Bias slightly toward the North Atlantic neighborhood so neighboring pins stay visible too.
	var desired_yaw := -lon
	target_yaw = globe_yaw + wrapf(desired_yaw - globe_yaw, -PI, PI)
	target_pitch = clampf(lat * 0.68, -0.65, 1.05)
	auto_tweening = not instant
	if instant:
		globe_yaw = target_yaw
		globe_pitch = target_pitch
		_apply_sphere_basis()
	if overlay_canvas != null:
		overlay_canvas.queue_redraw()

func rotate_by(delta_yaw: float, delta_pitch := 0.0) -> void:
	auto_tweening = false
	yaw_velocity = 0.0
	pitch_velocity = 0.0
	globe_yaw += delta_yaw
	globe_pitch = clampf(globe_pitch + delta_pitch, -0.75, 1.12)
	_apply_sphere_basis()
	if overlay_canvas != null:
		overlay_canvas.queue_redraw()

func _build_3d_viewport() -> void:
	var side := int(minf(size.x, size.y)) if size.x > 0.0 else 560
	viewport_container = SubViewportContainer.new()
	viewport_container.stretch = true
	viewport_container.position = Vector2((size.x - side) * 0.5, (size.y - side) * 0.5)
	viewport_container.size = Vector2(side, side)
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)

	sub_viewport = SubViewport.new()
	sub_viewport.transparent_bg = true
	sub_viewport.size = Vector2i(side, side)
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.own_world_3d = true
	viewport_container.add_child(sub_viewport)

	var root_3d := Node3D.new()
	sub_viewport.add_child(root_3d)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.0, CAM_DIST)
	cam.fov = CAM_FOV_DEG
	cam.current = true
	root_3d.add_child(cam)

	earth_mesh_instance = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 72
	sphere.rings = 36
	earth_mesh_instance.mesh = sphere

	var shader := Shader.new()
	shader.code = EARTH_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("earth_tex", EARTH_MAP_TEXTURE)
	earth_mesh_instance.material_override = mat
	root_3d.add_child(earth_mesh_instance)
	_apply_sphere_basis()

func _globe_basis() -> Basis:
	return Basis(Vector3.RIGHT, globe_pitch) * Basis(Vector3.UP, globe_yaw)

func _apply_sphere_basis() -> void:
	if earth_mesh_instance != null:
		earth_mesh_instance.transform.basis = _globe_basis()

func _process(delta: float) -> void:
	plane_phase = fmod(plane_phase + delta * 0.24, 1.0)
	if is_dragging:
		_apply_sphere_basis()
	elif auto_tweening:
		globe_yaw = lerpf(globe_yaw, target_yaw, 1.0 - exp(-delta * 7.5))
		globe_pitch = lerpf(globe_pitch, target_pitch, 1.0 - exp(-delta * 7.5))
		if absf(globe_yaw - target_yaw) < 0.002 and absf(globe_pitch - target_pitch) < 0.002:
			globe_yaw = target_yaw
			globe_pitch = target_pitch
			auto_tweening = false
		_apply_sphere_basis()
	elif absf(yaw_velocity) > 0.001 or absf(pitch_velocity) > 0.001:
		globe_yaw += yaw_velocity * delta
		globe_pitch = clampf(globe_pitch + pitch_velocity * delta, -0.75, 1.12)
		yaw_velocity = move_toward(yaw_velocity, 0.0, delta * 3.8)
		pitch_velocity = move_toward(pitch_velocity, 0.0, delta * 3.8)
		_apply_sphere_basis()
	if overlay_canvas != null:
		overlay_canvas.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			is_dragging = true
			auto_tweening = false
			drag_moved_px = 0.0
			yaw_velocity = 0.0
			pitch_velocity = 0.0
		else:
			is_dragging = false
			if drag_moved_px < 7.0:
				_handle_click(mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if is_dragging:
			drag_moved_px += mm.relative.length()
			var sens := 0.0058
			globe_yaw += mm.relative.x * sens
			globe_pitch = clampf(globe_pitch + mm.relative.y * sens, -0.75, 1.12)
			yaw_velocity = clampf(mm.relative.x * 0.22, -3.2, 3.2)
			pitch_velocity = clampf(mm.relative.y * 0.16, -2.0, 2.0)
			_apply_sphere_basis()
		else:
			var prev_hover := hovered_pin
			hovered_pin = _hit_test_pin(mm.position)
			if hovered_pin != prev_hover and overlay_canvas != null:
				overlay_canvas.queue_redraw()

func _hit_test_pin(local_pt: Vector2) -> int:
	# Check frontmost/selected pins; pin_hit_rects stores empty Rect2 when occluded.
	for i in range(pin_hit_rects.size() - 1, -1, -1):
		if pin_hit_rects[i].size.x > 0.0 and pin_hit_rects[i].has_point(local_pt):
			return i
	return -1

func _handle_click(local_pt: Vector2) -> void:
	var hit := _hit_test_pin(local_pt)
	if hit < 0:
		return
	if hit == selected_stage_index and hit < unlocked_flags.size() and unlocked_flags[hit]:
		pin_activated.emit(hit)
	else:
		focus_stage(hit, false)
		pin_selected.emit(hit)

static func lat_lon_to_unit_sphere(lat_deg: float, lon_deg: float) -> Vector3:
	var lat := deg_to_rad(lat_deg)
	var lon := deg_to_rad(lon_deg)
	return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))

func _project_3d(world_pt: Vector3) -> Vector2:
	var side := minf(size.x, size.y)
	var center := size * 0.5
	var denom := maxf(CAM_DIST - world_pt.z, 0.1) * TAN_HALF_FOV
	return center + Vector2(world_pt.x / denom, -world_pt.y / denom) * (side * 0.5)

func _sphere_pixel_radius() -> float:
	return (minf(size.x, size.y) * 0.5) * (TAN_ALPHA / TAN_HALF_FOV)

func _draw_overlay() -> void:
	var c := overlay_canvas
	var center := size * 0.5
	var r := _sphere_pixel_radius()

	# Soft editorial drop shadow beneath the 3D globe + crisp cartographic rim outline.
	c.draw_set_transform(Vector2(center.x, center.y + r + 14.0), 0.0, Vector2(1.0, 0.16))
	c.draw_circle(Vector2.ZERO, r * 0.72, Color(0.26, 0.23, 0.18, 0.14))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	c.draw_arc(center, r + 1.0, 0.0, TAU, 96, Color("#7A8783"), 2.0)

	if stages.is_empty():
		return

	var basis := _globe_basis()

	# Draw dotted great-circle travel arcs (Stage I -> Stage II -> Stage III -> Stage IV).
	for seg in range(_stage_unit_points.size() - 1):
		var has_plane := seg == selected_stage_index - 1 or (selected_stage_index == 0 and seg == 0)
		_draw_great_circle_arc(c, basis, _stage_unit_points[seg], _stage_unit_points[seg + 1], has_plane)

	# Depth-sort city pins from back to front without per-frame Dictionary allocations.
	for i in _stage_unit_points.size():
		pin_hit_rects[i] = Rect2()
		_rotated_points[i] = basis * _stage_unit_points[i]
		_draw_order[i] = i
	_draw_order.sort_custom(func(a: int, b: int): return _rotated_points[a].z < _rotated_points[b].z)

	for idx in _draw_order:
		_draw_city_landmark_and_pin(c, idx, _rotated_points[idx])

func _draw_great_circle_arc(c: Control, basis: Basis, ua: Vector3, ub: Vector3, has_plane: bool) -> void:
	var omega := acos(clampf(ua.dot(ub), -1.0, 1.0))
	if omega < 0.01:
		return
	var sin_omega := sin(omega)
	var steps := 30
	for k in range(1, steps):
		if k % 2 == 1:
			continue
		var t0 := float(k) / float(steps)
		var t1 := float(min(k + 1, steps)) / float(steps)
		var p0 := (sin((1.0 - t0) * omega) * ua + sin(t0 * omega) * ub) / sin_omega
		var p1 := (sin((1.0 - t1) * omega) * ua + sin(t1 * omega) * ub) / sin_omega
		# Lift the arc slightly off the ocean surface like an airmail flight curve.
		var lift0 := 1.0 + 0.045 * sin(t0 * PI)
		var lift1 := 1.0 + 0.045 * sin(t1 * PI)
		var r0 := (basis * p0) * lift0
		var r1 := (basis * p1) * lift1
		if r0.z > HORIZON_Z and r1.z > HORIZON_Z:
			c.draw_line(_project_3d(r0), _project_3d(r1), Color(0.55, 0.19, 0.26, 0.82), 2.2)

	# Gliding paper airplane along the active route arc!
	if has_plane and AIRPLANE_TEXTURE != null:
		var tp := lerpf(0.18, 0.82, plane_phase)
		var tp_next := minf(tp + 0.03, 0.98)
		var pm := ((sin((1.0 - tp) * omega) * ua + sin(tp * omega) * ub) / sin_omega) * (1.0 + 0.055 * sin(tp * PI))
		var pn := ((sin((1.0 - tp_next) * omega) * ua + sin(tp_next * omega) * ub) / sin_omega) * (1.0 + 0.055 * sin(tp_next * PI))
		var rm := basis * pm
		var rn := basis * pn
		if rm.z > HORIZON_Z + 0.05:
			var sm := _project_3d(rm)
			var sn := _project_3d(rn)
			var angle := (sn - sm).angle()
			var pw := 34.0
			var ph := pw * float(AIRPLANE_TEXTURE.get_height()) / float(AIRPLANE_TEXTURE.get_width())
			c.draw_set_transform(sm, angle, Vector2.ONE)
			c.draw_texture_rect(AIRPLANE_TEXTURE, Rect2(Vector2(-pw * 0.5, -ph * 0.5), Vector2(pw, ph)), false)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_city_landmark_and_pin(c: Control, idx: int, rot_p: Vector3) -> void:
	if rot_p.z <= HORIZON_Z - 0.02:
		return
	var alpha := clampf((rot_p.z - (HORIZON_Z - 0.02)) / 0.16, 0.0, 1.0)
	var surf_2d := _project_3d(rot_p)
	var selected := idx == selected_stage_index
	var hovered := idx == hovered_pin
	var unlocked := idx < unlocked_flags.size() and unlocked_flags[idx]
	var completed := idx < completed_flags.size() and completed_flags[idx]
	var st: Dictionary = stages[idx]

	# Miniature 3D gouache landmark perched right beside/above the surface pin!
	var tex: Texture2D = landmark_textures[idx] if idx < landmark_textures.size() else null
	var landmark_rect := Rect2(surf_2d, Vector2.ZERO)
	if tex != null:
		var scale_boost := 1.10 if (selected or hovered) else 0.96
		var lw := 92.0 * scale_boost
		var lh := lw * float(tex.get_height()) / maxf(float(tex.get_width()), 1.0)
		var lpos := surf_2d + Vector2(-lw * 0.46, -lh - 6.0)
		landmark_rect = Rect2(lpos, Vector2(lw, lh))
		var tint := Color(1.0, 1.0, 1.0, alpha) if unlocked else Color(0.88, 0.86, 0.82, alpha * 0.78)
		c.draw_texture_rect(tex, landmark_rect, false, tint)

	# Selected pulse ring & pushpin head on the exact geographic coordinate.
	if selected:
		c.draw_arc(surf_2d, 17.0, 0.0, TAU, 32, Color(0.55, 0.18, 0.25, 0.85 * alpha), 2.2)
		c.draw_circle(surf_2d, 17.0, Color(0.55, 0.18, 0.25, 0.13 * alpha))

	var pin_color := Color("#7F2637") if selected else (Color("#3E6B56") if completed else (Color("#B9793D") if unlocked else Color("#857D70")))
	pin_color.a = alpha
	var pin_head := surf_2d + Vector2(3.0, -14.0)
	c.draw_line(surf_2d, pin_head, Color(0.28, 0.25, 0.22, 0.9 * alpha), 2.2)
	c.draw_circle(surf_2d, 3.0, Color(0.22, 0.20, 0.17, 0.45 * alpha))
	c.draw_circle(pin_head, 7.5 if selected else 6.5, pin_color)
	c.draw_circle(pin_head + Vector2(-1.8, -1.8), 2.2, Color(1.0, 0.96, 0.90, 0.55 * alpha))

	# Floating city name tag pill.
	var label_text := String(st.get("short_pin", st.get("city", "Museum")))
	if completed:
		label_text += "  ✓"
	elif not unlocked:
		label_text += "  (Locked)"
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	var tsize := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var pill_size := Vector2(tsize.x + 20.0, 24.0)
	# Place pill cleanly below the pin (or left/right near coastlines to avoid crowding).
	var pill_offset := Vector2(-pill_size.x * 0.5, 11.0)
	if float(st.get("lat", 0.0)) > 75.0:
		pill_offset = Vector2(16.0, -14.0)
	elif float(st.get("lon", 0.0)) < -100.0:
		pill_offset = Vector2(-pill_size.x - 10.0, -6.0)
	elif float(st.get("lon", 0.0)) > -10.0:
		pill_offset = Vector2(14.0, -8.0)
	var pill_rect := Rect2(surf_2d + pill_offset, pill_size)

	if selected:
		_pill_style.bg_color = Color(0.49, 0.16, 0.23, 0.96 * alpha)
		_pill_style.border_color = Color(0.96, 0.92, 0.85, 0.9 * alpha)
	elif completed:
		_pill_style.bg_color = Color(0.85, 0.90, 0.86, 0.95 * alpha)
		_pill_style.border_color = Color(0.32, 0.49, 0.40, 0.7 * alpha)
	else:
		_pill_style.bg_color = Color(0.98, 0.965, 0.935, 0.94 * alpha)
		_pill_style.border_color = Color(0.75, 0.70, 0.61, 0.85 * alpha)
	c.draw_style_box(_pill_style, pill_rect)

	var text_col := Color(0.98, 0.96, 0.92, alpha) if selected else (Color(0.18, 0.32, 0.25, alpha) if completed else Color(0.20, 0.22, 0.26, alpha))
	c.draw_string(
		font,
		pill_rect.position + Vector2(10.0, 16.0),
		label_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		11,
		text_col
	)

	var hit_box := pill_rect.merge(Rect2(surf_2d - Vector2(20, 22), Vector2(40, 34)))
	if landmark_rect.size.x > 0.0:
		hit_box = hit_box.merge(landmark_rect)
	pin_hit_rects[idx] = hit_box
