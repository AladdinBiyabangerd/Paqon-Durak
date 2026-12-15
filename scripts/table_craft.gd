extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const JADE = preload("res://assets/craft/bevel-jade.svg")
const GOLD = preload("res://assets/craft/bevel-gold.svg")
const BITO = preload("res://assets/craft/bito-inlay.svg")
const ICONS := {
	"EXIT": preload("res://assets/craft/exit.svg"),
	"SOUND": preload("res://assets/craft/sound.svg"),
	"MUTE": preload("res://assets/craft/mute.svg"),
	"RULES": preload("res://assets/craft/rules.svg"),
	"CHAT": preload("res://assets/craft/chat.svg"),
	"CHIP": preload("res://assets/craft/chip.svg"),
	"YOU": preload("res://assets/craft/you.svg"),
	"OPPONENT": preload("res://assets/craft/rival.svg")
}

static var boxes: Dictionary = {}

static func panel(gold: bool, state: String = "normal") -> StyleBoxTexture:
	var key := state + str(gold)
	if boxes.has(key):
		return boxes[key]
	var style := StyleBoxTexture.new()
	style.texture = GOLD if gold else JADE
	var tint: Color = Design.CHROME_TINTS[state]
	style.modulate_color = tint
	style.texture_margin_left = 21
	style.texture_margin_right = 21
	style.texture_margin_top = 20
	style.texture_margin_bottom = 22
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 0.0)
	boxes[key] = style
	return style

static func draw_timer_pill(canvas: Node2D, rect: Rect2) -> void:
	# Scale the full-height bevel so the opposing nine-patch borders fit inside the pill.
	var factor := rect.size.y / GOLD.get_height()
	canvas.draw_set_transform(rect.position, 0.0, Vector2.ONE * factor)
	canvas.draw_style_box(panel(true), Rect2(Vector2.ZERO, rect.size / factor))
	canvas.draw_set_transform(Vector2.ZERO)

static func icon(canvas: CanvasItem, key: String, center: Vector2, size: float) -> void:
	var extent := Vector2.ONE * size
	canvas.draw_texture_rect(ICONS[key], Rect2(center - extent / 2.0, extent), false)
