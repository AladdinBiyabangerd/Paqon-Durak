extends Control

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
