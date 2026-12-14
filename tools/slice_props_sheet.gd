extends SceneTree
## Cuts a 3x2 green-screen or magenta-screen prop sheet into individual trimmed PNGs.
##
## Usage:
##   godot --headless --path . --script res://tools/slice_props_sheet.gd -- <sheet> <out_dir> <names_csv> [green|magenta] [cols] [rows]

const DEFAULT_COLUMNS := 3
const DEFAULT_ROWS := 2
const MAX_DIMENSION := 240
const PADDING := 4
const MIN_COMPONENT_PIXELS := 60

var key_green := true

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("Usage: -- <sheet> <out_dir> <names_csv> [green|magenta]")
		quit(1)
		return
	var out_dir := args[1]
	var names := Array(args[2].split(","))
	key_green = args.size() <= 3 or args[3] == "green"
	var cols := int(args[4]) if args.size() > 4 else DEFAULT_COLUMNS
	var rows := int(args[5]) if args.size() > 5 else DEFAULT_ROWS

	var sheet := Image.load_from_file(args[0])
	if sheet == null or sheet.is_empty():
		printerr("Could not load %s" % args[0])
		quit(1)
		return
	sheet.convert(Image.FORMAT_RGBA8)
	_key_out(sheet)
	_clean_edges(sheet)

	var cell_size := Vector2i(sheet.get_width() / cols, sheet.get_height() / rows)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	for index in names.size():
		var origin := Vector2i((index % cols) * cell_size.x, (index / cols) * cell_size.y)
		var cell := sheet.get_region(Rect2i(origin, cell_size))
		_remove_specks(cell)
		var used := cell.get_used_rect()
		if used.size.x == 0:
			printerr("Prop %s is empty" % names[index])
			quit(1)
			return
		var crop := cell.get_region(used)
		var longest := maxi(crop.get_width(), crop.get_height())
		var scale := float(MAX_DIMENSION) / float(longest)
		crop.resize(
			maxi(roundi(crop.get_width() * scale), 1),
			maxi(roundi(crop.get_height() * scale), 1),
			Image.INTERPOLATE_LANCZOS
		)
		var out := Image.create_empty(
			crop.get_width() + PADDING * 2,
			crop.get_height() + PADDING * 2,
			false,
			Image.FORMAT_RGBA8
		)
		out.blend_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(PADDING, PADDING))
		var path := "%s/%s.png" % [out_dir, names[index]]
		out.save_png(ProjectSettings.globalize_path(path))
		print("Saved %s (%dx%d)" % [path, out.get_width(), out.get_height()])
	quit(0)

func _key_strength(c: Color) -> float:
	if key_green:
		return c.g - maxf(c.r, c.b)
	return minf(c.r, c.b) - c.g

func _suppress_spill(c: Color, margin: float) -> Color:
	if key_green:
		c.g = minf(c.g, maxf(c.r, c.b) + margin)
	else:
		var pinkish := c.b > c.g + 0.06
		c.b = minf(c.b, c.g + margin)
		if pinkish and c.r > c.g + 0.25:
			c.r = c.g + 0.25
	return c

func _key_out(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			var strength := _key_strength(c)
			var alpha := 1.0 - clampf((strength - 0.20) / 0.38, 0.0, 1.0)
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if alpha < 1.0:
				var bg := Color(0, 1, 0) if key_green else Color(1, 0, 1)
				c.r = clampf((c.r - bg.r * (1.0 - alpha)) / alpha, 0.0, 1.0)
				c.g = clampf((c.g - bg.g * (1.0 - alpha)) / alpha, 0.0, 1.0)
				c.b = clampf((c.b - bg.b * (1.0 - alpha)) / alpha, 0.0, 1.0)
			if _key_strength(c) > 0.08:
				c = _suppress_spill(c, 0.06)
			c.a = alpha
			image.set_pixel(x, y, c)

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
				for offset in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
					var nx: int = clampi(x + offset.x, 0, width - 1)
					var ny: int = clampi(y + offset.y, 0, height - 1)
					if source.get_pixel(nx, ny).a < 0.5:
						near_edge = true
						break
			if not near_edge and c.a >= 1.0:
				continue
			c = _suppress_spill(c, 0.03)
			if edge:
				c.a *= 0.6
			image.set_pixel(x, y, c)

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
