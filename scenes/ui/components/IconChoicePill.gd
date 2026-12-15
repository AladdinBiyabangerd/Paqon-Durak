extends Button

const Design = preload("res://scripts/table_theme.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")

var surface := Control.new()
var glyph := TextureRect.new()
var caption := Label.new()
var press_tween: Tween
var stacked := false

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
	row.add_child(glyph)
	caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	caption.add_theme_color_override("font_color", LobbyTheme.Palette.ink)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	resized.connect(func(): surface.pivot_offset = size / 2.0)
	button_down.connect(_press.bind(0.95))
	button_up.connect(_press.bind(1.0))
	toggled.connect(func(_pressed: bool): surface.queue_redraw())
	accessibility_name = caption.text

func set_choice(label: String, icon: Texture2D, selected: bool, stacked := false) -> void:
	self.stacked = stacked
	caption.text = label
	glyph.texture = icon
	accessibility_name = label
	set_pressed_no_signal(selected)
	custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT + (Design.LOBBY_GAP if stacked else 0)
	queue_redraw()

func _draw_surface() -> void:
	var fill: Color = LobbyTheme.Palette.option
	if disabled:
		fill = LobbyTheme.Palette.chrome
	elif button_pressed:
		fill = LobbyTheme.Palette.tint
	var style := LobbyTheme.raised(fill, LobbyTheme.CONTROL_RADIUS)
	if button_pressed:
		style.border_color = LobbyTheme.Palette.accent
		caption.add_theme_color_override("font_color", LobbyTheme.Palette.brand)
	else:
		caption.add_theme_color_override("font_color", LobbyTheme.Palette.ink)
	surface.draw_style_box(style, Rect2(Vector2.ZERO, surface.size))
	surface.draw_line(Vector2(12, 1), Vector2(surface.size.x - 12, 1), Color(1, 1, 1, 0.68), 1.0, true)

func _press(scale_factor: float) -> void:
	if press_tween:
		press_tween.kill()
	press_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	press_tween.tween_property(surface, "scale", Vector2.ONE * scale_factor, 0.1)
