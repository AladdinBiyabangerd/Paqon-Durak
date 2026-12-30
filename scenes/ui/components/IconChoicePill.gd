extends Button

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Design = preload("res://scripts/table_theme.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")

var surface := Control.new()
var glyph := TextureRect.new()
var caption := Label.new()
var stacked := false
var selected_icon: Texture2D
var regular_icon: Texture2D
var preserve_icon_color := false
var emerald := false
var panel_color: Color = LobbyTheme.Emerald.panel
var champagne := false

func use_champagne() -> void:
	champagne = true
	glyph.texture = IconContrast.tinted(regular_icon, LobbyTheme.Emerald.ink, false)
	surface.queue_redraw()

func use_emerald(panel: Color = LobbyTheme.Emerald.panel) -> void:
	panel_color = panel
	emerald = true
	add_theme_stylebox_override("focus", LobbyTheme.emerald_focus())
	glyph.texture = IconContrast.tinted(regular_icon, LobbyTheme.Emerald.text, true, LobbyTheme.Emerald.bg)
	surface.queue_redraw()

func _ready() -> void:
	text = ""
	flat = true
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.draw.connect(_draw_surface)
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(center)
	var row: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	if stacked:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(row)
	glyph.custom_minimum_size = Vector2.ONE * Design.SHELL_ICON_SIZE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not preserve_icon_color:
		IconContrast.apply(glyph, LobbyTheme.Palette.accent)
	row.add_child(glyph)
	caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	caption.add_theme_color_override("font_color", LobbyTheme.Palette.ink)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_fit_caption)
	Motion.bind_button(self, surface)
	toggled.connect(_selection_changed)
	_selection_changed(button_pressed)
	accessibility_name = caption.text

func set_choice(label: String, icon: Texture2D, selected: bool, stacked := false,
		preserve_icon_color := false) -> void:
	self.stacked = stacked
	self.preserve_icon_color = preserve_icon_color
	caption.text = label
	regular_icon = icon
	selected_icon = IconContrast.tinted(icon, Color.WHITE) if selected and preserve_icon_color else icon
	glyph.texture = icon
	if preserve_icon_color:
		glyph.material = null
	elif glyph.material == null:
		IconContrast.apply(glyph, LobbyTheme.Palette.accent)
	accessibility_name = label
	_fit_caption()
	if toggle_mode:
		set_pressed_no_signal(selected)
		_selection_changed(selected)
	custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT + (Design.LOBBY_GAP if stacked else 0)
	surface.queue_redraw()

func _selection_changed(active: bool) -> void:
	accessibility_description = tr("CHOICE_SELECTED") if active else ""
	surface.queue_redraw()

func _draw_check() -> void:
	if not button_pressed or disabled:
		return
	var r := float(Design.ACTION_GAP)
	var center := Vector2(surface.size.x - r, r)
	surface.draw_circle(center, r, Design.PAPER)
	surface.draw_polyline(PackedVector2Array([center + Vector2(-4, 0), center + Vector2(-1, 3),
		center + Vector2(4, -3)]), Design.INK_CARD, 2.0, true)

func _fit_caption() -> void:
	if not is_inside_tree() or size.x <= 0:
		return
	var padding := 2 * LobbyTheme.CONTROL_PADDING
	if not stacked and glyph.visible:
		padding += int(glyph.custom_minimum_size.x) + LobbyTheme.CONTROL_PADDING
	var width := maxi(1, floori(size.x) - padding)
	var font := caption.get_theme_font("font")
	var point := caption.get_theme_font_size("font_size")
	var wrap := font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > width
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	caption.custom_minimum_size.x = width if wrap else 0

func _draw_surface() -> void:
	if emerald:
		var ink: Color = LobbyTheme.Emerald.ink if champagne else LobbyTheme.Emerald.text
		if LobbyTheme.themed() and not champagne and not button_pressed:
			ink = LobbyTheme.tokens.on_secondary
		caption.add_theme_color_override("font_color", LobbyTheme.Emerald.muted if disabled else ink)
		glyph.modulate.a = 0.6 if disabled else 1.0
		var style: StyleBox = LobbyTheme.emerald_surface(button_pressed and not disabled)
		if disabled:
			style = LobbyTheme.box(LobbyTheme.Emerald.bg, LobbyTheme.CONTROL_RADIUS)
			style.set_border_width_all(1)
			style.border_color = LobbyTheme.Emerald.edge
		elif champagne:
			style = LobbyTheme.champagne(LobbyTheme.CONTROL_RADIUS, button_pressed)
		elif not button_pressed:
			style.bg_color = LobbyTheme.tokens.secondary if LobbyTheme.themed() else panel_color
		surface.draw_style_box(style, Rect2(Vector2.ZERO, surface.size))
		surface.draw_line(Vector2(12, 1), Vector2(surface.size.x - 12, 1), Color(ink, 0.12), 1.0, true)
		_draw_check()
		return
	var fill: Color = LobbyTheme.Palette.option
	if disabled:
		fill = LobbyTheme.Palette.chrome
	elif button_pressed:
		fill = LobbyTheme.Palette.tint
	var style := LobbyTheme.raised(fill, LobbyTheme.CONTROL_RADIUS)
	var ink: Color = LobbyTheme.Palette.ink
	if disabled:
		ink = LobbyTheme.Palette.muted
	elif button_pressed:
		ink = Color.WHITE
	glyph.texture = selected_icon if button_pressed and not disabled else regular_icon
	glyph.modulate.a = 0.78 if disabled else 1.0
	caption.add_theme_color_override("font_color", ink)
	if button_pressed and not disabled:
		surface.draw_style_box(LobbyTheme.gradient_box(LobbyTheme.Palette.accent, LobbyTheme.Palette.deep,
			LobbyTheme.CONTROL_RADIUS, LobbyTheme.CONTROL_PADDING, true), Rect2(Vector2.ZERO, surface.size))
	else:
		surface.draw_style_box(style, Rect2(Vector2.ZERO, surface.size))
	surface.draw_line(Vector2(12, 1), Vector2(surface.size.x - 12, 1), Color(1, 1, 1, 0.68), 1.0, true)
	_draw_check()
