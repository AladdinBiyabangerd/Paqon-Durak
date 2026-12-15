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
