class_name CelebrationScrapbook
extends ColorRect
## Dual-folio Stage Ending Photo Scrapbook + Lightbox inspection modal.

const UI_THEME := preload("res://scripts/ui_theme.gd")
const PHOTO_SNAPSHOT_SCRIPT := preload("res://scripts/photo_snapshot_view.gd")
const PLAYER_FRONT_TEXTURE := preload("res://assets/player/player_front.png")

var lightbox: ColorRect
var art_cards: Array[Control] = []
var photobomb_cards: Array[Control] = []

func build(
	viewport_size: Vector2,
	active_stage: Dictionary,
	total_attractions: int,
	exposures: int,
	art_photos: Array[Dictionary],
	photobomb_photos: Array[Dictionary],
	next_stage_id: String,
	on_next_stage: Callable,
	on_replay: Callable,
	on_menu: Callable,
	failed := false
) -> void:
	name = "CelebrationScrapbookPage"
	color = Color("#EDE3DC") if failed else Color("#EFE9DC")
	size = viewport_size
	art_cards.clear()
	photobomb_cards.clear()

	var frame := Panel.new()
	frame.position = Vector2(28.0, 22.0)
	frame.size = viewport_size - Vector2(56.0, 44.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override(
		"panel",
		UI_THEME.card_style(
			0.90,
			Color("#9E384B") if failed else Color("#BFA97A"),
			Color(0.980, 0.955, 0.940) if failed else Color(0.975, 0.961, 0.929),
			2 if failed else 1,
			0,
			0
		)
	)
	add_child(frame)

	var kicker := Label.new()
	if not active_stage.is_empty():
		kicker.text = "%s  ·  %s — %s" % [
			String(active_stage.get("city", "WORLD TOUR")).to_upper(),
			active_stage.numeral,
			String(active_stage.title).to_upper(),
		]
	else:
		kicker.text = "MUSÉE DU LOUVRE  ·  VISITOR’S PHOTO SCRAPBOOK"
	kicker.position = Vector2(0.0, 36.0)
	kicker.size = Vector2(viewport_size.x, 22.0)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_text(kicker, 12, Color("#8A7346"))
	add_child(kicker)

	var heading := Label.new()
	heading.text = "Sanity Collapsed — Fled the Gallery!" if failed else "Exhibition Photo Scrapbook"
	heading.position = Vector2(0.0, 58.0)
	heading.size = Vector2(viewport_size.x, 46.0)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_text(heading, 33, Color("#7F1D32") if failed else Color("#22252D"))
	add_child(heading)

	var subtitle := Label.new()
	subtitle.position = Vector2(0.0, 107.0)
	subtitle.size = Vector2(viewport_size.x, 26.0)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if failed:
		subtitle.text = "Visit Aborted at 0 Sanity after %d Tourist Photo%s   ·   %d of %d Exhibits Photographed before fleeing" % [
			exposures,
			"" if exposures == 1 else "s",
			art_photos.size(),
			total_attractions,
		]
		UI_THEME.style_text(subtitle, 14, Color("#8A1E34"), true)
	elif exposures == 0:
		subtitle.text = "%d of %d Exhibits Photographed   ·   0 Tourist Photobombs — Untouched by Every Lens!" % [
			art_photos.size(),
			total_attractions,
		]
		UI_THEME.style_text(subtitle, 14, Color("#3E6B56"), true)
	else:
		subtitle.text = "%d of %d Exhibits Photographed   ·   Caught in %d Tourist Photo%s   (Click any photo to enlarge)" % [
			art_photos.size(),
			total_attractions,
			exposures,
			"" if exposures == 1 else "s",
		]
		UI_THEME.style_text(subtitle, 14, Color("#7F2337"), true)
	add_child(subtitle)

	var left_folio := _build_folio(
		Rect2(56.0, 144.0, 722.0, 628.0),
		"YOUR EXHIBITION PHOTOS  (%d / %d)" % [art_photos.size(), total_attractions],
		"Framed photographs from the viewing mats you visited",
		Color("#F7F2E7"),
		Color("#C5B490")
	)
	if art_photos.is_empty():
		_populate_empty_note(
			left_folio,
			"No Exhibit Photos Taken",
			"Pause on the viewing mat in front of an artwork during your walk to photograph it for your album.",
			false
		)
	else:
		_populate_photo_grid(left_folio, art_photos, art_cards)

	var has_bombs := not photobomb_photos.is_empty()
	var right_folio := _build_folio(
		Rect2(822.0, 144.0, 722.0, 628.0),
		"CAUGHT IN TOURISTS’ PHOTOS!  (%d)" % photobomb_photos.size(),
		"Candid shots & livestreams at the exact spot you bumped into a lens",
		Color("#FAF4EE") if has_bombs else Color("#F2F6F3"),
		Color("#8C3647") if has_bombs else Color("#83A394")
	)
	if not has_bombs:
		_populate_empty_note(
			right_folio,
			"Ghost of the Gallery — 0 Photobombs!",
			"Not a single DSLR photographer or livestreamer caught you in their frame on this visit.",
			true
		)
	else:
		_populate_photo_grid(right_folio, photobomb_photos, photobomb_cards)

	var button_row := HBoxContainer.new()
	button_row.position = Vector2(0.0, viewport_size.y - 108.0)
	button_row.size = Vector2(viewport_size.x, 44.0)
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 18)
	add_child(button_row)

	var can_advance := next_stage_id != "" and not failed
	if can_advance:
		button_row.add_child(_make_action_button("Next Stage → (N)", true, on_next_stage))
	button_row.add_child(_make_action_button("Retry Stage (R)" if failed else "Replay Stage (R)", not can_advance, on_replay))
	button_row.add_child(_make_action_button("Stage Menu (Esc)", false, on_menu))

	var restart_hint := Label.new()
	restart_hint.text = "Click any Polaroid to inspect   ·   %sR to %s   ·   Esc for World Globe" % [
		"N / Enter for Next Stage   ·   " if can_advance else "",
		"retry" if failed else "replay",
	]
	restart_hint.position = Vector2(0.0, viewport_size.y - 54.0)
	restart_hint.size = Vector2(viewport_size.x, 24.0)
	restart_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_text(restart_hint, 12, Color("#6A6255"))
	add_child(restart_hint)

	_build_lightbox(viewport_size)

func open_lightbox(snap: Dictionary) -> void:
	if lightbox == null:
		return
	var large_card := lightbox.get_node_or_null("LightboxPhotoCard")
	if large_card != null and large_card.has_method("configure"):
		large_card.configure(snap, true, false)
	lightbox.visible = true

func _build_folio(
	rect: Rect2,
	header_text: String,
	sub_text: String,
	bg_col: Color,
	border_col: Color
) -> Panel:
	var folio := Panel.new()
	folio.position = rect.position
	folio.size = rect.size
	var is_highlight := border_col == Color("#8C3647")
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(2 if is_highlight else 1)
	st.set_corner_radius_all(4)
	st.shadow_color = Color(0.18, 0.15, 0.12, 0.08)
	st.shadow_size = 8
	st.shadow_offset = Vector2(0, 3)
	folio.add_theme_stylebox_override("panel", st)
	add_child(folio)

	var h_lbl := Label.new()
	h_lbl.text = header_text
	h_lbl.position = Vector2(22.0, 14.0)
	h_lbl.size = Vector2(rect.size.x - 44.0, 22.0)
	UI_THEME.style_text(h_lbl, 13, Color("#7E2E3E") if is_highlight else Color("#2B2E36"))
	folio.add_child(h_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_text
	s_lbl.position = Vector2(22.0, 35.0)
	s_lbl.size = Vector2(rect.size.x - 44.0, 18.0)
	UI_THEME.style_text(s_lbl, 11, Color("#6A6254"), true)
	folio.add_child(s_lbl)

	var rule := ColorRect.new()
	rule.color = Color(border_col.r, border_col.g, border_col.b, 0.35)
	rule.position = Vector2(22.0, 58.0)
	rule.size = Vector2(rect.size.x - 44.0, 1.0)
	folio.add_child(rule)
	return folio

func _populate_empty_note(folio: Panel, headline: String, body: String, show_mascot: bool) -> void:
	var center_box := Control.new()
	center_box.position = Vector2(40.0, 140.0)
	center_box.size = Vector2(folio.size.x - 80.0, 360.0)
	folio.add_child(center_box)

	if show_mascot:
		var mascot := TextureRect.new()
		mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mascot.texture = PLAYER_FRONT_TEXTURE
		mascot.size = Vector2(110.0, 150.0)
		mascot.position = Vector2((center_box.size.x - 110.0) * 0.5, 16.0)
		mascot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		center_box.add_child(mascot)

	var y_base := 182.0 if show_mascot else 108.0
	var title_lbl := Label.new()
	title_lbl.text = headline
	title_lbl.position = Vector2(0.0, y_base)
	title_lbl.size = Vector2(center_box.size.x, 30.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_text(title_lbl, 19, Color("#3E6B56") if show_mascot else Color("#5F574A"))
	center_box.add_child(title_lbl)

	var body_lbl := Label.new()
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.position = Vector2(50.0, y_base + 36.0)
	body_lbl.size = Vector2(center_box.size.x - 100.0, 64.0)
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.text = body
	UI_THEME.style_text(body_lbl, 12, Color("#665F53"), true)
	center_box.add_child(body_lbl)

func _populate_photo_grid(folio: Panel, snapshots: Array[Dictionary], out_cards: Array[Control]) -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(18.0, 68.0)
	scroll.size = Vector2(folio.size.x - 36.0, folio.size.y - 82.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	folio.add_child(scroll)

	var count := snapshots.size()
	var cols := 1 if count == 1 else (2 if count <= 4 else 3)
	var card_size := Vector2(440.0, 360.0)
	if cols == 2:
		card_size = Vector2(322.0, 244.0)
	elif cols == 3:
		card_size = Vector2(212.0, 192.0)

	var margin_wrap := MarginContainer.new()
	margin_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side_pad := maxf((scroll.size.x - (cols * card_size.x + (cols - 1) * 16.0)) * 0.5, 6.0)
	var top_pad := 80.0 if count == 1 else 8.0
	margin_wrap.add_theme_constant_override("margin_left", int(side_pad))
	margin_wrap.add_theme_constant_override("margin_top", int(top_pad))
	margin_wrap.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin_wrap)

	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	margin_wrap.add_child(grid)

	var tilts := [-1.6, 1.4, -0.9, 1.7, -1.3, 1.0]
	for idx in count:
		var slot := Control.new()
		slot.custom_minimum_size = card_size
		grid.add_child(slot)

		var card: Control = PHOTO_SNAPSHOT_SCRIPT.new()
		card.size = card_size
		card.pivot_offset = card_size * 0.5
		card.rotation_degrees = tilts[idx % tilts.size()]
		slot.add_child(card)
		card.configure(snapshots[idx], count == 1, true)
		card.photo_clicked.connect(open_lightbox)
		out_cards.append(card)

func _build_lightbox(viewport_size: Vector2) -> void:
	lightbox = ColorRect.new()
	lightbox.name = "PhotoLightbox"
	lightbox.color = Color(0.12, 0.11, 0.10, 0.68)
	lightbox.size = viewport_size
	lightbox.visible = false
	lightbox.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			lightbox.visible = false
	)
	add_child(lightbox)

	var large_card: Control = PHOTO_SNAPSHOT_SCRIPT.new()
	large_card.name = "LightboxPhotoCard"
	large_card.size = Vector2(720.0, 580.0)
	large_card.position = (viewport_size - large_card.size) * 0.5 - Vector2(0.0, 14.0)
	lightbox.add_child(large_card)

	var close_hint := Label.new()
	close_hint.text = "Click anywhere or press Esc to close enlarged photo"
	close_hint.position = Vector2(0.0, large_card.position.y + large_card.size.y + 18.0)
	close_hint.size = Vector2(viewport_size.x, 26.0)
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_text(close_hint, 13, Color("#F8F4EC"), true)
	lightbox.add_child(close_hint)

func _make_action_button(label_text: String, primary: bool, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(210.0, 46.0)
	if primary:
		UI_THEME.style_button(btn, 14, Color("#7E2E3E"), Color("#F8F4EC"), Color("#94374A"), Color.WHITE)
	else:
		UI_THEME.style_button(
			btn,
			14,
			Color("#F5EFE3"),
			Color("#2C3038"),
			Color("#F5EFE3"),
			Color("#7E2E3E"),
			Color("#B5AA97"),
			Color("#7E2E3E")
		)
	btn.pressed.connect(callback)
	return btn
