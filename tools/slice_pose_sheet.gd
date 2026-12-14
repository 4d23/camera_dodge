extends SceneTree
## Cuts a magenta-background pose sheet (3 columns x 2 rows) into sprites.
##
## Usage:
##   godot --headless --path . --script res://tools/slice_pose_sheet.gd -- <sheet> [out_dir] [prefix] [names]
##
##   out_dir  default res://assets/player
##   prefix   default "player_"
##   names    comma-separated pose names, default front,back,side,walk,hide,dash
##   key      background colour: magenta (default) or green
##   ref      optional existing sprite PNG; frames are scaled so their median
##            figure height matches the figure in this sprite (used to add
##            frames to an already-sliced character without size popping)
##
## Every pose is scaled by the same factor and anchored at its feet, so the
## sprites line up when swapped at runtime.

const DEFAULT_POSE_NAMES := ["front", "back", "side", "walk", "hide", "dash"]
const COLUMNS := 3
const ROWS := 2
const TARGET_HEIGHT := 160 # Height of the tallest pose after scaling (~2.5x on-screen size).
const PADDING := 6
const MIN_COMPONENT_PIXELS := 40

# Background key: magenta by default; green for characters that wear pink/plum.
var key_green := false

## How strongly a pixel matches the key colour (> 0 means key-like).
func _key_strength(c: Color) -> float:
	if key_green:
		return c.g - maxf(c.r, c.b)
	return minf(c.r, c.b) - c.g

## Pulls the key-colour channels of a pixel back toward the other channels.
func _suppress_spill(c: Color, margin: float) -> Color:
	if key_green:
		c.g = minf(c.g, maxf(c.r, c.b) + margin)
	else:
		# Only treat red as fringe when blue is also raised (pink), so genuine
		# reds such as the guide's flag keep their colour.
		var pinkish := c.b > c.g + 0.06
		c.b = minf(c.b, c.g + margin)
		if pinkish and c.r > c.g + 0.25:
			c.r = c.g + 0.25
	return c

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Usage: -- <sheet image> [out_dir]")
		quit(1)
		return
	var out_dir := args[1] if args.size() > 1 else "res://assets/player"
	var prefix := args[2] if args.size() > 2 else "player_"
	var pose_names: Array = DEFAULT_POSE_NAMES
	if args.size() > 3:
		pose_names = Array(args[3].split(","))
	key_green = args.size() > 4 and args[4] == "green"
	if pose_names.size() != COLUMNS * ROWS:
		printerr("Expected %d pose names" % (COLUMNS * ROWS))
		quit(1)
		return
	var sheet := Image.load_from_file(args[0])
	if sheet == null or sheet.is_empty():
		printerr("Could not load %s" % args[0])
		quit(1)
		return
	sheet.convert(Image.FORMAT_RGBA8)
	_key_out_magenta(sheet)
	_clean_edges(sheet)

	var cell_size := Vector2i(sheet.get_width() / COLUMNS, sheet.get_height() / ROWS)
	var crops: Array[Image] = []
	var tallest := 0
	for index in pose_names.size():
		var cell_origin := Vector2i(index % COLUMNS * cell_size.x, index / COLUMNS * cell_size.y)
		var cell := sheet.get_region(Rect2i(cell_origin, cell_size))
		_remove_specks(cell)
		var used := cell.get_used_rect()
		if used.size.x == 0:
			printerr("Pose %s is empty" % pose_names[index])
			quit(1)
			return
		var crop := cell.get_region(used)
		crops.append(crop)
		tallest = maxi(tallest, used.size.y)

	var scale := float(TARGET_HEIGHT) / tallest
	var canvas_height := TARGET_HEIGHT + PADDING * 2
	if args.size() > 5:
		var reference := Image.load_from_file(args[5])
		reference.convert(Image.FORMAT_RGBA8)
		var reference_height := reference.get_used_rect().size.y
		var heights: Array[int] = []
		for crop in crops:
			heights.append(crop.get_height())
		heights.sort()
		var median_height := heights[heights.size() / 2]
		scale = float(reference_height) / median_height
		canvas_height = maxi(reference.get_height(), roundi(tallest * scale) + PADDING * 2)
		print("Matching reference figure height %d (scale %.3f)" % [reference_height, scale])
	var scaled: Array[Image] = []
	var canvas_width := 0
	for crop in crops:
		var resized := crop.duplicate() as Image
		resized.resize(
			maxi(roundi(crop.get_width() * scale), 1),
			maxi(roundi(crop.get_height() * scale), 1),
			Image.INTERPOLATE_LANCZOS
		)
		scaled.append(resized)
		canvas_width = maxi(canvas_width, resized.get_width())
	canvas_width += PADDING * 2

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for index in scaled.size():
		var sprite := Image.create_empty(canvas_width, canvas_height, false, Image.FORMAT_RGBA8)
		var pose := scaled[index]
		# Bottom-centre anchor: feet sit on the same baseline for every pose.
		var position := Vector2i(
			(canvas_width - pose.get_width()) / 2,
			canvas_height - PADDING - pose.get_height()
		)
		sprite.blend_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), position)
		var path := "%s/%s%s.png" % [out_dir, prefix, pose_names[index]]
		sprite.save_png(ProjectSettings.globalize_path(path))
		print("Saved %s (%dx%d)" % [path, canvas_width, canvas_height])
	quit(0)

## Converts magenta to transparency with a soft edge and removes magenta spill.
func _key_out_magenta(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			# How key-like the pixel is.
			var magenta := _key_strength(c)
			var alpha := 1.0 - clampf((magenta - 0.25) / 0.4, 0.0, 1.0)
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if alpha < 1.0:
				# Un-mix the key background from anti-aliased edge pixels.
				var bg := Color(0, 1, 0) if key_green else Color(1, 0, 1)
				c.r = clampf((c.r - bg.r * (1.0 - alpha)) / alpha, 0.0, 1.0)
				c.g = clampf((c.g - bg.g * (1.0 - alpha)) / alpha, 0.0, 1.0)
				c.b = clampf((c.b - bg.b * (1.0 - alpha)) / alpha, 0.0, 1.0)
			# Clamp any remaining key tint on the edge.
			if _key_strength(c) > 0.12:
				c = _suppress_spill(c, 0.12)
			c.a = alpha
			image.set_pixel(x, y, c)

## Softens the outermost pixel ring and strips leftover key colour from it.
func _clean_edges(image: Image) -> void:
	var source := image.duplicate() as Image
	var width := image.get_width()
	var height := image.get_height()
	for y in range(1, height - 1):
		for x in range(1, width - 1):
			var c := source.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var edge := false
			for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				if source.get_pixel(x + offset.x, y + offset.y).a < 0.5:
					edge = true
					break
			var near_edge := edge
			if not near_edge:
				# Second ring: JPEG smears magenta about two pixels inward.
				for offset in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
					var nx: int = clampi(x + offset.x, 0, width - 1)
					var ny: int = clampi(y + offset.y, 0, height - 1)
					if source.get_pixel(nx, ny).a < 0.5:
						near_edge = true
						break
			if not near_edge and c.a >= 1.0:
				continue
			c = _suppress_spill(c, 0.04)
			if edge:
				c.a *= 0.55
			image.set_pixel(x, y, c)

## Removes small isolated blobs (JPEG noise) so the crop box hugs the figure.
func _remove_specks(image: Image) -> void:
	var width := image.get_width()
	var height := image.get_height()
	var visited := PackedByteArray()
	visited.resize(width * height)
	for start_y in height:
		for start_x in width:
			var start_index := start_y * width + start_x
			if visited[start_index] or image.get_pixel(start_x, start_y).a < 0.1:
				continue
			var stack: Array[Vector2i] = [Vector2i(start_x, start_y)]
			var component: Array[Vector2i] = []
			visited[start_index] = 1
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				component.append(p)
				for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = p + offset
					if n.x < 0 or n.y < 0 or n.x >= width or n.y >= height:
						continue
					var n_index := n.y * width + n.x
					if visited[n_index] or image.get_pixel(n.x, n.y).a < 0.1:
						continue
					visited[n_index] = 1
					stack.append(n)
			if component.size() < MIN_COMPONENT_PIXELS:
				for p in component:
					image.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
