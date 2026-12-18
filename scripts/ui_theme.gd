class_name EditorialTheme
extends RefCounted
## Shared archival museum typography, StyleBox builders, and CanvasItem text helpers.

const SERIF_FONT := preload("res://assets/fonts/LibreBaskerville.ttf")
const SERIF_ITALIC_FONT := preload("res://assets/fonts/LibreBaskerville-Italic.ttf")

static func font(italic := false) -> Font:
	var f: Font = SERIF_ITALIC_FONT if italic else SERIF_FONT
	return f if f != null else ThemeDB.fallback_font

static func style_text(control: Control, font_size: int, color: Color, italic := false) -> void:
	control.add_theme_font_override("font", font(italic))
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_color_override("font_color", color)

static func card_style(
	alpha := 0.92,
	border_color := Color("#BEB5A5"),
	bg_rgb := Color(0.965, 0.949, 0.914),
	border_width := 1,
	corner_radius := 3,
	shadow_size := 6,
	shadow_offset := Vector2(0, 2)
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(bg_rgb.r, bg_rgb.g, bg_rgb.b, alpha)
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	if shadow_size > 0:
		style.shadow_color = Color(0.18, 0.16, 0.13, 0.10)
		style.shadow_size = shadow_size
		style.shadow_offset = shadow_offset
	return style

static func style_button(
	btn: Button,
	font_size: int,
	bg_color: Color,
	font_color: Color,
	hover_bg_color: Color,
	hover_font_color: Color,
	border_color := Color.TRANSPARENT,
	hover_border_color := Color.TRANSPARENT,
	corner_radius := 3
) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font(false))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", font_color)
	btn.add_theme_color_override("font_hover_color", hover_font_color)
	btn.add_theme_color_override("font_pressed_color", hover_font_color)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_color
	normal.set_corner_radius_all(corner_radius)
	if border_color.a > 0.0:
		normal.border_color = border_color
		normal.set_border_width_all(1)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg_color
	if hover_border_color.a > 0.0:
		hover.border_color = hover_border_color
		hover.set_border_width_all(1)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)

static func draw_centered_string(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	color: Color,
	font_size := 12,
	baseline_ratio := 0.3,
	italic := false
) -> void:
	var f := font(italic)
	var text_size := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	canvas.draw_string(
		f,
		center + Vector2(-text_size.x * 0.5, text_size.y * baseline_ratio),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)
