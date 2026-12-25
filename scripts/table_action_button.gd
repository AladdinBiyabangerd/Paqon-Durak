extends Button

const Design = preload("res://scripts/table_theme.gd")
const Craft = preload("res://scripts/table_craft.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")
const DISPLAY_FONT = preload("res://assets/Fraunces.ttf")

var face := Control.new()
var glyph := TextureRect.new()
var caption := Label.new()
var press_motion: Tween

func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style, empty)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.draw.connect(_draw_face)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var padding := MarginContainer.new()
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right"]:
		padding.add_theme_constant_override(side, Design.ACTION_PADDING)
	center.add_child(padding)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Design.ACTION_GAP)
	padding.add_child(row)
	glyph.custom_minimum_size = Vector2.ONE * Design.ACTION_ICON_SIZE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	IconContrast.apply(glyph, Color.WHITE)
	row.add_child(glyph)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", DISPLAY_FONT)
	caption.add_theme_font_size_override("font_size", Design.ACTION_FONT_SIZE)
	row.add_child(caption)

	draw.connect(face.queue_redraw)
	button_down.connect(_animate_press.bind(Design.ACTION_PRESS_SCALE))
	button_up.connect(_animate_press.bind(1.0))
	visibility_changed.connect(_reset_press)
	resized.connect(_center_pivot)

func set_content(label: String, texture: Texture2D) -> void:
	caption.text = label
	glyph.texture = texture
	accessibility_name = label
	face.queue_redraw()

func _draw_face() -> void:
	var style := "normal"
	match get_draw_mode():
		DRAW_PRESSED: style = "pressed"
		DRAW_HOVER, DRAW_HOVER_PRESSED: style = "hover"
		DRAW_DISABLED: style = "disabled"
	face.draw_style_box(Craft.panel(true, style), Rect2(Vector2.ZERO, face.size))
	var ink: Color = Color.WHITE if not disabled else Design.PALETTE.muted
	glyph.self_modulate = ink
	caption.self_modulate = ink

func _center_pivot() -> void:
	face.pivot_offset = size / 2.0

func _animate_press(factor: float) -> void:
	if press_motion:
		press_motion.kill()
	press_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	press_motion.tween_property(face, "scale", Vector2.ONE * factor, 0.08 if factor < 1.0 else 0.12)

func _reset_press() -> void:
	if press_motion:
		press_motion.kill()
	face.scale = Vector2.ONE
