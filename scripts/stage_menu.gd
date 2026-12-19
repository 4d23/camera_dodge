class_name StageMenu
extends Control
## World Museum Tour Menu: Option 3 Rotatable 3D Diorama Earth Globe +
## Option 1 Archival Museum Dossier Card + Multi-City Collection Gallery.

const UI_THEME := preload("res://scripts/ui_theme.gd")
const SERIF_FONT := UI_THEME.SERIF_FONT
const SERIF_ITALIC_FONT := UI_THEME.SERIF_ITALIC_FONT
const PLAYER_FRONT_TEXTURE := preload("res://assets/player/player_front.png")
const PLAYER_ARCTIC_FRONT_TEXTURE := preload("res://assets/player/arctic/player_front.png")
const PLAYER_HAWAII_FRONT_TEXTURE := preload("res://assets/player/hawaii/player_front.png")
const STAGE_CATALOG := preload("res://scripts/stage_catalog.gd")
const GLOBE_VIEW_SCRIPT := preload("res://scripts/globe_view.gd")
const MAIN_SCENE_PATH := "res://main.tscn"

static var _texture_cache: Dictionary = {}

var progress: Dictionary = {}
var view_mode := "stages" # "stages" or "gallery"
var selected_index := 0

# Globe + Option 1 dossier card references (also exposes action_buttons/city_tabs for tests).
var globe_view: Control
var mascot_rect: TextureRect
var dossier_card: Panel
var enter_button: Button
var city_tab_buttons: Array[Button] = []
var action_buttons: Array[Button] = []
var stage_buttons_unlocked: Array[bool] = []
var reset_button: Button
var gallery_toggle_button: Button

# Collection Gallery state & controls.
var gallery_filter := "all" # "all", "louvre", "la_modern", "ny_natural_history", "spot"
var gallery_entries_shown: Array[Dictionary] = []
var selected_gallery_index := 0
var gallery_tiles: Array[Panel] = []
var gallery_columns := 5
var filter_buttons: Dictionary = {}
var detail_panel: Panel

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	progress = STAGE_CATALOG.load_progress()
	selected_index = 0
	if STAGE_CATALOG.selected_stage_id != "":
		var prev := STAGE_CATALOG.get_stage(STAGE_CATALOG.selected_stage_id)
		if not prev.is_empty():
			selected_index = int(prev.index)
	_build_menu()
	queue_redraw()

func _viewport_size() -> Vector2:
	var view := get_viewport_rect().size
	return view if view.x > 0.0 else Vector2(1600, 900)

func _draw() -> void:
	var view := _viewport_size()
	draw_rect(Rect2(Vector2.ZERO, view), Color("#EFE9DC"), true)

	# Subtle architectural cartographic grid & faint compass watermark behind the globe.
	var grid_color := Color(0.74, 0.69, 0.60, 0.18)
	var x := 160.0
	while x < view.x:
		draw_line(Vector2(x, 26.0), Vector2(x, view.y - 26.0), grid_color, 1.0)
		x += 160.0
	var y := 150.0
	while y < view.y:
		draw_line(Vector2(26.0, y), Vector2(view.x - 26.0, y), grid_color, 1.0)
		y += 150.0

	if view_mode == "stages":
		var compass_c := Vector2(890.0, 265.0)
		draw_arc(compass_c, 64.0, 0.0, TAU, 48, Color(0.72, 0.66, 0.56, 0.18), 1.0)
		draw_arc(compass_c, 48.0, 0.0, TAU, 48, Color(0.72, 0.66, 0.56, 0.14), 1.0)
		for a_idx in 8:
			var ang := a_idx * PI * 0.25
			draw_line(compass_c + Vector2.from_angle(ang) * 14.0, compass_c + Vector2.from_angle(ang) * 76.0, Color(0.72, 0.66, 0.56, 0.16), 1.0)

	# Double archival exhibition folio frame.
	var outer := Rect2(Vector2(24.0, 22.0), view - Vector2(48.0, 44.0))
	draw_rect(outer, Color(0.965, 0.949, 0.914, 0.50), true)
	draw_rect(outer, Color("#BFA97A"), false, 1.6)
	draw_rect(outer.grow(-6.0), Color("#D2C7B2"), false, 1.0)

static func _cached_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if not _texture_cache.has(path):
		_texture_cache[path] = load(path)
	return _texture_cache[path]

func _style_serif(control: Control, font_size: int, color: Color, italic := false) -> void:
	UI_THEME.style_text(control, font_size, color, italic)

func show_gallery(filter_key := "all") -> void:
	view_mode = "gallery"
	gallery_filter = filter_key
	selected_gallery_index = 0
	progress = STAGE_CATALOG.load_progress()
	_build_menu()
	queue_redraw()

func show_stages() -> void:
	view_mode = "stages"
	progress = STAGE_CATALOG.load_progress()
	_build_menu()
	queue_redraw()

func _build_menu() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	city_tab_buttons.clear()
	action_buttons.clear()
	stage_buttons_unlocked.clear()
	gallery_tiles.clear()
	filter_buttons.clear()
	globe_view = null
	mascot_rect = null
	dossier_card = null
	enter_button = null
	detail_panel = null

	var view := _viewport_size()
	var is_gallery := view_mode == "gallery"

	# Shy visitor character standing on the left with her unfolded world brochure
	# (switches into her furry Arctic snow parka when viewing North Pole!).
	var mascot := TextureRect.new()
	mascot_rect = mascot
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.texture = _current_mascot_texture(is_gallery)
	if is_gallery:
		mascot.position = Vector2(68.0, 44.0)
		mascot.size = Vector2(76.0, 118.0)
	else:
		mascot.position = Vector2(62.0, 560.0)
		mascot.size = Vector2(128.0, 200.0)
	mascot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mascot)

	var total_entries := STAGE_CATALOG.GALLERY_ENTRIES.size()
	var found_total := STAGE_CATALOG.discovered_count("all", progress)
	gallery_toggle_button = Button.new()
	gallery_toggle_button.name = "BackToStagesButton" if is_gallery else "OpenGalleryButton"
	gallery_toggle_button.position = Vector2(view.x - 308.0, 50.0)
	gallery_toggle_button.size = Vector2(246.0, 38.0)
	gallery_toggle_button.focus_mode = Control.FOCUS_NONE
	gallery_toggle_button.text = (
		"← World Globe (Esc)"
		if is_gallery
		else ("Collection Gallery · %d / %d (G)" % [found_total, total_entries])
	)
	gallery_toggle_button.add_theme_font_override("font", SERIF_FONT)
	gallery_toggle_button.add_theme_font_size_override("font_size", 12)
	var toggle_normal := StyleBoxFlat.new()
	toggle_normal.set_corner_radius_all(3)
	if is_gallery:
		toggle_normal.bg_color = Color("#2C3038")
		var toggle_hover := toggle_normal.duplicate() as StyleBoxFlat
		toggle_hover.bg_color = Color("#7E2E3E")
		gallery_toggle_button.add_theme_color_override("font_color", Color("#F8F4EC"))
		gallery_toggle_button.add_theme_color_override("font_hover_color", Color.WHITE)
		gallery_toggle_button.add_theme_stylebox_override("normal", toggle_normal)
		gallery_toggle_button.add_theme_stylebox_override("hover", toggle_hover)
		gallery_toggle_button.add_theme_stylebox_override("pressed", toggle_hover)
		gallery_toggle_button.pressed.connect(show_stages)
	else:
		toggle_normal.bg_color = Color("#FAF6EE")
		toggle_normal.border_color = Color("#8C3647")
		toggle_normal.set_border_width_all(1)
		var toggle_hover := toggle_normal.duplicate() as StyleBoxFlat
		toggle_hover.bg_color = Color("#7E2E3E")
		gallery_toggle_button.add_theme_color_override("font_color", Color("#7E2E3E"))
		gallery_toggle_button.add_theme_color_override("font_hover_color", Color("#FAF6EE"))
		gallery_toggle_button.add_theme_color_override("font_pressed_color", Color("#FAF6EE"))
		gallery_toggle_button.add_theme_stylebox_override("normal", toggle_normal)
		gallery_toggle_button.add_theme_stylebox_override("hover", toggle_hover)
		gallery_toggle_button.add_theme_stylebox_override("pressed", toggle_hover)
		gallery_toggle_button.pressed.connect(func(): show_gallery("all"))
	add_child(gallery_toggle_button)

	var kicker := Label.new()
	kicker.text = (
		"WORLD EXHIBITION TOUR  ·  VISITOR’S ARCHIVE"
		if is_gallery
		else "WORLD EXHIBITION TOUR  ·  SELECT DESTINATION"
	)
	kicker.position = Vector2(0.0, 44.0)
	kicker.size = Vector2(view.x, 22.0)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif(kicker, 12, Color("#8B7243"))
	add_child(kicker)

	var heading := Label.new()
	heading.text = "Collection Gallery" if is_gallery else "Camera Dodging"
	heading.position = Vector2(0.0, 66.0)
	heading.size = Vector2(view.x, 52.0)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif(heading, 36 if is_gallery else 38, Color("#22252D"))
	add_child(heading)

	var subtitle := Label.new()
	if is_gallery:
		var art_found := STAGE_CATALOG.discovered_count("artwork", progress)
		var art_total := STAGE_CATALOG.gallery_entries("artwork").size()
		var spots_found := STAGE_CATALOG.discovered_count("spot", progress)
		var spots_total := STAGE_CATALOG.gallery_entries("spot").size()
		subtitle.text = "Recorded %d of %d entries   ·   %d / %d Exhibits   ·   %d / %d Museum Spots" % [
			found_total,
			total_entries,
			art_found,
			art_total,
			spots_found,
			spots_total,
		]
	else:
		subtitle.text = "Spin the globe and choose a museum — admire the exhibits, stay out of every tourist’s frame."
	subtitle.position = Vector2(0.0, 122.0)
	subtitle.size = Vector2(view.x, 24.0)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif(subtitle, 14, Color("#5A5347"), true)
	add_child(subtitle)

	var rule := ColorRect.new()
	rule.color = Color("#C9B68E")
	rule.position = Vector2((view.x - 180.0) * 0.5, 154.0)
	rule.size = Vector2(180.0, 1.5)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)

	if is_gallery:
		_build_gallery_view(view)
	else:
		_build_globe_and_dossier_view(view)

	var footer := Label.new()
	footer.text = (
		"Click or Arrow Keys / WASD: Inspect Entry   ·   Tab: Filter Museum   ·   Esc / G: Back to Globe"
		if is_gallery
		else "Drag Globe or ← / →: Rotate & Select City   ·   Enter: Visit Museum   ·   G: Collection Gallery"
	)
	footer.position = Vector2(64.0, view.y - 66.0)
	footer.size = Vector2(view.x - 280.0, 26.0)
	_style_serif(footer, 12, Color("#5E574B"))
	add_child(footer)

	reset_button = Button.new()
	reset_button.name = "ResetProgressButton"
	reset_button.text = "Reset Progress"
	reset_button.position = Vector2(view.x - 204.0, view.y - 71.0)
	reset_button.size = Vector2(142.0, 32.0)
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.add_theme_font_override("font", SERIF_FONT)
	reset_button.add_theme_font_size_override("font_size", 11)
	reset_button.add_theme_color_override("font_color", Color("#5B5347"))
	reset_button.add_theme_color_override("font_hover_color", Color("#7D2638"))
	var reset_normal := StyleBoxFlat.new()
	reset_normal.bg_color = Color(0.96, 0.94, 0.90, 0.85)
	reset_normal.border_color = Color("#C4BAA9")
	reset_normal.set_border_width_all(1)
	reset_normal.set_corner_radius_all(3)
	var reset_hover := reset_normal.duplicate() as StyleBoxFlat
	reset_hover.border_color = Color("#8C3B4A")
	reset_button.add_theme_stylebox_override("normal", reset_normal)
	reset_button.add_theme_stylebox_override("hover", reset_hover)
	reset_button.add_theme_stylebox_override("pressed", reset_hover)
	reset_button.pressed.connect(_on_reset_pressed)
	add_child(reset_button)

func _build_globe_and_dossier_view(_view: Vector2) -> void:
	var count := STAGE_CATALOG.stage_count()
	var stages_arr: Array = []
	var completed_arr: Array[bool] = []
	var records: Dictionary = progress.get("records", {})
	for i in count:
		var st := STAGE_CATALOG.get_stage_by_index(i)
		stages_arr.append(st)
		var unl := STAGE_CATALOG.is_stage_unlocked(i, progress)
		stage_buttons_unlocked.append(unl)
		var rec: Dictionary = records.get(st.id, {}) if records.get(st.id) is Dictionary else {}
		completed_arr.append(bool(rec.get("completed", false)))

	# Option 3 Hero: Interactive 3D Diorama Earth Globe on the left/center.
	globe_view = GLOBE_VIEW_SCRIPT.new()
	globe_view.name = "GlobeView"
	globe_view.position = Vector2(215.0, 152.0)
	globe_view.size = Vector2(610.0, 552.0)
	add_child(globe_view)
	globe_view.configure(stages_arr, stage_buttons_unlocked, completed_arr, selected_index)
	globe_view.pin_selected.connect(func(idx: int): select_destination(idx))
	globe_view.pin_activated.connect(func(idx: int): start_stage(idx))

	var drag_hint := Label.new()
	drag_hint.text = "Drag globe to spin   ·   Click a pin or city tab below"
	drag_hint.position = Vector2(215.0, 720.0)
	drag_hint.size = Vector2(610.0, 22.0)
	drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_serif(drag_hint, 12, Color("#686052"), true)
	add_child(drag_hint)

	# Quick-jump city pills below the 3D globe ("I · Paris" .. "V · Hawaii").
	var tab_row := HBoxContainer.new()
	tab_row.position = Vector2(175.0, 746.0)
	tab_row.size = Vector2(690.0, 36.0)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 8)
	add_child(tab_row)

	var numerals := ["I", "II", "III", "IV", "V"]
	for i in count:
		var st := STAGE_CATALOG.get_stage_by_index(i)
		var unlocked := stage_buttons_unlocked[i]
		var completed := completed_arr[i]
		var tab := Button.new()
		tab.name = "CityTab_%d" % i
		tab.custom_minimum_size = Vector2(124.0, 34.0)
		tab.focus_mode = Control.FOCUS_NONE
		var num_str: String = numerals[i] if i < numerals.size() else str(i + 1)
		var suffix := " ✓" if completed else ("" if unlocked else " (Locked)")
		tab.text = "%s · %s%s" % [num_str, st.city, suffix]
		tab.add_theme_font_override("font", SERIF_FONT)
		tab.add_theme_font_size_override("font_size", 11)
		tab.pressed.connect(func(): select_destination(i))
		tab_row.add_child(tab)
		city_tab_buttons.append(tab)
		action_buttons.append(tab)

	# Option 1 Right Panel: Framed Archival Museum Catalogue Dossier Card.
	dossier_card = Panel.new()
	dossier_card.name = "MuseumDossierCard"
	dossier_card.position = Vector2(1018.0, 174.0)
	dossier_card.size = Vector2(490.0, 608.0)
	add_child(dossier_card)

	_refresh_destination_ui()

func select_destination(index: int) -> void:
	if index < 0 or index >= STAGE_CATALOG.stage_count():
		return
	selected_index = index
	if globe_view != null:
		globe_view.focus_stage(index, false)
	_refresh_destination_ui()

func _refresh_destination_ui() -> void:
	for i in city_tab_buttons.size():
		var tab := city_tab_buttons[i]
		var active := i == selected_index
		var unlocked := stage_buttons_unlocked[i]
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(3)
		if active:
			st.bg_color = Color("#FAF6EE")
			st.border_color = Color("#8C3647")
			st.set_border_width_all(2)
			tab.add_theme_color_override("font_color", Color("#7F2337"))
		elif unlocked:
			st.bg_color = Color("#F5EFE3")
			st.border_color = Color("#C6BDAE")
			st.set_border_width_all(1)
			tab.add_theme_color_override("font_color", Color("#2D3038"))
		else:
			st.bg_color = Color("#EAE4D7")
			st.border_color = Color("#D0C8B8")
			st.set_border_width_all(1)
			tab.add_theme_color_override("font_color", Color("#857D70"))
		tab.add_theme_stylebox_override("normal", st)
		tab.add_theme_stylebox_override("hover", st)
		tab.add_theme_stylebox_override("pressed", st)

	if mascot_rect != null:
		mascot_rect.texture = _current_mascot_texture(false)
	_populate_dossier_card()

func _current_mascot_texture(is_gallery: bool) -> Texture2D:
	if is_gallery:
		if gallery_filter == "north_pole":
			return PLAYER_ARCTIC_FRONT_TEXTURE
		if gallery_filter == "hawaii_rainforest":
			return PLAYER_HAWAII_FRONT_TEXTURE
		return PLAYER_FRONT_TEXTURE
	var st := STAGE_CATALOG.get_stage_by_index(selected_index)
	var outfit := String(st.get("player_outfit", ""))
	if outfit == "arctic":
		return PLAYER_ARCTIC_FRONT_TEXTURE
	if outfit == "hawaii":
		return PLAYER_HAWAII_FRONT_TEXTURE
	return PLAYER_FRONT_TEXTURE

func _populate_dossier_card() -> void:
	if dossier_card == null:
		return
	for child in dossier_card.get_children():
		dossier_card.remove_child(child)
		child.queue_free()

	var stage := STAGE_CATALOG.get_stage_by_index(selected_index)
	var unlocked := stage_buttons_unlocked[selected_index]
	var records: Dictionary = progress.get("records", {})
	var record: Dictionary = records.get(stage.id, {}) if records.get(stage.id) is Dictionary else {}
	var completed := bool(record.get("completed", false))

	var card_style := StyleBoxFlat.new()
	card_style.set_corner_radius_all(5)
	if unlocked:
		card_style.bg_color = Color("#FFFDF8")
		card_style.border_color = Color("#8C3647")
		card_style.set_border_width_all(2)
		card_style.shadow_color = Color(0.22, 0.16, 0.14, 0.14)
		card_style.shadow_size = 14
		card_style.shadow_offset = Vector2(0, 4)
	else:
		card_style.bg_color = Color("#F3EDE1")
		card_style.border_color = Color("#C8BFAF")
		card_style.set_border_width_all(1)
		card_style.shadow_color = Color(0.18, 0.16, 0.13, 0.08)
		card_style.shadow_size = 8
		card_style.shadow_offset = Vector2(0, 2)
	dossier_card.add_theme_stylebox_override("panel", card_style)

	var w := dossier_card.size.x

	var header_left := Label.new()
	header_left.text = "%s  ·  %s" % [stage.numeral, String(stage.city).to_upper()]
	header_left.position = Vector2(28.0, 20.0)
	header_left.size = Vector2(w - 170.0, 22.0)
	_style_serif(header_left, 13, Color("#2A2D35") if unlocked else Color("#787064"))
	dossier_card.add_child(header_left)

	var badge := Label.new()
	badge.position = Vector2(w - 148.0, 20.0)
	badge.size = Vector2(120.0, 22.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if completed:
		badge.text = "✓ VISITED"
		_style_serif(badge, 11, Color("#3E6B56"))
	elif unlocked:
		badge.text = "OPEN"
		_style_serif(badge, 11, Color("#8C3647"))
	else:
		badge.text = "LOCKED"
		_style_serif(badge, 11, Color("#857D70"))
	dossier_card.add_child(badge)

	var coords := Label.new()
	coords.text = String(stage.get("coords_label", ""))
	coords.position = Vector2(28.0, 43.0)
	coords.size = Vector2(w - 56.0, 18.0)
	_style_serif(coords, 10, Color("#8A7243"))
	dossier_card.add_child(coords)

	var top_rule := ColorRect.new()
	top_rule.color = Color("#E2DACB")
	top_rule.position = Vector2(28.0, 68.0)
	top_rule.size = Vector2(w - 56.0, 1.0)
	dossier_card.add_child(top_rule)

	# Warm linen gallery recess with gilt-framed museum exhibit hall preview.
	var recess := Panel.new()
	recess.position = Vector2(28.0, 80.0)
	recess.size = Vector2(w - 56.0, 212.0)
	var recess_style := StyleBoxFlat.new()
	recess_style.bg_color = Color("#EDE6D7") if unlocked else Color("#E4DED1")
	recess_style.border_color = Color("#D4CCB9")
	recess_style.set_border_width_all(1)
	recess_style.set_corner_radius_all(3)
	recess.add_theme_stylebox_override("panel", recess_style)
	dossier_card.add_child(recess)

	var frame_outer := ColorRect.new()
	frame_outer.color = Color("#5A4730")
	frame_outer.size = Vector2(236.0, 182.0)
	frame_outer.position = (recess.size - frame_outer.size) * 0.5
	recess.add_child(frame_outer)

	var frame_gold := ColorRect.new()
	frame_gold.color = Color("#C2A262") if unlocked else Color("#A7997D")
	frame_gold.position = Vector2(2.5, 2.5)
	frame_gold.size = frame_outer.size - Vector2(5.0, 5.0)
	frame_outer.add_child(frame_gold)

	var frame_mat := ColorRect.new()
	frame_mat.color = Color("#F5EFE4")
	frame_mat.position = Vector2(8.0, 8.0)
	frame_mat.size = frame_outer.size - Vector2(16.0, 16.0)
	frame_outer.add_child(frame_mat)

	var art_rect := TextureRect.new()
	art_rect.name = "ArtworkPreview"
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_rect.clip_contents = true
	art_rect.texture = _cached_texture(String(stage.artwork_path))
	art_rect.position = Vector2(12.0, 12.0)
	art_rect.size = frame_outer.size - Vector2(24.0, 24.0)
	art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame_outer.add_child(art_rect)

	if not unlocked:
		var veil := ColorRect.new()
		veil.color = Color(0.91, 0.88, 0.82, 0.68)
		veil.size = recess.size
		recess.add_child(veil)

		var seal := Panel.new()
		seal.size = Vector2(154.0, 32.0)
		seal.position = (recess.size - seal.size) * 0.5
		var seal_style := StyleBoxFlat.new()
		seal_style.bg_color = Color(0.97, 0.95, 0.91, 0.95)
		seal_style.border_color = Color("#ACA292")
		seal_style.set_border_width_all(1)
		seal_style.set_corner_radius_all(3)
		seal.add_theme_stylebox_override("panel", seal_style)
		recess.add_child(seal)

		var seal_lbl := Label.new()
		seal_lbl.text = "DESTINATION LOCKED"
		seal_lbl.size = seal.size
		seal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_serif(seal_lbl, 10, Color("#6C6458"))
		seal.add_child(seal_lbl)

	var title_lbl := Label.new()
	title_lbl.name = "DossierTitle"
	title_lbl.text = String(stage.title)
	title_lbl.position = Vector2(28.0, 306.0)
	title_lbl.size = Vector2(w - 56.0, 32.0)
	_style_serif(title_lbl, 23, Color("#22252D") if unlocked else Color("#6E685E"))
	dossier_card.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = String(stage.subtitle)
	sub_lbl.position = Vector2(28.0, 339.0)
	sub_lbl.size = Vector2(w - 56.0, 22.0)
	_style_serif(sub_lbl, 13, Color("#675F52"), true)
	dossier_card.add_child(sub_lbl)

	var desc := Label.new()
	desc.name = "StageDescription"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.position = Vector2(28.0, 369.0)
	desc.size = Vector2(w - 56.0, 46.0)
	desc.text = String(stage.description)
	_style_serif(desc, 11, Color("#423D36") if unlocked else Color("#7B7468"))
	dossier_card.add_child(desc)

	var spec_box := Panel.new()
	spec_box.position = Vector2(28.0, 422.0)
	spec_box.size = Vector2(w - 56.0, 62.0)
	var spec_style := StyleBoxFlat.new()
	spec_style.bg_color = Color("#F2ECE0") if unlocked else Color("#E7E1D4")
	spec_style.border_color = Color("#DCD4C4")
	spec_style.set_border_width_all(1)
	spec_style.set_corner_radius_all(3)
	spec_box.add_theme_stylebox_override("panel", spec_style)
	dossier_card.add_child(spec_box)

	_add_spec_row(spec_box, 10.0, "Exhibits", String(stage.galleries_label), unlocked)
	_add_spec_row(spec_box, 34.0, "Crowd", String(stage.crowd_label), unlocked)

	var record_lbl := Label.new()
	record_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_lbl.position = Vector2(28.0, 494.0)
	record_lbl.size = Vector2(w - 56.0, 32.0)
	if completed:
		var best_art := int(record.get("best_art", 0))
		var art_total := int(record.get("art_total", 6))
		var min_exp := int(record.get("min_exposures", 0))
		var lens_note := "Untouched (0 photos)" if min_exp == 0 else ("%d photo%s" % [min_exp, "" if min_exp == 1 else "s"])
		record_lbl.text = "Best visit: %d / %d exhibits  ·  %s" % [best_art, art_total, lens_note]
		_style_serif(record_lbl, 11, Color("#3E6B56") if min_exp == 0 else Color("#5A5347"))
	elif unlocked:
		record_lbl.text = "Awaiting your first visit"
		_style_serif(record_lbl, 11, Color("#736B5E"), true)
	else:
		var prev_stage := STAGE_CATALOG.get_stage_by_index(selected_index - 1)
		record_lbl.text = "Complete %s (%s) to unlock this flight" % [
			prev_stage.get("city", "previous destination"),
			prev_stage.get("title", ""),
		]
		_style_serif(record_lbl, 11, Color("#7D4450"), true)
	dossier_card.add_child(record_lbl)

	enter_button = Button.new()
	enter_button.name = "EnterMuseumButton"
	enter_button.position = Vector2(28.0, 536.0)
	enter_button.size = Vector2(w - 56.0, 48.0)
	enter_button.focus_mode = Control.FOCUS_NONE
	enter_button.disabled = not unlocked
	enter_button.text = ("Enter Museum →" if not completed else "Revisit Museum →") if unlocked else "Destination Locked"
	enter_button.add_theme_font_override("font", SERIF_FONT)
	enter_button.add_theme_font_size_override("font_size", 14)
	var btn_style := StyleBoxFlat.new()
	btn_style.set_corner_radius_all(4)
	if unlocked:
		btn_style.bg_color = Color("#7E2E3E")
		var hover_style := btn_style.duplicate() as StyleBoxFlat
		hover_style.bg_color = Color("#94374A")
		enter_button.add_theme_color_override("font_color", Color("#F8F4EC"))
		enter_button.add_theme_color_override("font_hover_color", Color.WHITE)
		enter_button.add_theme_color_override("font_pressed_color", Color.WHITE)
		enter_button.add_theme_stylebox_override("normal", btn_style)
		enter_button.add_theme_stylebox_override("hover", hover_style)
		enter_button.add_theme_stylebox_override("pressed", hover_style)
	else:
		btn_style.bg_color = Color("#DFD8CA")
		btn_style.border_color = Color("#C9C0B0")
		btn_style.set_border_width_all(1)
		enter_button.add_theme_color_override("font_disabled_color", Color("#877F72"))
		enter_button.add_theme_stylebox_override("disabled", btn_style)
	enter_button.pressed.connect(func(): start_stage(selected_index))
	dossier_card.add_child(enter_button)

func _build_gallery_view(_view: Vector2) -> void:
	gallery_entries_shown = STAGE_CATALOG.gallery_entries(gallery_filter)
	if selected_gallery_index >= gallery_entries_shown.size():
		selected_gallery_index = 0

	var filters := [
		["all", "All (%d / %d)" % [STAGE_CATALOG.discovered_count("all", progress), STAGE_CATALOG.GALLERY_ENTRIES.size()]],
		["louvre", "Paris (%d / 10)" % STAGE_CATALOG.discovered_count("louvre", progress)],
		["la_modern", "LA (%d / 6)" % STAGE_CATALOG.discovered_count("la_modern", progress)],
		["ny_natural_history", "NY (%d / 6)" % STAGE_CATALOG.discovered_count("ny_natural_history", progress)],
		["north_pole", "Arctic (%d / 6)" % STAGE_CATALOG.discovered_count("north_pole", progress)],
		["hawaii_rainforest", "Hawaii (%d / 6)" % STAGE_CATALOG.discovered_count("hawaii_rainforest", progress)],
		["spot", "Spots (%d / 5)" % STAGE_CATALOG.discovered_count("spot", progress)],
	]
	var filter_x := 64.0
	for item in filters:
		var f_key: String = item[0]
		var f_label: String = item[1]
		var f_btn := Button.new()
		f_btn.name = "FilterButton_%s" % f_key
		f_btn.text = f_label
		f_btn.position = Vector2(filter_x, 172.0)
		f_btn.size = Vector2(127.0, 30.0)
		f_btn.focus_mode = Control.FOCUS_NONE
		f_btn.add_theme_font_override("font", SERIF_FONT)
		f_btn.add_theme_font_size_override("font_size", 11)
		var active := gallery_filter == f_key
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(3)
		if active:
			st.bg_color = Color("#7E2E3E")
			f_btn.add_theme_color_override("font_color", Color("#FAF6EE"))
			f_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		else:
			st.bg_color = Color("#F5EFE3")
			st.border_color = Color("#C4BAA8")
			st.set_border_width_all(1)
			f_btn.add_theme_color_override("font_color", Color("#4B443B"))
			f_btn.add_theme_color_override("font_hover_color", Color("#7E2E3E"))
		f_btn.add_theme_stylebox_override("normal", st)
		f_btn.add_theme_stylebox_override("hover", st)
		f_btn.add_theme_stylebox_override("pressed", st)
		f_btn.pressed.connect(func(): set_gallery_filter(f_key))
		add_child(f_btn)
		filter_buttons[f_key] = f_btn
		filter_x += 133.5

	var compact := gallery_entries_shown.size() > 15
	var ultra_compact := gallery_entries_shown.size() > 30
	gallery_columns = 7 if ultra_compact else (6 if compact else 5)
	var grid_x := 64.0
	var grid_y := 214.0
	var tile_w := 125.0 if ultra_compact else (145.0 if compact else 174.0)
	var tile_h := 88.0 if ultra_compact else (106.0 if compact else 178.0)
	var gap_x := 7.5 if ultra_compact else (10.0 if compact else 12.5)
	var gap_y := 7.0 if ultra_compact else (9.0 if compact else 14.0)

	for i in gallery_entries_shown.size():
		var col := i % gallery_columns
		var row := i / gallery_columns
		var entry := gallery_entries_shown[i]
		var discovered := STAGE_CATALOG.is_discovered(String(entry.id), progress)
		var tile_rect := Rect2(
			Vector2(grid_x + col * (tile_w + gap_x), grid_y + row * (tile_h + gap_y)),
			Vector2(tile_w, tile_h)
		)
		var tile := _build_gallery_tile(entry, i, discovered, tile_rect, compact)
		add_child(tile)

	detail_panel = Panel.new()
	detail_panel.name = "GalleryDetailPanel"
	detail_panel.position = Vector2(1012.0, 172.0)
	detail_panel.size = Vector2(524.0, 608.0)
	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color("#FCF9F2")
	detail_style.border_color = Color("#BFA97A")
	detail_style.set_border_width_all(1)
	detail_style.set_corner_radius_all(4)
	detail_style.shadow_color = Color(0.18, 0.16, 0.13, 0.10)
	detail_style.shadow_size = 10
	detail_style.shadow_offset = Vector2(0, 3)
	detail_panel.add_theme_stylebox_override("panel", detail_style)
	add_child(detail_panel)

	_update_gallery_selection()

func set_gallery_filter(filter_key: String) -> void:
	gallery_filter = filter_key
	selected_gallery_index = 0
	_build_menu()

func select_gallery_entry(index: int) -> void:
	if index < 0 or index >= gallery_entries_shown.size():
		return
	selected_gallery_index = index
	_update_gallery_selection()

func _build_gallery_tile(entry: Dictionary, index: int, discovered: bool, rect: Rect2, compact: bool) -> Panel:
	var tile := Panel.new()
	tile.name = "GalleryTile_%d" % index
	tile.position = rect.position
	tile.size = rect.size
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	gallery_tiles.append(tile)

	tile.mouse_entered.connect(func(): select_gallery_entry(index))
	tile.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			select_gallery_entry(index)
	)

	var w := rect.size.x
	var ultra := rect.size.y < 95.0
	var recess_h := 52.0 if ultra else (66.0 if compact else 110.0)
	var recess := Panel.new()
	recess.position = Vector2(8.0 if compact else 12.0, 6.0 if compact else 10.0)
	recess.size = Vector2(w - (16.0 if compact else 24.0), recess_h)
	recess.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_style := StyleBoxFlat.new()
	r_style.bg_color = Color("#EDE6D7") if discovered else Color("#E4DED1")
	r_style.border_color = Color("#D4CCB9")
	r_style.set_border_width_all(1)
	r_style.set_corner_radius_all(2)
	recess.add_theme_stylebox_override("panel", r_style)
	tile.add_child(recess)

	if discovered:
		if bool(entry.get("is_prop", false)):
			var prop_tex := TextureRect.new()
			prop_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			prop_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			prop_tex.clip_contents = true
			prop_tex.texture = _cached_texture(String(entry.texture_path))
			prop_tex.position = Vector2(10.0, 6.0)
			prop_tex.size = recess.size - Vector2(20.0, 12.0)
			prop_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			prop_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			recess.add_child(prop_tex)
		else:
			var fw := 40.0 if ultra else (50.0 if compact else 78.0)
			var fh := 44.0 if ultra else (56.0 if compact else 92.0)
			var f_outer := ColorRect.new()
			f_outer.color = Color("#5A4730")
			f_outer.size = Vector2(fw, fh)
			f_outer.position = (recess.size - f_outer.size) * 0.5
			f_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			recess.add_child(f_outer)

			var f_gold := ColorRect.new()
			f_gold.color = Color("#BEA061")
			f_gold.position = Vector2(1.5, 1.5)
			f_gold.size = f_outer.size - Vector2(3.0, 3.0)
			f_gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f_outer.add_child(f_gold)

			var pad := 4.5 if compact else 7.0
			var art_tex := TextureRect.new()
			art_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art_tex.clip_contents = true
			art_tex.texture = _cached_texture(String(entry.texture_path))
			art_tex.position = Vector2(pad, pad)
			art_tex.size = f_outer.size - Vector2(pad * 2.0, pad * 2.0)
			art_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			art_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f_outer.add_child(art_tex)

		var check_badge := Label.new()
		check_badge.text = "✓"
		check_badge.position = Vector2(recess.size.x - 16.0, 2.0)
		check_badge.size = Vector2(14.0, 16.0)
		_style_serif(check_badge, 10 if compact else 12, Color("#3E6B56"))
		recess.add_child(check_badge)
	else:
		var q_mark := Label.new()
		q_mark.text = "?"
		q_mark.size = recess.size
		q_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_serif(q_mark, 16 if compact else 20, Color("#968D7E"))
		recess.add_child(q_mark)

	if not compact:
		var loc_lbl := Label.new()
		loc_lbl.clip_text = true
		loc_lbl.position = Vector2(12.0, 125.0)
		loc_lbl.size = Vector2(w - 24.0, 16.0)
		loc_lbl.text = String(entry.location)
		_style_serif(loc_lbl, 9, Color("#7A7163"))
		tile.add_child(loc_lbl)

	var title_lbl := Label.new()
	title_lbl.name = "TileTitle"
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.clip_text = true
	title_lbl.position = Vector2(8.0 if compact else 12.0, 60.0 if ultra else (74.0 if compact else 141.0))
	title_lbl.size = Vector2(w - (16.0 if compact else 24.0), 25.0 if ultra else (28.0 if compact else 32.0))
	if discovered:
		title_lbl.text = String(entry.title)
		_style_serif(title_lbl, 9 if compact else 11, Color("#23262E"))
	else:
		title_lbl.text = "Unvisited Exhibit" if entry.kind == "artwork" else "Unvisited Spot"
		_style_serif(title_lbl, 9 if compact else 10, Color("#857D70"), true)
	tile.add_child(title_lbl)

	return tile

func _update_gallery_selection() -> void:
	for i in gallery_tiles.size():
		var tile := gallery_tiles[i]
		var entry := gallery_entries_shown[i]
		var discovered := STAGE_CATALOG.is_discovered(String(entry.id), progress)
		var focused := i == selected_gallery_index
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(3)
		if focused:
			st.bg_color = Color("#FFFDF9")
			st.border_color = Color("#8C3647")
			st.set_border_width_all(2)
			st.shadow_color = Color(0.22, 0.16, 0.14, 0.12)
			st.shadow_size = 8
			st.shadow_offset = Vector2(0, 2)
		elif discovered:
			st.bg_color = Color(0.98, 0.968, 0.94, 0.95)
			st.border_color = Color("#C8BFAF")
			st.set_border_width_all(1)
		else:
			st.bg_color = Color(0.93, 0.91, 0.87, 0.88)
			st.border_color = Color("#D0C8B8")
			st.set_border_width_all(1)
		tile.add_theme_stylebox_override("panel", st)

	_populate_detail_panel()

func _populate_detail_panel() -> void:
	if detail_panel == null:
		return
	for child in detail_panel.get_children():
		detail_panel.remove_child(child)
		child.queue_free()
	if gallery_entries_shown.is_empty():
		return

	var entry := gallery_entries_shown[selected_gallery_index]
	var discovered := STAGE_CATALOG.is_discovered(String(entry.id), progress)
	var w := detail_panel.size.x

	var kind_tag := "EXHIBIT" if entry.kind == "artwork" else "MUSEUM SPOT"
	var kicker := Label.new()
	kicker.position = Vector2(28.0, 20.0)
	kicker.size = Vector2(w - 56.0, 20.0)
	kicker.text = "%s   ·   %s" % [kind_tag, String(entry.location).to_upper()]
	_style_serif(kicker, 10, Color("#8A7243"))
	detail_panel.add_child(kicker)

	var stage_box := Panel.new()
	stage_box.position = Vector2(28.0, 46.0)
	stage_box.size = Vector2(w - 56.0, 286.0)
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color("#ECE5D6") if discovered else Color("#E5DFD2")
	sb_style.border_color = Color("#D3CBB9")
	sb_style.set_border_width_all(1)
	sb_style.set_corner_radius_all(3)
	stage_box.add_theme_stylebox_override("panel", sb_style)
	detail_panel.add_child(stage_box)

	if discovered:
		if bool(entry.get("is_prop", false)):
			var prop_img := TextureRect.new()
			prop_img.name = "DetailTexture"
			prop_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			prop_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			prop_img.clip_contents = true
			prop_img.texture = _cached_texture(String(entry.texture_path))
			prop_img.position = Vector2(64.0, 32.0)
			prop_img.size = stage_box.size - Vector2(128.0, 64.0)
			prop_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			stage_box.add_child(prop_img)
		else:
			var loaded_tex: Texture2D = _cached_texture(String(entry.texture_path))
			var tex_aspect := 0.85
			if loaded_tex != null and loaded_tex.get_height() > 0:
				tex_aspect = clampf(float(loaded_tex.get_width()) / float(loaded_tex.get_height()), 0.62, 1.55)
			var max_art_w := 310.0
			var max_art_h := 214.0
			var art_w := max_art_h * tex_aspect
			var art_h := max_art_h
			if art_w > max_art_w:
				art_w = max_art_w
				art_h = art_w / tex_aspect

			var big_outer := ColorRect.new()
			big_outer.color = Color("#5A4730")
			big_outer.size = Vector2(art_w + 36.0, art_h + 36.0)
			big_outer.position = (stage_box.size - big_outer.size) * 0.5
			stage_box.add_child(big_outer)

			var big_gold := ColorRect.new()
			big_gold.color = Color("#C2A262")
			big_gold.position = Vector2(3.0, 3.0)
			big_gold.size = big_outer.size - Vector2(6.0, 6.0)
			big_outer.add_child(big_gold)

			var big_mat := ColorRect.new()
			big_mat.color = Color("#F5EFE4")
			big_mat.position = Vector2(10.0, 10.0)
			big_mat.size = big_outer.size - Vector2(20.0, 20.0)
			big_outer.add_child(big_mat)

			var dark_well := ColorRect.new()
			dark_well.color = Color("#211E1B")
			dark_well.position = Vector2(16.0, 16.0)
			dark_well.size = big_outer.size - Vector2(32.0, 32.0)
			big_outer.add_child(dark_well)

			var art_img := TextureRect.new()
			art_img.name = "DetailTexture"
			art_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art_img.clip_contents = true
			art_img.texture = loaded_tex
			art_img.position = Vector2(2.0, 2.0)
			art_img.size = dark_well.size - Vector2(4.0, 4.0)
			art_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			dark_well.add_child(art_img)
	else:
		var seal_card := Panel.new()
		seal_card.size = Vector2(240.0, 74.0)
		seal_card.position = (stage_box.size - seal_card.size) * 0.5
		var sc_style := StyleBoxFlat.new()
		sc_style.bg_color = Color(0.965, 0.949, 0.914, 0.94)
		sc_style.border_color = Color("#BEB5A4")
		sc_style.set_border_width_all(1)
		sc_style.set_corner_radius_all(3)
		seal_card.add_theme_stylebox_override("panel", sc_style)
		stage_box.add_child(seal_card)

		var seal_title := Label.new()
		seal_title.text = "NOT YET VISITED"
		seal_title.position = Vector2(0.0, 16.0)
		seal_title.size = Vector2(seal_card.size.x, 22.0)
		seal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_serif(seal_title, 12, Color("#6D6558"))
		seal_card.add_child(seal_title)

		var seal_sub := Label.new()
		seal_sub.text = "Discover in the museum to unveil"
		seal_sub.position = Vector2(0.0, 40.0)
		seal_sub.size = Vector2(seal_card.size.x, 20.0)
		seal_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_serif(seal_sub, 11, Color("#887F71"), true)
		seal_card.add_child(seal_sub)

	var detail_title := Label.new()
	detail_title.name = "DetailTitle"
	detail_title.clip_text = true
	detail_title.position = Vector2(28.0, 348.0)
	detail_title.size = Vector2(w - 56.0, 34.0)
	if discovered:
		detail_title.text = String(entry.title)
		_style_serif(detail_title, 22, Color("#22252D"))
	else:
		detail_title.text = "Undiscovered Exhibit" if entry.kind == "artwork" else "Undiscovered Museum Spot"
		_style_serif(detail_title, 21, Color("#6D665B"))
	detail_panel.add_child(detail_title)

	var attr_lbl := Label.new()
	attr_lbl.clip_text = true
	attr_lbl.position = Vector2(28.0, 384.0)
	attr_lbl.size = Vector2(w - 56.0, 22.0)
	attr_lbl.text = String(entry.attribution) if discovered else ("Location:  " + String(entry.location))
	_style_serif(attr_lbl, 13, Color("#665E51"), true)
	detail_panel.add_child(attr_lbl)

	var rule := ColorRect.new()
	rule.color = Color("#DFD8C8")
	rule.position = Vector2(28.0, 416.0)
	rule.size = Vector2(w - 56.0, 1.0)
	detail_panel.add_child(rule)

	var note_lbl := Label.new()
	note_lbl.name = "DetailNote"
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_lbl.position = Vector2(28.0, 430.0)
	note_lbl.size = Vector2(w - 56.0, 122.0)
	if discovered:
		note_lbl.text = String(entry.note)
		_style_serif(note_lbl, 12, Color("#3B362F"))
	else:
		note_lbl.text = "How to record this entry:\n" + String(entry.hint)
		_style_serif(note_lbl, 12, Color("#6E6356"), true)
	detail_panel.add_child(note_lbl)

	var stamp := Label.new()
	stamp.position = Vector2(28.0, 564.0)
	stamp.size = Vector2(w - 56.0, 22.0)
	if discovered:
		stamp.text = "✓ Recorded in your World Tour visitor’s archive"
		_style_serif(stamp, 11, Color("#3E6B56"))
	else:
		stamp.text = "○ Pending discovery during a museum visit"
		_style_serif(stamp, 11, Color("#877F72"), true)
	detail_panel.add_child(stamp)

func _add_spec_row(parent: Control, y_pos: float, key_text: String, val_text: String, unlocked: bool) -> void:
	var k := Label.new()
	k.text = key_text
	k.position = Vector2(12.0, y_pos)
	k.size = Vector2(72.0, 20.0)
	_style_serif(k, 11, Color("#726A5D") if unlocked else Color("#8B8377"))
	parent.add_child(k)

	var v := Label.new()
	v.text = val_text
	v.position = Vector2(86.0, y_pos)
	v.size = Vector2(parent.size.x - 98.0, 20.0)
	v.clip_text = true
	v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_serif(v, 11, Color("#2C2F37") if unlocked else Color("#7B7469"))
	parent.add_child(v)

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).keycode
	if view_mode == "gallery":
		if key in [KEY_ESCAPE, KEY_G]:
			show_stages()
		elif key == KEY_TAB:
			var order := ["all", "louvre", "la_modern", "ny_natural_history", "north_pole", "hawaii_rainforest", "spot"]
			var next_f: String = order[(order.find(gallery_filter) + 1) % order.size()]
			set_gallery_filter(next_f)
		elif key in [KEY_LEFT, KEY_A]:
			_move_gallery_selection(-1)
		elif key in [KEY_RIGHT, KEY_D]:
			_move_gallery_selection(1)
		elif key in [KEY_UP, KEY_W]:
			_move_gallery_selection(-gallery_columns)
		elif key in [KEY_DOWN, KEY_S]:
			_move_gallery_selection(gallery_columns)
		return

	if key == KEY_G:
		show_gallery("all")
	elif key in [KEY_LEFT, KEY_A]:
		select_destination((selected_index - 1 + STAGE_CATALOG.stage_count()) % STAGE_CATALOG.stage_count())
	elif key in [KEY_RIGHT, KEY_D]:
		select_destination((selected_index + 1) % STAGE_CATALOG.stage_count())
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		start_stage(selected_index)
	elif key == KEY_1:
		select_destination(0)
	elif key == KEY_2:
		select_destination(1)
	elif key == KEY_3:
		select_destination(2)
	elif key == KEY_4:
		select_destination(3)
	elif key == KEY_5:
		select_destination(4)

func _move_gallery_selection(delta_idx: int) -> void:
	var count := gallery_entries_shown.size()
	if count == 0:
		return
	selected_gallery_index = clampi(selected_gallery_index + delta_idx, 0, count - 1)
	_update_gallery_selection()

func start_stage(index: int) -> bool:
	if index < 0 or index >= STAGE_CATALOG.stage_count():
		return false
	if not STAGE_CATALOG.is_stage_unlocked(index, progress):
		return false
	var stage := STAGE_CATALOG.get_stage_by_index(index)
	STAGE_CATALOG.selected_stage_id = String(stage.id)
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	return true

func _on_reset_pressed() -> void:
	STAGE_CATALOG.reset_progress()
	STAGE_CATALOG.selected_stage_id = ""
	progress = STAGE_CATALOG.load_progress()
	selected_index = 0
	selected_gallery_index = 0
	_build_menu()
