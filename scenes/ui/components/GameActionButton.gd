extends Button

const Design = preload("res://scripts/table_theme.gd")

@export var label_az := ""
@export var action_icon: Texture2D
var surface := Control.new()
var glyph := TextureRect.new()
var caption := Label.new()
var press_tween: Tween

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
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.ACTION_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	glyph.custom_minimum_size = Vector2.ONE * Design.ACTION_ICON_SIZE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)
	caption.add_theme_font_size_override("font_size", Design.ACTION_FONT_SIZE)
	caption.add_theme_color_override("font_color", Color.WHITE)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption)
	button_down.connect(_press.bind(0.95))
	button_up.connect(_press.bind(1.0))
	resized.connect(func(): surface.pivot_offset = size / 2.0)
	set_content(label_az, icon)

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
	surface.draw_style_box(Design.action_panel(state), Rect2(Vector2.ZERO, surface.size))

func _press(scale_factor: float) -> void:
	if press_tween:
		press_tween.kill()
	press_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	press_tween.tween_property(surface, "scale", Vector2.ONE * scale_factor, 0.1)
