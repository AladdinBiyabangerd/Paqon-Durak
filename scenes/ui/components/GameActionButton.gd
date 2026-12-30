extends Button

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Design = preload("res://scripts/table_theme.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")

@export var label_az := ""
@export var action_icon: Texture2D
@export var center_caption := false
var secondary := false
var emerald := false
var surface := Control.new()
var glyph := TextureRect.new()
var caption := Label.new()

func _ready() -> void:
	text = ""
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.draw.connect(_draw_surface)
	draw.connect(surface.queue_redraw)
	glyph.custom_minimum_size = Vector2.ONE * Design.ACTION_ICON_SIZE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if emerald:
		add_theme_stylebox_override("focus", Design.ThemeKit.emerald_focus())
		IconContrast.apply(glyph, Design.E.accent if secondary else Design.E.ink)
	else:
		IconContrast.apply(glyph, Design.PALETTE.accent if secondary else Color.WHITE)
	caption.add_theme_font_size_override("font_size", Design.ACTION_FONT_SIZE)
	caption.add_theme_color_override("font_color", Design.PALETTE.ink if secondary else Color.WHITE)
	caption.add_theme_color_override("font_hover_color", Color.WHITE)
	caption.add_theme_color_override("font_pressed_color", Color.WHITE)
	caption.add_theme_color_override("font_focus_color", Color.WHITE)
	caption.add_theme_color_override("font_disabled_color", Color.WHITE)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center_caption:
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 8
		glyph.offset_top = -Design.ACTION_ICON_SIZE / 2.0
		glyph.offset_right = 8 + Design.ACTION_ICON_SIZE
		glyph.offset_bottom = Design.ACTION_ICON_SIZE / 2.0
		surface.add_child(glyph)
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caption.offset_left = Design.ACTION_ICON_SIZE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		surface.add_child(caption)
	else:
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		surface.add_child(center)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.ACTION_GAP)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(row)
		row.add_child(glyph)
		row.add_child(caption)
	Motion.bind_button(self, surface)
	set_content(label_az, action_icon)

func set_content(label: String, texture: Texture2D) -> void:
	label_az = label
	action_icon = texture
	caption.text = label
	glyph.texture = texture
	accessibility_name = label

func _draw_surface() -> void:
	var state := "normal"
	match get_draw_mode():
		DRAW_PRESSED: state = "pressed"
		DRAW_HOVER, DRAW_HOVER_PRESSED: state = "hover"
		DRAW_DISABLED: state = "disabled"
	if emerald:
		_draw_table_action(state)
		return
	var style := Design.pearl_panel(state) if secondary or disabled else Design.action_panel(state)
	var ink: Color = Design.PALETTE.ink if secondary or disabled else Color.WHITE
	if caption.get_theme_color("font_color") != ink:
		caption.add_theme_color_override("font_color", ink)
	glyph.modulate.a = 0.55 if disabled else 1.0
	surface.draw_style_box(style, Rect2(Vector2.ZERO, surface.size))
	surface.draw_line(Vector2(16, 2), Vector2(surface.size.x - 16, 2), Color(Color.WHITE, 0.35), 1.5)

func _draw_table_action(state: String) -> void:
	var quiet := secondary or disabled
	var style: StyleBox = Design.ThemeKit.emerald_surface() if quiet else Design.ThemeKit.champagne(22, state == "pressed")
	var ink: Color = Design.E.muted if disabled else (Design.E.text if secondary else Design.E.ink)
	if Design.ThemeKit.themed() and secondary and not disabled:
		style.bg_color = Design.ThemeKit.tokens.secondary
		ink = Design.ThemeKit.tokens.on_secondary
	if caption.get_theme_color("font_color") != ink:
		caption.add_theme_color_override("font_color", ink)
	glyph.material.set_shader_parameter("icon_ink", ink if Design.ThemeKit.themed() else (Design.E.accent if quiet else Design.E.ink))
	glyph.modulate.a = 0.65 if disabled else 1.0
	surface.draw_style_box(style, Rect2(Vector2.ZERO, surface.size))
	var strength := 0.36 if state == "hover" else 0.21
	surface.draw_line(Vector2(16, 2), Vector2(surface.size.x - 16, 2), Color(Design.E.rim, strength), 1.5)
