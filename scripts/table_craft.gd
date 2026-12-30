extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const BITO = preload("res://assets/craft/bito-inlay.svg")
const ICONS := {
	"EXIT": preload("res://assets/craft/exit.svg"),
	"SOUND": preload("res://assets/craft/sound.svg"),
	"MUTE": preload("res://assets/craft/mute.svg"),
	"RULES": preload("res://assets/craft/rules.svg"),
	"CHAT": preload("res://assets/craft/chat.svg"),
	"CHIP": preload("res://assets/craft/chip.svg"),
	"YOU": preload("res://assets/craft/you.svg"),
	"OPPONENT": preload("res://assets/craft/rival.svg"),
	"DECK": preload("res://assets/rule-cards.svg")
}

static var boxes: Dictionary = {}

static func panel(_primary: bool, state: String = "normal") -> StyleBoxFlat:
	var key := state + str(_primary)
	if boxes.has(key):
		return boxes[key]
	var style := Design.action_panel(state) if _primary else Design.pearl_panel(state)
	boxes[key] = style
	return style

static func draw_panel(canvas: CanvasItem, rect: Rect2, primary := false, state := "normal") -> void:
	var style := panel(primary, state)
	canvas.draw_style_box(style, rect)
	var highlight := Color(1, 1, 1, 0.32 if primary else 0.68)
	canvas.draw_line(rect.position + Vector2(12, 1), rect.position + Vector2(rect.size.x - 12, 1), highlight, 1.0, true)

static func draw_timer_pill(canvas: Node2D, rect: Rect2) -> void:
	canvas.draw_style_box(Design.pearl_panel(), rect)

static func icon(canvas: CanvasItem, key: String, center: Vector2, size: float) -> void:
	var extent := Vector2.ONE * size
	canvas.draw_texture_rect(ICONS[key], Rect2(center - extent / 2.0, extent), false)

static func style_tool(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := Design.hud(state == "pressed")
		if state == "hover":
			style.bg_color = Design.E.panel
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("focus", Design.ThemeKit.emerald_focus())
	if button.has_node("Face"):
		preload("res://scenes/ui/components/IconContrast.gd").apply(button.get_node("Face"), Design.E.text)

static func prepare_tool(button: Button, chat: bool) -> void:
	style_tool(button)
	var glyph := TextureRect.new()
	glyph.name = "Face"
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glyph)
	preload("res://scenes/ui/components/IconContrast.gd").apply(glyph, Design.E.text)
	if chat:
		button.add_theme_font_size_override("font_size", Design.TIMER_FONT_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Design.E.text)

static func set_tool_icon(button: Button, texture: Texture2D, extent: float) -> void:
	var glyph: TextureRect = button.get_node("Face")
	glyph.texture = texture
	glyph.size = Vector2.ONE * extent
	glyph.position = (button.size - glyph.size) / 2.0
	if not button.text.is_empty():
		var label_width := button.get_theme_font("font").get_string_size(button.text, 0, -1, Design.TIMER_FONT_SIZE).x
		var inset := roundi((button.size.x - label_width - Design.ACTION_ICON_SIZE - Design.ACTION_GAP) / 2.0)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style := button.get_theme_stylebox(state)
			if style.content_margin_right != inset:
				style.content_margin_right = inset
		glyph.position.x = inset + (Design.ACTION_ICON_SIZE - extent) / 2
