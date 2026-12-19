class_name PhotoSnapshotView
extends Control
## Renders Polaroid / museum photo prints for the Stage Ending Scrapbook:
## 1) "art" mode: first-person gallery photograph of an exhibit the player visited.
## 2) "photobomb" mode: candid tourist snapshot / influencer livestream frame at the
##    exact museum location where the player bumped into a camera, in a funny pose!

signal photo_clicked(snapshot: Dictionary)

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const SERIF_ITALIC_FONT := preload("res://assets/fonts/LibreBaskerville-Italic.ttf")
const DESK_TEXTURE := preload("res://assets/scene/props/registration_desk.png")
const KIOSK_TEXTURE := preload("res://assets/scene/props/info_kiosk.png")
const COLUMN_TEXTURE := preload("res://assets/scene/props/column.png")
const WATER_CART_TEXTURE := preload("res://assets/scene/props/water_cart.png")
const ICE_CREAM_CART_TEXTURE := preload("res://assets/scene/props/ice_cream_cart.png")

const ARCTIC_LIVESTREAM_COMMENTS := [
	"chat: bigfoot just caught a human in a parka!!",
	"wait a real human tourist at 90°N?! lol",
	"yellow snow parka photobomb 10/10",
	"expedition map shield failed!!",
	"caught mid-slide on the ice!!",
	"she's pretending to be an ice statue",
]

const HAWAII_LIVESTREAM_COMMENTS := [
	"chat: straw sun-hat photobomb at Manoa Falls!!",
	"wait look behind u on the rope bridge lol",
	"hiding behind a mossy banyan tree 10/10",
	"trail map shield failed!! aloha!!",
	"caught mid-stumble on the jungle trail!!",
	"is she pretending to be a tiki statue?!",
]

const LIVESTREAM_COMMENTS := [
	"chat: yellow raincoat photobomb!!",
	"wait look behind u lol",
	"sneakiest museum visitor ever",
	"brochure shield failed 10/10",
	"caught mid-stumble on live!!",
	"why is she posing like a statue",
]

var snapshot: Dictionary = {}
var large_mode := false
var interactive := true
var hovered := false
var photo_canvas: Control
var title_label: Label
var subtitle_label: Label

func configure(data: Dictionary, is_large := false, can_click := true) -> void:
	snapshot = data
	large_mode = is_large
	interactive = can_click
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if interactive:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rebuild_children()
	queue_redraw()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(func():
		if interactive:
			hovered = true
			queue_redraw()
	)
	mouse_exited.connect(func():
		if hovered:
			hovered = false
			queue_redraw()
	)
	if not snapshot.is_empty() and photo_canvas == null:
		_rebuild_children()

func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		photo_clicked.emit(snapshot)

func _photo_rect() -> Rect2:
	var pad := 18.0 if large_mode else 10.0
	var top_pad := 22.0 if large_mode else 13.0
	var bottom_strip := 76.0 if large_mode else 48.0
	return Rect2(
		Vector2(pad, top_pad),
		Vector2(maxf(size.x - pad * 2.0, 40.0), maxf(size.y - top_pad - bottom_strip, 40.0))
	)

func _rebuild_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if size.x <= 10.0 or size.y <= 10.0:
		return

	var prect := _photo_rect()
	photo_canvas = Control.new()
	photo_canvas.name = "PhotoCanvas"
	photo_canvas.position = prect.position
	photo_canvas.size = prect.size
	photo_canvas.clip_contents = true
	photo_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_canvas.draw.connect(_draw_photo_contents)
	add_child(photo_canvas)

	var caption_y := prect.end.y + (10.0 if large_mode else 5.0)
	title_label = Label.new()
	title_label.name = "PhotoTitle"
	title_label.position = Vector2(prect.position.x, caption_y)
	title_label.size = Vector2(prect.size.x, 26.0 if large_mode else 18.0)
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.text = String(snapshot.get("title", "Exhibition Photo"))
	title_label.add_theme_font_override("font", SERIF_FONT)
	title_label.add_theme_font_size_override("font_size", 16 if large_mode else 10)
	title_label.add_theme_color_override("font_color", Color("#23262E"))
	add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.name = "PhotoSubtitle"
	subtitle_label.position = Vector2(prect.position.x, caption_y + (26.0 if large_mode else 17.0))
	subtitle_label.size = Vector2(prect.size.x, 22.0 if large_mode else 16.0)
	subtitle_label.clip_text = true
	subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_label.text = String(snapshot.get("subtitle", ""))
	subtitle_label.add_theme_font_override("font", SERIF_ITALIC_FONT)
	subtitle_label.add_theme_font_size_override("font_size", 13 if large_mode else 9)
	var is_bomb := String(snapshot.get("kind", "art")) == "photobomb"
	subtitle_label.add_theme_color_override("font_color", Color("#7E2E3E") if is_bomb else Color("#6A6153"))
	add_child(subtitle_label)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not snapshot.is_empty():
		_rebuild_children()

func _draw() -> void:
	var card := Rect2(Vector2.ZERO, size)
	var shadow_off := Vector2(3.0, 5.0) if hovered else Vector2(2.0, 3.5)
	draw_rect(Rect2(card.position + shadow_off, card.size), Color(0.18, 0.15, 0.12, 0.18 if hovered else 0.12), true)
	draw_rect(card, Color("#FFFDF8"), true)
	var border_col := Color("#8C3647") if hovered else Color("#CBBFA9")
	draw_rect(card, border_col, false, 2.0 if hovered else 1.2)

	# Translucent archival masking tape strip at top center of the Polaroid.
	var tape_w := 56.0 if large_mode else 36.0
	var tape_h := 12.0 if large_mode else 8.0
	var tape_rect := Rect2(Vector2((size.x - tape_w) * 0.5, -tape_h * 0.35), Vector2(tape_w, tape_h))
	draw_rect(tape_rect, Color(0.91, 0.86, 0.73, 0.72), true)
	draw_rect(tape_rect, Color(0.74, 0.68, 0.55, 0.45), false, 1.0)

	var prect := _photo_rect()
	draw_rect(prect.grow(1.0), Color("#BFB49F"), false, 1.0)

func _draw_photo_contents() -> void:
	if photo_canvas == null or snapshot.is_empty():
		return
	if String(snapshot.get("kind", "art")) == "photobomb":
		_draw_photobomb_scene(photo_canvas)
	else:
		_draw_art_photograph(photo_canvas)

func _draw_art_photograph(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var theme_id := String(snapshot.get("theme_id", "louvre"))
	var art_name := String(snapshot.get("artwork_name", ""))
	var is_mirror_art := art_name == "INFINITY MIRROR LANTERNS"

	# 1. First-person museum wall & gallery floor strip matching the stage's architecture.
	var floor_y := h * 0.84
	if is_mirror_art:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#171A26"), true)
		var lcols := [Color(1.0, 0.84, 0.46, 0.82), Color(1.0, 0.68, 0.52, 0.76), Color(0.90, 0.93, 1.0, 0.70)]
		for i in 28:
			var lx := fmod(float(i * 67 + 19), w - 16.0) + 8.0
			var ly := fmod(float(i * 43 + 11), h - 14.0) + 7.0
			var lr := (2.6 if large_mode else 1.6) + float(i % 3) * 0.8
			var lc: Color = lcols[i % 3]
			c.draw_circle(Vector2(lx, ly), lr * 2.4, Color(lc.r, lc.g, lc.b, 0.18))
			c.draw_circle(Vector2(lx, ly), lr, lc)
	elif theme_id == "north_pole_ice_cave":
		c.draw_rect(Rect2(0.0, 0.0, w, floor_y), Color("#B3D6E7"), true)
		c.draw_rect(Rect2(0.0, 0.0, w, 6.0), Color("#EFF9FE"), true)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.18, 0.0),
			Vector2(w * 0.68, 0.0),
			Vector2(w * 0.88, floor_y),
			Vector2(w * 0.36, floor_y),
		]), Color(0.66, 0.97, 0.89, 0.26))
		c.draw_rect(Rect2(0.0, floor_y - 7.0, w, 7.0), Color("#75A4BC"), true)
		c.draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#DFEFF7"), true)
	elif theme_id == "la_modern":
		c.draw_rect(Rect2(0.0, 0.0, w, floor_y), Color("#F2F4F4"), true)
		# Soft diagonal skylight sunbeam across gallery wall.
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.12, 0.0),
			Vector2(w * 0.62, 0.0),
			Vector2(w * 0.84, floor_y),
			Vector2(w * 0.34, floor_y),
		]), Color(1.0, 0.995, 0.96, 0.45))
		c.draw_rect(Rect2(0.0, floor_y - 3.0, w, 3.0), Color("#343940"), true)
		c.draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#DFE3E6"), true)
	elif theme_id == "ny_natural_history":
		c.draw_rect(Rect2(0.0, 0.0, w, floor_y * 0.68), Color("#E6DEC9"), true)
		c.draw_rect(Rect2(0.0, floor_y * 0.68, w, floor_y * 0.32), Color("#6D4D35"), true)
		c.draw_line(Vector2(0.0, floor_y * 0.68), Vector2(w, floor_y * 0.68), Color("#B69758"), 1.6)
		c.draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#EAE2D1"), true)
	elif theme_id == "hawaii_rainforest":
		c.draw_rect(Rect2(0.0, 0.0, w, floor_y), Color("#4C7948"), true)
		c.draw_rect(Rect2(0.0, floor_y - 6.0, w, 6.0), Color("#5D4531"), true)
		c.draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#B8986C"), true)
	else:
		c.draw_rect(Rect2(0.0, 0.0, w, floor_y), Color("#CFD5C7"), true)
		c.draw_rect(Rect2(0.0, 0.0, w, 6.0), Color("#E4DDD0"), true)
		c.draw_rect(Rect2(0.0, floor_y - 9.0, w, 9.0), Color("#B7AEA2"), true)
		c.draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#E9DFCB"), true)
		# Subtle gallery spotlight cone from top.
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.32, 0.0),
			Vector2(w * 0.68, 0.0),
			Vector2(w * 0.86, floor_y),
			Vector2(w * 0.14, floor_y),
		]), Color(1.0, 0.98, 0.91, 0.22))

	# 2. Framed artwork centered on the wall.
	var tex: Texture2D = snapshot.get("texture") as Texture2D
	if tex == null and snapshot.has("texture_path"):
		tex = load(String(snapshot.texture_path))
	var aspect := 0.82
	if tex != null and tex.get_height() > 0:
		aspect = clampf(float(tex.get_width()) / float(tex.get_height()), 0.62, 1.50)
	var max_h := floor_y * 0.68
	var max_w := w * 0.66
	var img_h := max_h
	var img_w := img_h * aspect
	if img_w > max_w:
		img_w = max_w
		img_h = img_w / aspect
	var img_rect := Rect2(Vector2((w - img_w) * 0.5, (floor_y - img_h) * 0.50), Vector2(img_w, img_h))
	var frame_pad := 9.0 if large_mode else 5.5
	var frame_rect := img_rect.grow(frame_pad)

	c.draw_rect(Rect2(frame_rect.position + Vector2(2.0, 3.5), frame_rect.size), Color(0.14, 0.12, 0.10, 0.22), true)
	if theme_id == "north_pole_ice_cave":
		c.draw_rect(frame_rect, Color("#4D7B93"), true)
		c.draw_rect(frame_rect.grow(-2.0), Color("#C2E4F2"), true)
		c.draw_rect(frame_rect.grow(-4.0), Color("#EFFAFE"), true)
	elif theme_id == "la_modern":
		c.draw_rect(frame_rect, Color("#262A30"), true)
		c.draw_rect(frame_rect.grow(-2.0), Color("#FAFAFA"), true)
	elif theme_id == "ny_natural_history":
		c.draw_rect(frame_rect, Color("#493322"), true)
		c.draw_rect(frame_rect.grow(-2.0), Color("#B89855"), true)
		c.draw_rect(frame_rect.grow(-4.0), Color("#F2EBD9"), true)
	elif theme_id == "hawaii_rainforest":
		c.draw_rect(frame_rect, Color("#4A321F"), true)
		c.draw_rect(frame_rect.grow(-2.0), Color("#C39B58"), true)
		c.draw_rect(frame_rect.grow(-4.0), Color("#F4EDE0"), true)
	else:
		c.draw_rect(frame_rect, Color("#5A4730"), true)
		c.draw_rect(frame_rect.grow(-2.0), Color("#C6A664"), true)
		c.draw_rect(frame_rect.grow(-4.2), Color("#F6F0E4"), true)

	if tex != null:
		c.draw_texture_rect(tex, img_rect, false)
	else:
		c.draw_rect(img_rect, Color("#8D7B65"), true)

	# Small museum wall placard beside the frame + foreground velvet stanchion rope.
	var plaque := Rect2(Vector2(frame_rect.end.x + (8.0 if large_mode else 5.0), frame_rect.end.y - 14.0), Vector2(14.0 if large_mode else 9.0, 10.0 if large_mode else 6.5))
	if plaque.end.x < w - 4.0:
		c.draw_rect(plaque, Color("#D8C394") if theme_id != "la_modern" else Color("#E4E7EA"), true)
		c.draw_rect(plaque, Color("#7A6844"), false, 0.8)

	if theme_id not in ["la_modern", "hawaii_rainforest"]:
		var rope_y := floor_y + (h - floor_y) * 0.25
		var p_left := Vector2(w * 0.24, rope_y - (10.0 if large_mode else 6.0))
		var p_right := Vector2(w * 0.76, rope_y - (10.0 if large_mode else 6.0))
		c.draw_line(p_left, Vector2(p_left.x, h), Color("#B99955"), 2.0)
		c.draw_line(p_right, Vector2(p_right.x, h), Color("#B99955"), 2.0)
		c.draw_circle(p_left, 2.5, Color("#D7B870"))
		c.draw_circle(p_right, 2.5, Color("#D7B870"))
		var rope_col := Color("#C86438") if theme_id == "north_pole_ice_cave" else Color("#7D2939")
		c.draw_arc(Vector2(w * 0.5, rope_y - (14.0 if large_mode else 9.0)), w * 0.26, 0.14 * PI, 0.86 * PI, 16, rope_col, 2.0)

	# Subtle camera viewfinder corner ticks.
	_draw_viewfinder_corners(c, Color(1.0, 0.99, 0.95, 0.52))

func _draw_photobomb_scene(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var world_rect: Rect2 = snapshot.get("world_rect", Rect2(800, 700, 420, 295))
	var scale_x := w / maxf(world_rect.size.x, 1.0)
	var scale_y := h / maxf(world_rect.size.y, 1.0)
	var zoom := minf(scale_x, scale_y)
	var world_origin := world_rect.get_center() - (c.size / zoom) * 0.5
	var visible_world := Rect2(world_origin, c.size / zoom)

	var theme_id := String(snapshot.get("theme_id", "louvre"))
	var plan_style := String(snapshot.get("plan_style", ""))

	# 1. Exact museum floor surface at the world coordinates where the photo happened!
	_draw_world_floor_patch(c, visible_world, zoom, theme_id, plan_style)

	# 2. Nearby floor/wall artworks in the background of the shot.
	var artworks: Array = snapshot.get("artworks", [])
	for art_item in artworks:
		_draw_world_artwork_in_photo(c, art_item, world_origin, zoom, theme_id)

	# 3. Depth-sorted walls, columns, carts, tourists, AND the player in her funny pose!
	var drawables: Array[Dictionary] = []
	for wall_item in snapshot.get("walls", []):
		drawables.append({
			"kind": "wall",
			"y": float(wall_item.rect.end.y),
			"data": wall_item,
		})
	for npc_item in snapshot.get("tourists", []):
		drawables.append({
			"kind": "tourist",
			"y": float(npc_item.foot_pos.y),
			"data": npc_item,
		})
	var player_pos: Vector2 = snapshot.get("player_pos", world_rect.get_center())
	drawables.append({
		"kind": "player",
		"y": player_pos.y + 0.5,
		"data": snapshot,
	})
	drawables.sort_custom(func(a, b): return float(a.y) < float(b.y))

	for entry in drawables:
		match String(entry.kind):
			"wall":
				_draw_world_wall_in_photo(c, entry.data, world_origin, zoom, theme_id)
			"tourist":
				_draw_world_tourist_in_photo(c, entry.data, world_origin, zoom)
			"player":
				_draw_funny_player_in_photo(c, entry.data, world_origin, zoom)

	# 4. Camera viewfinder / Influencer Livestream HUD overlay!
	var by_influencer := bool(snapshot.get("by_influencer", false))
	var font: Font = SERIF_FONT if SERIF_FONT != null else ThemeDB.fallback_font
	if by_influencer:
		var live_pill := Rect2(Vector2(7.0, 7.0), Vector2(54.0 if large_mode else 40.0, 18.0 if large_mode else 13.0))
		c.draw_rect(live_pill, Color(0.76, 0.12, 0.24, 0.90), true)
		c.draw_circle(live_pill.position + Vector2(8.0 if large_mode else 6.0, live_pill.size.y * 0.5), 2.6 if large_mode else 1.9, Color.WHITE)
		c.draw_string(font, live_pill.position + Vector2(15.0 if large_mode else 11.0, live_pill.size.y - (4.0 if large_mode else 3.0)), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if large_mode else 7, Color.WHITE)

		var pose_idx := int(snapshot.get("funny_pose_index", 0))
		var comments_pool: Array = LIVESTREAM_COMMENTS
		if theme_id == "north_pole_ice_cave":
			comments_pool = ARCTIC_LIVESTREAM_COMMENTS
		elif theme_id == "hawaii_rainforest":
			comments_pool = HAWAII_LIVESTREAM_COMMENTS
		var chat_msg: String = comments_pool[posmod(pose_idx, comments_pool.size())]
		var chat_h := 20.0 if large_mode else 14.0
		var chat_w := minf(w - 14.0, font.get_string_size(chat_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if large_mode else 7).x + 16.0)
		var chat_rect := Rect2(Vector2(7.0, h - chat_h - 6.0), Vector2(chat_w, chat_h))
		c.draw_rect(chat_rect, Color(0.10, 0.11, 0.15, 0.72), true)
		c.draw_string(font, chat_rect.position + Vector2(7.0, chat_h - (5.0 if large_mode else 3.5)), chat_msg, HORIZONTAL_ALIGNMENT_LEFT, chat_w - 10.0, 10 if large_mode else 7, Color("#F8F4EC"))
	else:
		_draw_viewfinder_corners(c, Color(1.0, 0.96, 0.88, 0.72))
		var stamp := "SNAP #%d" % int(snapshot.get("index", 1))
		var sf := 10 if large_mode else 7
		var sw := font.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, sf).x
		c.draw_string(font, Vector2(w - sw - 8.0, h - 7.0), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, sf, Color(0.96, 0.72, 0.32, 0.92))

func _draw_world_floor_patch(c: Control, vis: Rect2, zoom: float, theme_id: String, plan_style: String) -> void:
	var base := Color("#EFE9DC")
	var grid_col := Color(0.70, 0.65, 0.57, 0.30)
	var step := 150.0
	if theme_id == "la_modern":
		base = Color("#E5E8EA")
		grid_col = Color(0.56, 0.60, 0.64, 0.30)
		step = 190.0
	elif theme_id == "ny_natural_history":
		base = Color("#EAE2D1")
		grid_col = Color(0.70, 0.58, 0.34, 0.38)
		step = 180.0
	elif theme_id == "north_pole_ice_cave":
		base = Color("#DFEFF7")
		grid_col = Color(0.45, 0.68, 0.81, 0.35)
		step = 210.0
	elif theme_id == "hawaii_rainforest":
		base = Color("#C6A87D")
		grid_col = Color(0.38, 0.54, 0.32, 0.28)
		step = 220.0
	c.draw_rect(Rect2(Vector2.ZERO, c.size), base, true)

	# Herringbone / terrazzo / zone highlights matching the exact real room!
	if plan_style == "louvre_denon" or (theme_id == "louvre" and vis.get_center().x > 1680.0):
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#EAE0CC"), true)
		var runner_world := Rect2(140.0, 842.0, 900.0, 116.0)
		if plan_style == "louvre_denon" and vis.intersects(runner_world):
			var r_loc := Rect2((runner_world.position - vis.position) * zoom, runner_world.size * zoom)
			c.draw_rect(r_loc, Color(0.54, 0.22, 0.27, 0.18), true)
			c.draw_rect(r_loc, Color(0.68, 0.55, 0.33, 0.45), false, 1.4)
	elif plan_style == "amnh_ocean":
		var ocean_world := Rect2(820.0, 490.0, 880.0, 820.0)
		if vis.intersects(ocean_world):
			var o_loc := Rect2((ocean_world.position - vis.position) * zoom, ocean_world.size * zoom)
			c.draw_rect(o_loc, Color("#C3D5D6"), true)
			c.draw_rect(o_loc, Color("#8A7648"), false, 1.6)

	var x0 := floorf(vis.position.x / step) * step
	var x := x0
	while x <= vis.end.x:
		var sx := (x - vis.position.x) * zoom
		c.draw_line(Vector2(sx, 0.0), Vector2(sx, c.size.y), grid_col, 1.0)
		x += step
	var y0 := floorf(vis.position.y / step) * step
	var y := y0
	while y <= vis.end.y:
		var sy := (y - vis.position.y) * zoom
		c.draw_line(Vector2(0.0, sy), Vector2(c.size.x, sy), grid_col, 1.0)
		y += step

	if plan_style == "arctic_ice_cave":
		var grotto_world := Rect2(1480.0, 150.0, 660.0, 460.0)
		if vis.intersects(grotto_world):
			var g_loc := Rect2((grotto_world.position - vis.position) * zoom, grotto_world.size * zoom)
			c.draw_rect(g_loc, Color("#1C3347"), true)
			var gcols := [Color(0.56, 0.96, 0.86, 0.82), Color(0.68, 0.88, 1.0, 0.80)]
			for i in 28:
				var wx := grotto_world.position.x + 24.0 + fmod(float(i * 103 + 29), grotto_world.size.x - 48.0)
				var wy := grotto_world.position.y + 24.0 + fmod(float(i * 79 + 17), grotto_world.size.y - 48.0)
				if vis.has_point(Vector2(wx, wy)):
					var sp := (Vector2(wx, wy) - vis.position) * zoom
					var gc: Color = gcols[i % 2]
					c.draw_circle(sp, 3.8 * zoom, Color(gc.r, gc.g, gc.b, 0.20))
					c.draw_circle(sp, 1.7 * zoom, gc)

	# Special room floor: The Broad's darkened starry Kusama Infinity Mirror Room!
	if plan_style == "broad_veil":
		var mirror_world := Rect2(1320.0, 200.0, 480.0, 440.0)
		if vis.intersects(mirror_world):
			var m_loc := Rect2((mirror_world.position - vis.position) * zoom, mirror_world.size * zoom)
			c.draw_rect(m_loc, Color("#181B26"), true)
			var lcols := [Color(1.0, 0.84, 0.46, 0.85), Color(1.0, 0.68, 0.52, 0.78), Color(0.92, 0.94, 1.0, 0.72)]
			for i in 36:
				var wx := mirror_world.position.x + 24.0 + fmod(float(i * 97 + 31), mirror_world.size.x - 48.0)
				var wy := mirror_world.position.y + 24.0 + fmod(float(i * 73 + 19), mirror_world.size.y - 48.0)
				if vis.has_point(Vector2(wx, wy)):
					var sp := (Vector2(wx, wy) - vis.position) * zoom
					var lc: Color = lcols[i % 3]
					c.draw_circle(sp, 4.0 * zoom, Color(lc.r, lc.g, lc.b, 0.20))
					c.draw_circle(sp, 1.8 * zoom, lc)

func _draw_world_artwork_in_photo(c: Control, art_item: Dictionary, origin: Vector2, zoom: float, theme_id: String) -> void:
	var pos: Vector2 = (art_item.pos - origin) * zoom
	var sc: float = float(art_item.get("scale", 1.2)) * zoom
	var is_wide_frame := theme_id in ["north_pole_ice_cave", "hawaii_rainforest"]
	var frect := Rect2(pos + (Vector2(-58.0, -42.0) if is_wide_frame else Vector2(-43.0, -56.0)) * sc, (Vector2(116.0, 84.0) if is_wide_frame else Vector2(86.0, 112.0)) * sc)
	var irect := Rect2(pos + (Vector2(-50.0, -34.0) if is_wide_frame else Vector2(-35.0, -48.0)) * sc, (Vector2(100.0, 68.0) if is_wide_frame else Vector2(70.0, 96.0)) * sc)
	if theme_id == "north_pole_ice_cave":
		c.draw_rect(frect, Color("#4D7B93"), true)
		c.draw_rect(frect.grow(-2.2 * sc), Color("#C2E4F2"), true)
	elif theme_id == "hawaii_rainforest":
		c.draw_rect(frect, Color("#4A321F"), true)
		c.draw_rect(frect.grow(-2.2 * sc), Color("#C39B58"), true)
	elif theme_id == "la_modern":
		c.draw_rect(frect, Color("#2A2E35"), true)
		c.draw_rect(frect.grow(-2.0 * sc), Color("#FAFAFA"), true)
	elif theme_id == "ny_natural_history":
		c.draw_rect(frect, Color("#493322"), true)
		c.draw_rect(frect.grow(-2.5 * sc), Color("#B89855"), true)
	else:
		c.draw_rect(frect, Color("#5A4730"), true)
		c.draw_rect(frect.grow(-2.5 * sc), Color("#C2A262"), true)
	var tex: Texture2D = art_item.get("texture") as Texture2D
	if tex != null:
		c.draw_texture_rect(tex, irect, false)

func _draw_world_wall_in_photo(c: Control, wall_item: Dictionary, origin: Vector2, zoom: float, theme_id: String) -> void:
	var wrect: Rect2 = wall_item.rect
	var lrect := Rect2((wrect.position - origin) * zoom, wrect.size * zoom)
	var stype := String(wall_item.get("structure_type", "wall"))
	var prop_tex: Texture2D = null
	match stype:
		"column":
			if theme_id == "north_pole_ice_cave":
				var base_y := lrect.end.y
				var cx := lrect.get_center().x
				var hw := lrect.size.x * 0.48
				var sh := lrect.size.x * 1.48
				c.draw_colored_polygon(PackedVector2Array([Vector2(cx - hw, base_y - 3.0 * zoom), Vector2(cx - 1.5 * zoom, base_y - sh), Vector2(cx, base_y)]), Color("#A7CFE3"))
				c.draw_colored_polygon(PackedVector2Array([Vector2(cx, base_y), Vector2(cx - 1.5 * zoom, base_y - sh), Vector2(cx + hw, base_y - 3.0 * zoom)]), Color("#EFFAFE"))
				return
			elif theme_id == "hawaii_rainforest":
				c.draw_circle(lrect.get_center(), lrect.size.x * 0.48, Color("#595650"))
				c.draw_circle(lrect.get_center() + Vector2(0.0, -lrect.size.y * 0.16), lrect.size.x * 0.36, Color("#4D7E45"))
				return
			prop_tex = COLUMN_TEXTURE
		"registration_desk":
			prop_tex = DESK_TEXTURE
		"information_kiosk":
			prop_tex = KIOSK_TEXTURE
		"water_shop":
			prop_tex = WATER_CART_TEXTURE
		"ice_cream_shop":
			prop_tex = ICE_CREAM_CART_TEXTURE
	if prop_tex != null:
		var tw := lrect.size.x * 1.06
		var th := tw * float(prop_tex.get_height()) / maxf(float(prop_tex.get_width()), 1.0)
		var dest := Rect2(Vector2(lrect.get_center().x - tw * 0.5, lrect.end.y - th), Vector2(tw, th))
		c.draw_texture_rect(prop_tex, dest, false)
		return

	var vh := 36.0 * zoom
	var raised := Rect2(lrect.position - Vector2(0.0, vh), lrect.size)
	var front := Rect2(Vector2(lrect.position.x, raised.end.y), Vector2(lrect.size.x, vh))
	if theme_id == "la_modern":
		c.draw_rect(front, Color("#ECEFED"), true)
		c.draw_rect(Rect2(front.position.x, front.end.y - 3.5 * zoom, front.size.x, 3.5 * zoom), Color("#363B42"), true)
		c.draw_rect(raised, Color("#F9F9F7"), true)
		c.draw_rect(raised, Color("#AEB6BE"), false, 1.0)
	elif theme_id == "north_pole_ice_cave":
		c.draw_rect(front, Color("#A4CCE0"), true)
		c.draw_rect(Rect2(front.position.x, front.end.y - vh * 0.30, front.size.x, vh * 0.30), Color("#78A6BE"), true)
		c.draw_rect(raised, Color("#E3F3FA"), true)
		c.draw_rect(raised, Color("#739EB5"), false, 1.0)
	elif theme_id == "hawaii_rainforest":
		c.draw_rect(front, Color("#65503D"), true)
		c.draw_rect(raised, Color("#467743"), true)
		c.draw_rect(raised, Color("#294A2A"), false, 1.0)
	elif theme_id == "ny_natural_history":
		c.draw_rect(front, Color("#E0D6C3"), true)
		c.draw_rect(Rect2(front.position.x, front.end.y - vh * 0.55, front.size.x, vh * 0.55), Color("#6D4D35"), true)
		c.draw_rect(raised, Color("#E7DEC9"), true)
		c.draw_rect(raised, Color("#7B6046"), false, 1.0)
	else:
		c.draw_rect(front, Color("#CBD1C3"), true)
		c.draw_rect(raised, Color("#ECE5D8"), true)
		c.draw_rect(raised, Color("#968D7F"), false, 1.0)

func _draw_world_tourist_in_photo(c: Control, npc_item: Dictionary, origin: Vector2, zoom: float) -> void:
	var tex: Texture2D = npc_item.get("texture") as Texture2D
	if tex == null:
		return
	var foot_screen: Vector2 = (npc_item.foot_pos - origin) * zoom
	var sprite_h: float = float(npc_item.get("sprite_height", 80.0)) * zoom
	var draw_h := sprite_h
	var draw_w := draw_h * float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
	c.draw_set_transform(foot_screen, 0.0, Vector2(1.0, 0.36))
	c.draw_circle(Vector2.ZERO, maxf(13.0 * zoom, draw_w * 0.34), Color(0.28, 0.23, 0.17, 0.20))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var dest := Rect2(Vector2(foot_screen.x - draw_w * 0.5, foot_screen.y - draw_h), Vector2(draw_w, draw_h))
	if bool(npc_item.get("flip_h", false)):
		dest.size.x = -dest.size.x
	c.draw_texture_rect(tex, dest, false)

func _draw_funny_player_in_photo(c: Control, data: Dictionary, origin: Vector2, zoom: float) -> void:
	var tex: Texture2D = data.get("player_texture") as Texture2D
	if tex == null:
		return
	var p_screen: Vector2 = (data.get("player_pos", Vector2.ZERO) - origin) * zoom
	# Slightly boost player visibility (~1.08x) so her funny expression reads clearly in thumbnails too!
	var draw_h := 88.0 * zoom
	var draw_w := draw_h * float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)

	# Soft spotlight halo & comic startle ticks around the caught player!
	var head_center := p_screen + Vector2(0.0, -draw_h * 0.62)
	c.draw_circle(head_center, 34.0 * zoom, Color(1.0, 0.95, 0.76, 0.24))
	c.draw_arc(head_center, 31.0 * zoom, 0.0, TAU, 28, Color(0.84, 0.24, 0.32, 0.68), maxf(1.4, 1.8 * zoom))

	c.draw_set_transform(p_screen, 0.0, Vector2(1.0, 0.36))
	c.draw_circle(Vector2.ZERO, 15.0 * zoom, Color(0.26, 0.21, 0.16, 0.24))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var dest := Rect2(Vector2(p_screen.x - draw_w * 0.5, p_screen.y - draw_h), Vector2(draw_w, draw_h))
	if bool(data.get("player_flip_h", false)):
		dest.size.x = -dest.size.x
	c.draw_texture_rect(tex, dest, false)

	# 3 cute hand-drawn gouache comic startle rays above her hood!
	var crown := p_screen + Vector2(0.0, -draw_h - 3.0 * zoom)
	for ray_deg in [-36.0, 0.0, 36.0]:
		var dir := Vector2.from_angle(deg_to_rad(-90.0 + ray_deg))
		c.draw_line(crown + dir * (3.0 * zoom), crown + dir * (11.0 * zoom), Color("#D8434E"), maxf(1.4, 2.0 * zoom))

func _draw_viewfinder_corners(c: Control, col: Color) -> void:
	var m := 8.0 if large_mode else 5.0
	var arm := 14.0 if large_mode else 8.0
	var w := c.size.x
	var h := c.size.y
	# Top-left, Top-right, Bottom-left, Bottom-right brackets.
	c.draw_line(Vector2(m, m), Vector2(m + arm, m), col, 1.4)
	c.draw_line(Vector2(m, m), Vector2(m, m + arm), col, 1.4)
	c.draw_line(Vector2(w - m, m), Vector2(w - m - arm, m), col, 1.4)
	c.draw_line(Vector2(w - m, m), Vector2(w - m, m + arm), col, 1.4)
	c.draw_line(Vector2(m, h - m), Vector2(m + arm, h - m), col, 1.4)
	c.draw_line(Vector2(m, h - m), Vector2(m, h - m - arm), col, 1.4)
	c.draw_line(Vector2(w - m, h - m), Vector2(w - m - arm, h - m), col, 1.4)
	c.draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - arm), col, 1.4)
