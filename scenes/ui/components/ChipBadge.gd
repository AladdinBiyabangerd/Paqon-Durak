extends Control

const Design = preload("res://scripts/table_theme.gd")
const COIN = preload("res://assets/craft/chip.svg")
@export var value := 0

func _draw() -> void:
	draw_badge(self, Rect2(Vector2.ZERO, size), value)

static func draw_badge(canvas: CanvasItem, rect: Rect2, amount: int) -> void:
	canvas.draw_style_box(Design.pearl_panel(), rect)
	canvas.draw_texture_rect(COIN, Rect2(rect.position + Vector2(7, (rect.size.y-20)/2), Vector2(20,20)), false, Color("#F59E0B"))
	canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(33, rect.size.y*0.66), str(amount), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#0F172A"))
