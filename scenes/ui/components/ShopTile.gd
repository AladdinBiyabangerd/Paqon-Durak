extends RefCounted

const ThemeKit = preload("res://scripts/lobby_theme.gd")
const P = ThemeKit.Palette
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

static func _tile(ui, parent: Container, key: String, title: String, action: Callable,
		content: Container, selected := false) -> Button:
	var button: Button = ui._button(parent, "", action)
	button.name = key
	button.accessibility_name = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "pressed", "hover", "disabled"]:
		var fill: Color = P.tint if selected or state in ["pressed", "hover"] else P.panel
		var box := ThemeKit.raised(fill, ThemeKit.CARD_RADIUS)
		if selected:
			box.border_color = P.accent
		button.add_theme_stylebox_override(state, box)
	button.draw.connect(func():
		var r := ThemeKit.CARD_RADIUS
		button.draw_line(Vector2(r, 2), Vector2(button.size.x - r, 2), P.panel, 1.0))
	var inset := MarginContainer.new()
	ui._inset(inset, D.LOBBY_GAP)
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.add_child(content)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in inset.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fit := func():
		button.custom_minimum_size.y = maxf(D.TOUCH, inset.get_combined_minimum_size().y)
	inset.minimum_size_changed.connect(fit)
	fit.call()
	return button

static func _badge(ui, parent: Container, text: String, active: bool, glyph := -1) -> void:
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", ThemeKit.box(P.deep if active else P.tint,
		ThemeKit.CONTROL_RADIUS, D.ACTION_GAP))
	parent.add_child(badge)
	var row: HBoxContainer = ui._line(badge)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", ThemeKit.CONTROL_PADDING)
	if glyph >= 0:
		var texture: Texture2D = ui._glyph(glyph)
		if active:
			texture = ui.IconContrast.tinted(texture, P.panel)
		row.add_child(ui._icon(texture, P.panel, ThemeKit.SMALL_ICON))
	var label: Label = ui._label(row, text, D.SHELL_BODY_SIZE, P.panel if active else P.deep, ui._bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func product(ui, parent: Container, key: String, title: String, price: String,
		detail: String, index: int, enabled: bool) -> void:
	var plan := not key.contains("_")
	var chips := key.begins_with("chips_")
	var layout: BoxContainer = VBoxContainer.new() if plan else HBoxContainer.new()
	layout.add_theme_constant_override("separation", D.ACTION_GAP)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 0)
	if not plan:
		var picture := Control.new()
		picture.custom_minimum_size = Vector2.ONE * (D.TOUCH if chips else D.TOUCH - D.ACTION_GAP)
		picture.draw.connect(_bundle.bind(picture, ui._glyph(ui.Glyph.COIN if chips else ui.Glyph.ALMAZ), index, chips))
		layout.add_child(picture)
	layout.add_child(body)
	var heading: HBoxContainer = ui._line(body)
	if plan:
		heading.add_child(ui._icon(ui._glyph(ui.Glyph.CROWN), P.panel, ThemeKit.SMALL_ICON))
	var name_label: Label = ui._label(heading, title, D.SHELL_BODY_SIZE if plan else D.SHELL_SECTION_SIZE, P.brand, ui._bold)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not detail.is_empty():
		ui._label(body, detail)
	_badge(ui, layout, price if not price.is_empty() else "—", enabled)
	if not plan:
		layout.get_child(-1).custom_minimum_size.x = D.SHELL_TILE_HEIGHT + D.LOBBY_GAP
		layout.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var description := " · ".join([title, price, detail].filter(func(value): return not value.is_empty()))
	var button := _tile(ui, parent, key, description, ui.members.buy.bind(key), layout)
	button.disabled = not enabled

static func _bundle(view: Control, icon: Texture2D, index: int, chips: bool) -> void:
	var center := view.size * 0.5
	var side := view.size.x
	view.draw_circle(center, side * 0.5, P.gold_tint if chips else P.tint, true, -1, true)
	if chips and index == 2:
		view.draw_texture_rect(Art.item(Art.COINS), Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side), false)
		return
	var count := index + 1
	var extent: float = side * [0.68, 0.53, 0.48, 0.41, 0.36][index]
	for i in count:
		var angle := TAU * i / count - PI / 2
		var offset := Vector2.from_angle(angle) * side * 0.27 if index > 0 else Vector2.ZERO
		if count == 2:
			offset = Vector2(-1, -0.55) * (0.16 if i == 0 else -0.16) * side
		view.draw_texture_rect(icon, Rect2(center + offset - Vector2.ONE * extent / 2, Vector2.ONE * extent), false)

static func style(ui, parent: Container, key: String, title: String, action: String, icon: int,
		callback: Callable, selected: bool, disabled: bool) -> Button:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", ThemeKit.CONTROL_PADDING)
	var preview := Panel.new()
	preview.add_theme_stylebox_override("panel", ThemeKit.box(P.chrome, ThemeKit.CONTROL_RADIUS))
	preview.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	preview.custom_minimum_size.y = D.SHELL_TILE_HEIGHT
	column.add_child(preview)
	var art := Control.new()
	preview.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(_preview.bind(art, key))
	var caption: Label = ui._label(column, title, D.SHELL_BODY_SIZE, P.brand, ui._bold)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge(ui, column, action, selected, icon)
	var button := _tile(ui, parent, key, title + " · " + action, callback, column, selected)
	button.disabled = disabled
	return button

static func _preview(view: Control, key: String) -> void:
	var center := view.size * 0.5
	var area := Rect2(Vector2.ZERO, view.size)
	match key.get_slice("_", 0):
		"scene":
			var texture: Texture2D = Style.DESIGNS.get(key, Art.TABLE)
			var extent := texture.get_size()
			var crop := view.size * minf(extent.x / view.size.x, extent.y / view.size.y)
			view.draw_texture_rect_region(texture, area, Rect2(Vector2((extent.x - crop.x) / 2, 0), crop))
		"back":
			var size := Vector2(0.7, 1) * (view.size.y - D.ACTION_GAP)
			view.draw_texture_rect(Style.DESIGNS.get(key, CardBack), Rect2(center - size / 2, size), false)
			if key in ["back_star", "back_royal"]:
				Style.ornament(view, center, size.x * 0.26, key)
		"frame":
			var radius := center.y - D.LOBBY_GAP
			view.draw_texture_rect(Art.portrait(0), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
			Frame.draw_style(view, center, radius, key)
