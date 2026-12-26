extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const DESIGNS := {
	"scene_goygol": preload("res://assets/styles/scene_goygol.png"),
	"scene_seki": preload("res://assets/styles/scene_seki.png"),
	"scene_istanbul": preload("res://assets/styles/scene_istanbul.png"),
	"scene_venesiya": preload("res://assets/styles/scene_venesiya.png"),
	"back_goygol": preload("res://assets/styles/back_goygol.png"),
	"back_seki": preload("res://assets/styles/back_seki.png"),
	"back_istanbul": preload("res://assets/styles/back_istanbul.png"),
	"back_venesiya": preload("res://assets/styles/back_venesiya.png"),
}
static var equipped := {}
static var deadline := 0

static func update(profile: Dictionary) -> void:
	equipped = profile.get("shop", {}).get("equipped", {}).duplicate()
	var seconds := int(profile.get("vip_until", 0)) - int(profile.get("server_time", 0))
	deadline = Time.get_ticks_msec() + maxi(0, seconds) * 1000 if profile.get("vip", false) else 0

static func vip() -> bool:
	return deadline > Time.get_ticks_msec()

static func choice(slot: String) -> String:
	var item := str(equipped.get(slot, ""))
	if item.ends_with("_royal") and not vip():
		return ""
	return item

static func ornament(canvas: CanvasItem, center: Vector2, radius: float, item: String) -> void:
	if item.is_empty():
		return
	var royal := item.ends_with("_royal")
	var count := 12 if royal else 8
	var points := PackedVector2Array()
	for i in count * 2 + 1:
		var direction := Vector2.UP.rotated(PI * i / count)
		points.append(center + direction * radius * (1.0 if i % 2 == 0 else 0.62))
	var ink := Design.PAPER_EDGE if royal else Design.CARD_BACK
	canvas.draw_colored_polygon(points.slice(0, count * 2), ink)
	canvas.draw_polyline(points, Design.PAPER, 1.5, true)
	canvas.draw_circle(center, radius * 0.36, Design.CARD_BACK_SHADE, true, -1, true)
	canvas.draw_circle(center, radius * 0.20, Design.PAPER_EDGE, true, -1, true)

static func table(canvas: CanvasItem) -> void:
	var item := choice("table")
	if item.is_empty():
		return
	for i in 16:
		var pos := Design.VELVET_TABLE_CENTER + Vector2.RIGHT.rotated(i * TAU / 16) * Design.VELVET_TABLE_RADII * 0.88
		ornament(canvas, pos, 8, item)
