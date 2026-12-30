extends RefCounted

const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
const Contrast = preload("res://scenes/ui/components/IconContrast.gd")
static var E = ThemeKit.Emerald
const Balcony = preload("res://assets/lobby/balcony.png")
const Room = preload("res://assets/lobby/room.png")
const Tea = preload("res://assets/lobby/tea.png")
const Title = preload("res://assets/Fraunces.ttf")

static func icon(texture: Texture2D) -> Texture2D:
	return Contrast.tinted(texture, E.text, true, E.bg)

static func card() -> StyleBoxFlat:
	var panel := ThemeKit.emerald_surface()
	panel.set_content_margin_all(Design.LOBBY_GAP)
	return panel

static func heading(ui, title: String, glyph: Texture2D, refresh := false, pinned := false) -> HBoxContainer:
	var row: HBoxContainer = ui._line(ui._pinned_code if pinned else ui._body)
	row.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.draw.connect(func():
		var top := ThemeKit.CONTROL_PADDING if ui.tab == ui.Tab.CREATE else Design.LOBBY_PADDING
		var rect := Rect2(Vector2.ZERO, row.size).grow_individual(Design.LOBBY_PADDING,
			Design.ACTION_GAP if pinned else top, Design.LOBBY_PADDING, Design.ACTION_GAP if pinned else 0)
		row.draw_texture_rect(Balcony, rect, false)
		row.draw_rect(rect, Color(E.ink, 0.52)))
	var back: bool = ui.tab != ui.Tab.PRIVATE
	if ui.page == "friends" or ui.tab == ui.Tab.OPEN or (ui.tab == ui.Tab.CREATE and ui._room_type == "public_create"):
		back = false
	elif ui.page == "tournament":
		back = ui._waiting.is_empty() and ui.cup.event.get("state") != "champion"
	back = back or pinned
	if back:
		var arrow: Button = ui._button(row, "", ui.handle_back)
		arrow.accessibility_name = ui.tr("SET_BACK")
		arrow.tooltip_text = arrow.accessibility_name
		round_icon(ui, arrow, ui.Glyph.BACK)
	var center: HBoxContainer = ui._line(row)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(ui._icon(icon(glyph), Color.WHITE, ThemeKit.SMALL_ICON))
	var label: Label = ui._label(center, title, 26, E.text, Title)
	label.name = "PageTitle"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color", E.shadow)
	label.add_theme_constant_override("shadow_offset_y", 2)
	if back != refresh:
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.custom_minimum_size.x = ThemeKit.BADGE_SIZE if refresh else Design.TOUCH
		row.add_child(spacer)
		if refresh:
			row.move_child(spacer, 0)
	center.resized.connect(func():
		var space := center.size.x - ThemeKit.SMALL_ICON - Design.LOBBY_GAP
		var wide := Title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		label.add_theme_font_size_override("font_size", clampi(floori(26 * space / maxf(1, wide)), 17, 26)))
	return row

static func round_icon(ui, button: Button, glyph: int) -> void:
	ui._set_icon(button, ui._glyph(glyph), 26, E.text)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var ring := ThemeKit.box(Color(E.bg, 0.8) if state == "normal" else E.panel, ThemeKit.CHIP_RADIUS)
		ring.border_color = E.edge if state == "disabled" else E.gold
		ring.set_border_width_all(1)
		ring.set_expand_margin_all(-Design.ACTION_GAP)
		button.add_theme_stylebox_override(state, ring)

static func scene(parent: Container, height: int, practice := false, expand := false) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size.y = height
	if expand:
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(holder)
	var photo := TextureRect.new()
	photo.texture = Tea if practice else Room
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	holder.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.offset_left = -Design.LOBBY_PADDING
	photo.offset_right = Design.LOBBY_PADDING
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(E.bg, 0), Color(E.bg, 0.88)])
	var fade := ThemeKit.backdrop(gradient)
	photo.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -Design.SHELL_NAV_HEIGHT
	if practice:
		var label := Label.new()
		label.text = holder.tr("GAME_TRAINING")
		label.add_theme_color_override("font_color", E.text)
		label.add_theme_font_override("font", Title)
		label.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fade.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func host_badge(row: Container, host: String) -> void:
	# Public table listings contain a name, not a profile image.
	var badge := Label.new()
	badge.text = host.left(1).to_upper()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * ThemeKit.MIN_TOUCH_DP
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_override("font", Title)
	badge.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
	badge.add_theme_color_override("font_color", E.rim)
	var ring := ThemeKit.box(E.bg, ThemeKit.CHIP_RADIUS)
	ring.set_border_width_all(1)
	ring.border_color = E.gold
	badge.add_theme_stylebox_override("normal", ring)
	row.add_child(badge)

static func action(button: Button, primary: bool, footer: bool) -> void:
	var radius := ThemeKit.CONTROL_RADIUS
	if footer and primary:
		radius = mini(ThemeKit.CHIP_RADIUS, floori(button.custom_minimum_size.y / 2))
		button.add_theme_font_override("font", Title)
		button.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var surface: StyleBox = ThemeKit.emerald_surface(state == "pressed")
		if primary and state != "disabled":
			surface = ThemeKit.champagne(radius, state == "pressed")
		elif state == "disabled":
			surface = ThemeKit.box(E.bg, radius)
			surface.set_border_width_all(1)
			surface.border_color = E.edge
		if ThemeKit.themed() and not primary and state != "disabled":
			surface.bg_color = ThemeKit.tokens.secondary
		button.add_theme_stylebox_override(state, surface)
	button.add_theme_stylebox_override("focus", ThemeKit.emerald_focus(radius))
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		var secondary: Color = ThemeKit.tokens.on_secondary if ThemeKit.themed() else E.text
		button.add_theme_color_override(state, E.ink if primary else secondary)

static func code_field(field: LineEdit) -> void:
	var box := ThemeKit.box(E.bg.darkened(0.2), ThemeKit.CONTROL_RADIUS, Design.LOBBY_GAP)
	box.set_border_width_all(1)
	box.border_color = E.edge
	field.add_theme_stylebox_override("normal", box)
	field.add_theme_stylebox_override("focus", ThemeKit.emerald_focus())
	field.add_theme_color_override("font_color", E.text)
	field.add_theme_color_override("font_placeholder_color", E.muted)
	field.add_theme_color_override("caret_color", E.rim)
	field.add_theme_color_override("selection_color", E.selected)
