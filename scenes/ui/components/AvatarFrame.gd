extends Control

const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const YOU = preload("res://assets/craft/you.svg")
const RIVAL = preload("res://assets/craft/rival.svg")
@export var is_local := false

func _draw() -> void:
	draw_frame(self, Rect2(Vector2.ZERO, size), is_local)

static func draw_frame(canvas: CanvasItem, rect: Rect2, local_player: bool) -> void:
	canvas.draw_style_box(Design.pearl_panel(), rect)
	var icon: Texture2D = YOU if local_player else RIVAL
	canvas.draw_texture_rect(icon, rect.grow(-4), false, Color("#4F46E5"))

	if local_player:
		decorate(canvas, rect.get_center(), rect.size.x / 2)

static func decorate(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	var item := MemberStyle.choice("frame")
	if item.is_empty():
		return
	var ink := Design.PAPER_EDGE if item.ends_with("_royal") else Design.CARD_BACK_SHADE
	canvas.draw_arc(center, radius, 0, TAU, 48, ink, 2.5, true)
	MemberStyle.ornament(canvas, center + Vector2.UP * radius, 7, item)
