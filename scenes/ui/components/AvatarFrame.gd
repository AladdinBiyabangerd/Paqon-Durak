extends Control

const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const YOU = preload("res://assets/craft/you.svg")
const RIVAL = preload("res://assets/craft/rival.svg")
const CITIES := {
	"frame_goygol": Design.READY_GREEN, "frame_seki": Design.RED_CARD,
	"frame_istanbul": Design.CARD_BACK_SHADE, "frame_venesiya": Design.CARD_BACK_LIGHT,
}
@export var is_local := false

func _draw() -> void:
	draw_frame(self, Rect2(Vector2.ZERO, size), is_local)

static func draw_frame(canvas: CanvasItem, rect: Rect2, local_player: bool) -> void:
	canvas.draw_style_box(Design.pearl_panel(), rect)
	var icon: Texture2D = YOU if local_player else RIVAL
	canvas.draw_texture_rect(icon, rect.grow(-4), false, Color("#4F46E5"))

	if local_player:
		decorate(canvas, rect.get_center(), rect.size.x / 2)

static func attach(portrait: Control, radius: float) -> void:
	var overlay := Control.new()
	overlay.name = "EquippedFrame"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(func(): decorate(overlay, overlay.size * 0.5, radius))
	MemberStyle.request(MemberStyle.choice("frame"), overlay.queue_redraw)

static func decorate(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	draw_style(canvas, center, radius, MemberStyle.choice("frame"))

static func draw_style(canvas: CanvasItem, center: Vector2, radius: float, item: String) -> void:
	if item.is_empty():
		return
	if item.begins_with("frame_custom_"):
		if MemberStyle.DESIGNS.has(item):
			canvas.draw_texture_rect(MemberStyle.DESIGNS[item], Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
		return
	if item not in CITIES:
		var ink := Design.PAPER_EDGE if item.ends_with("_royal") else Design.CARD_BACK_SHADE
		canvas.draw_arc(center, radius, 0, TAU, 48, ink, 2.5, true)
		MemberStyle.ornament(canvas, center + Vector2.UP * radius, 7, item)
		return
	var rim: Color = CITIES[item]
	canvas.draw_arc(center, radius, 0, TAU, 64, Design.PAPER, 6, true)
	canvas.draw_arc(center, radius, 0, TAU, 64, rim, 4, true)
	match item:
		"frame_goygol":
			# Twin ripples with pearl drops.
			for i in 8:
				var axis := Vector2.UP.rotated(i * TAU / 8)
				canvas.draw_circle(center + axis * radius, 1.5, Design.PAPER, true, -1, true)
			for side in [-1, 1]:
				var start: float = side * PI / 2 - PI / 4
				canvas.draw_arc(center, radius + 4, start, start + PI / 2, 18, rim, 2, true)
		"frame_seki":
			for i in 12:
				_gem(canvas, center, radius, i * TAU / 12, Design.PAPER_EDGE if i % 2 else Design.PAPER)
		"frame_istanbul":
			var top := center + Vector2.UP * radius
			canvas.draw_circle(top, 7, rim, true, -1, true)
			canvas.draw_circle(top, 5, Design.PAPER, true, -1, true)
			canvas.draw_circle(top + Vector2(2, -1), 4, rim, true, -1, true)
			for side in [-1, 1]:
				_gem(canvas, center, radius, side * PI / 4, Design.PAPER_EDGE)
		"frame_venesiya":
			for i in 4:
				var angle := i * TAU / 4
				canvas.draw_arc(center, radius + 3, angle + 0.12, angle + PI / 2 - 0.12, 18, Design.PAPER_EDGE, 2, true)
				_gem(canvas, center, radius + 1, angle, Design.PAPER_EDGE)

static func _gem(canvas: CanvasItem, center: Vector2, radius: float, angle: float, color: Color) -> void:
	var axis := Vector2.UP.rotated(angle)
	var at := center + axis * radius
	var wing := axis.orthogonal() * 2.5
	var tip := axis * 4
	var points := PackedVector2Array([at + tip, at + wing, at - tip, at - wing])
	canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	canvas.draw_polyline(points, Design.CARD_BACK_SHADE, 1, true)
