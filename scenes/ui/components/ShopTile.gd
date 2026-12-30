extends RefCounted

const ThemeKit = preload("res://scripts/lobby_theme.gd")
static var E = ThemeKit.Emerald
const D = preload("res://scripts/table_theme.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Frame = preload("res://scenes/ui/components/AvatarFrame.gd")
const Style = preload("res://scripts/member_style.gd")
const CardBack = preload("res://assets/craft/sebekeli-back.svg")

static func grid(parent: Container) -> GridContainer:
	var tiles := GridContainer.new()
	tiles.columns = 2
	for axis in ["h_separation", "v_separation"]:
		tiles.add_theme_constant_override(axis, D.LOBBY_GAP)
	parent.add_child(tiles)
	return tiles

static func tabs(ui, section: String, select: Callable) -> void:
	var row: HBoxContainer = ui._line(ui._body)
	var icons := {"vip": ui.Glyph.CROWN, "chips": ui.Glyph.COIN, "diamonds": ui.Glyph.ALMAZ, "style": ui.Glyph.CARDS}
	var titles := {}
	var widest := 0.0
	for key in icons:
		var title: String = ui.tr("SHOP_" + key.to_upper())
		titles[key] = title
		widest = maxf(widest, ui._bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, D.SHELL_META_SIZE).x)
	var available := minf(ui.size.x, D.SHELL_MAX_WIDTH) - 2 * D.LOBBY_PADDING - (icons.size() - 1) * D.LOBBY_GAP
	var stacked := widest + D.SHELL_SECTION_SIZE + ThemeKit.CONTROL_PADDING * 3 > available / icons.size()
	for key in icons:
		var button = ui._selector(row, titles[key], icons[key], section == key, select.bind(ui, key), stacked)
		button.glyph.custom_minimum_size = Vector2.ONE * D.SHELL_SECTION_SIZE
		if key == "diamonds":
			button.glyph.texture = ui.GemIcon

static func banner(ui, title: String, height: int) -> void:
	var photo := TextureRect.new()
	photo.texture = ui.TableStyle.Tea
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.custom_minimum_size.y = height
	if title.is_empty() and ThemeKit.touch_minimum(ui.get_window()).y > D.TOUCH:
		holder.custom_minimum_size.y = D.SHELL_TILE_HEIGHT - D.ACTION_GAP
		ui._body.add_theme_constant_override("separation", D.ACTION_GAP)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._body.add_child(holder)
	holder.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.offset_left = -D.LOBBY_PADDING
	photo.offset_right = D.LOBBY_PADDING
	if title.is_empty():
		return
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(E.bg, 0), Color(E.bg, 0.94)])
	var fade := ThemeKit.backdrop(gradient)
	photo.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -D.SHELL_NAV_HEIGHT
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", ui.TableStyle.Title)
	label.add_theme_font_size_override("font_size", D.SHELL_TITLE_SIZE)
	label.add_theme_color_override("font_color", E.text)
	label.add_theme_color_override("font_shadow_color", E.bg)
	fade.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_top = D.LOBBY_PADDING

static func note(ui, text: String, ink: Color) -> void:
	var label: Label = ui._label(ui._body, text, D.SHELL_META_SIZE, ink, ui._bold if ink != E.muted else null)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func pack_list(ui) -> VBoxContainer:
	var panel: VBoxContainer = ui._card(ui._body)
	panel.add_theme_constant_override("separation", 0)
	if ThemeKit.touch_minimum(ui.get_window()).y > D.TOUCH:
		var box: StyleBox = panel.get_parent().get_theme_stylebox("panel")
		box.set_content_margin(SIDE_TOP, ThemeKit.CONTROL_PADDING)
		box.set_content_margin(SIDE_BOTTOM, ThemeKit.CONTROL_PADDING)
	return panel

static func _tile(ui, parent: Container, key: String, title: String, action: Callable,
		content: Container, selected := false, flat := false) -> Button:
	var button: Button = ui._button(parent, "", action)
	button.name = key
	button.accessibility_name = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "pressed", "hover", "disabled"]:
		var surface: StyleBox
		if flat:
			surface = ThemeKit.box(E.bg, ThemeKit.CONTROL_RADIUS) if state in ["pressed","hover"] else StyleBoxEmpty.new()
		else:
			surface = ThemeKit.emerald_surface(state == "pressed")
			if selected or state == "hover":
				surface.border_color = E.rim
		button.add_theme_stylebox_override(state, surface)
	var inset := MarginContainer.new()
	ui._inset(inset, ThemeKit.CONTROL_PADDING if flat else D.ACTION_GAP)
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.add_child(content)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in inset.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fit := func():
		var minimum := ThemeKit.touch_minimum(ui.get_window()).y
		button.custom_minimum_size.y = maxf(maxf(D.TOUCH, minimum), inset.get_combined_minimum_size().y)
	inset.minimum_size_changed.connect(fit)
	fit.call()
	return button

static func _badge(ui, parent: Container, text: String, gold: bool, glyph := -1) -> PanelContainer:
	var badge := PanelContainer.new()
	var surface: StyleBox = ThemeKit.champagne(ThemeKit.CONTROL_RADIUS) if gold else ThemeKit.emerald_surface()
	if not gold:
		surface.bg_color = E.bg
	surface.set_content_margin_all(ThemeKit.CONTROL_PADDING)
	badge.add_theme_stylebox_override("panel", surface)
	badge.custom_minimum_size.y = D.SHELL_SECTION_SIZE * 2
	parent.add_child(badge)
	var row: HBoxContainer = ui._line(badge)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", ThemeKit.CONTROL_PADDING)
	if glyph >= 0:
		var texture: Texture2D = ui.ChipIcon if glyph == ui.Glyph.COIN else ui.TableStyle.icon(ui._glyph(glyph))
		if gold and glyph != ui.Glyph.COIN:
			texture = ui.IconContrast.tinted(ui._glyph(glyph), E.ink, true, E.gold)
		row.add_child(ui._icon(texture, Color.WHITE, D.SHELL_SECTION_SIZE))
	var caption := text.replace(" · ", "\n") if glyph == ui.Glyph.COIN else text
	var label: Label = ui._label(row, caption, D.SHELL_BODY_SIZE, E.ink if gold else E.text, ui._bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return badge

static func _chip_bundle(texture: Texture2D, tier: int) -> Control:
	var bundle := Control.new()
	bundle.custom_minimum_size = Vector2(ThemeKit.BET_CHIP_WIDTH, ThemeKit.MIN_TOUCH_DP)
	bundle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var offsets := [Vector2.ZERO]
	if tier == 1:
		offsets = [Vector2(1, -0.5), Vector2(-1, 0.5)]
	elif tier >= 2:
		offsets = [Vector2(-1, -1), Vector2(1, -1), Vector2(-2, 1), Vector2(2, 1), Vector2(0, 1)]
	bundle.draw.connect(func():
		var side := Vector2.ONE * D.SHELL_ICON_SIZE
		var origin := (bundle.size - side) * 0.5
		for offset: Vector2 in offsets:
			bundle.draw_texture_rect(texture, Rect2(origin + offset * D.ACTION_GAP, side), false))
	return bundle

static func product(ui, parent: Container, key: String, title: String, price: String,
		index: int, enabled: bool) -> void:
	var plan := not key.contains("_")
	var chips := key.begins_with("chips_")
	var layout: BoxContainer = VBoxContainer.new() if plan else HBoxContainer.new()
	layout.add_theme_constant_override("separation", ThemeKit.CONTROL_PADDING if plan else D.LOBBY_GAP)
	var heading: HBoxContainer = ui._line(layout) if plan else layout
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	if chips:
		heading.add_child(_chip_bundle(ui.ChipIcon, index))
	else:
		var texture: Texture2D = ui.TableStyle.icon(ui._glyph(ui.Glyph.CROWN)) if plan else ui.GemIcon
		heading.add_child(ui._icon(texture, Color.WHITE, ThemeKit.SMALL_ICON))
	var label: Label = ui._label(heading, title, D.SHELL_SECTION_SIZE if chips else D.SHELL_BODY_SIZE, E.text, ui._bold)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if plan:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var badge := _badge(ui, layout, price if not price.is_empty() else "—", enabled)
	if not plan:
		badge.custom_minimum_size = Vector2(D.SHELL_TILE_HEIGHT + D.LOBBY_PADDING, ThemeKit.MIN_TOUCH_DP)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var description := title if price.is_empty() else title + " · " + price
	var button := _tile(ui, parent, key, description, ui.members.buy.bind(key), layout, false, not plan)
	button.disabled = not enabled
	if not plan and index > 0:
		button.draw.connect(func():
			button.draw_line(Vector2.ZERO, Vector2(button.size.x, 0), E.edge, 1.0))

static func style(ui, parent: Container, key: String, title: String, action: String, icon: int,
		callback: Callable, selected: bool, disabled: bool) -> Button:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", ThemeKit.CONTROL_PADDING)
	var preview := Panel.new()
	preview.add_theme_stylebox_override("panel", ThemeKit.box(E.bg, ThemeKit.CONTROL_RADIUS))
	preview.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var tall: bool = ui.size.y >= ui.size.x * 2 + D.SHELL_NAV_HEIGHT
	preview.custom_minimum_size.y = D.SHELL_NAV_HEIGHT + (D.ACTION_GAP if tall else -D.ACTION_GAP)
	column.add_child(preview)
	var art := Control.new()
	preview.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(_preview.bind(art, key))
	var remote := "_custom_" in key
	if Style.DESIGNS.has(key):
		art.set_meta("design", Style.DESIGNS[key])
	var caption: Label = ui._label(column, title, D.SHELL_BODY_SIZE, E.text, ui._bold)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge(ui, column, action, selected, icon)
	var button := _tile(ui, parent, key, title + " · " + action, callback, column, selected)
	button.disabled = disabled or (remote and not Style.DESIGNS.has(key))
	var complete := _preview_loaded.bind(weakref(art), key, weakref(button), disabled, weakref(ui))
	Style.request(key, complete, complete)
	return button

static func _preview_loaded(art_ref: WeakRef, key: String, button_ref: WeakRef, disabled: bool, ui_ref: WeakRef) -> void:
	var view := art_ref.get_ref() as Control
	var button := button_ref.get_ref() as Button
	var ui = ui_ref.get_ref()
	if not view or not button or not ui or not view.is_inside_tree():
		return
	if Style.DESIGNS.has(key):
		view.set_meta("design", Style.DESIGNS[key])
		view.queue_redraw()
		button.disabled = disabled
	else:
		var retry: Button = ui._button(view, ui.tr("ECONOMY_RETRY"), ui._render.bind(false))
		ui._set_icon(retry, ui._glyph(ui.Glyph.REFRESH), ThemeKit.SMALL_ICON)
		retry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func _preview(view: Control, key: String) -> void:
	if "_custom_" in key and not view.has_meta("design"):
		return
	var center := view.size * 0.5
	var area := Rect2(Vector2.ZERO, view.size)
	match key.get_slice("_", 0):
		"scene":
			var texture: Texture2D = view.get_meta("design", Art.TABLE)
			var extent := texture.get_size()
			var crop := view.size * minf(extent.x / view.size.x, extent.y / view.size.y)
			view.draw_texture_rect_region(texture, area, Rect2(Vector2((extent.x - crop.x) / 2, 0), crop))
		"back":
			var size := Vector2(0.7, 1) * (view.size.y - D.ACTION_GAP)
			view.draw_texture_rect(view.get_meta("design", CardBack), Rect2(center - size / 2, size), false)
			if key in ["back_star", "back_royal"]:
				Style.ornament(view, center, size.x * 0.26, key)
		"frame":
			var radius := center.y - D.LOBBY_GAP
			view.draw_texture_rect(Art.portrait(0), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
			Frame.draw_style(view, center, radius, key)
