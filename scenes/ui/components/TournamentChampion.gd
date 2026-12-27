extends Control

const TreeView = preload("res://scenes/ui/components/TournamentTree.gd")
const P = preload("res://scripts/lobby_theme.gd").Palette
const Design = preload("res://scripts/table_theme.gd")
const Frame = preload("res://assets/lobby/champion.png")
const Diamond = preload("res://assets/lobby/almaz.svg")

var face: Texture2D
var bold: Font
var prize: int
var labels: Array[String] = []
var elapsed := 0.0

func configure(ui, amount: int, since_win: float) -> void:
	name = "Champion"
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 470
	size_flags_vertical = SIZE_EXPAND_FILL
	face = ui.portrait.face if ui.portrait.face else ui.Art.portrait(0)
	bold = ui._bold
	prize = amount
	var count := int(ui.cup.event.get("required_players",8))
	var rounds := roundi(log(nearest_po2(count)) / log(2))
	for i in rounds:
		labels.append(ui.cup.round_name(count,i+1,(rounds-i)>2))
	accessibility_name = tr("CUP_CHAMPION") % (tr("DIAMOND_COUNT") % str(prize))
	elapsed = 2.0 if ui.reduced_motion else since_win
	set_process(elapsed < 2.0)

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if elapsed >= 2:
		set_process(false)

func _draw() -> void:
	var extent := minf(size.x * 0.84, size.y * 0.53)
	var center := Vector2(size.x * 0.5, size.y * 0.31)
	_rays(center)
	_confetti()
	var scale_in := ease(minf(1, elapsed / 0.48), 0.32)
	var portrait := center + Vector2.DOWN * extent * 0.162
	_square(face, portrait, extent * 0.53)
	_square(Frame, center - Vector2.DOWN * (1 - scale_in) * 60, extent, Color(P.panel, scale_in))
	_center_text(tr("CUP_WON"), size * Vector2(0.5,0.635), 46, size.x, P.brand)
	_reward(size * Vector2(0.5,0.735))
	_stages()

func _square(texture: Texture2D, center: Vector2, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(texture, Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side), false, tint)

func _center_text(value: String, point: Vector2, height: int, width: float, color: Color) -> void:
	while height > 13 and bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > width:
		height -= 1
	var baseline := (bold.get_ascent(height) - bold.get_descent(height)) / 2
	draw_string(bold, point + Vector2(-width / 2, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, width, height, color)

func _reward(center: Vector2) -> void:
	var amount := roundi(prize * ease(minf(1, elapsed / 0.85), 0.38))
	var value := "+" + tr("DIAMOND_COUNT") % str(amount)
	var width := minf(size.x - 58, bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x + 4)
	_square(Diamond, center - Vector2(width / 2 + 6, 0), 44)
	_center_text(value, center + Vector2(26, 0), 36, width, P.deep)

func _stages() -> void:
	var y := size.y * 0.89
	var width := size.x / labels.size()
	draw_line(Vector2(width / 2,y),Vector2(size.x - width / 2,y), Design.READY_GREEN, 3, true)
	for i in labels.size():
		var pos := Vector2(width * (i + 0.5), y)
		draw_circle(pos, 22, P.gold, true, -1, true)
		TreeView.check(self, pos, 18)
		_center_text(labels[i], pos + Vector2.DOWN * 37, Design.SHELL_BODY_SIZE, width - 4, P.brand)

func _rays(center: Vector2) -> void:
	for i in 18:
		var angle := i * TAU / 18
		var reach := minf(size.x * 0.64, size.y * 0.41)
		var points := PackedVector2Array([center, center + Vector2.from_angle(angle) * reach,
			center + Vector2.from_angle(angle + 0.17) * reach])
		draw_polygon(points, PackedColorArray([Color(P.bright,0.24),Color(P.bright,0),Color(P.bright,0)]))

func _confetti() -> void:
	for i in 28:
		var x := 0.04 + fmod(i * 0.618, 1.0) * 0.92
		var y := fmod(i * 0.391 + elapsed * 0.24, 1.0) * 0.59
		if x > 0.19 and x < 0.81 and y > 0.08:
			continue
		var p := size * Vector2(x,y)
		var angle := i * 2.37 + elapsed * 3
		var ink: Color = [P.gold, P.accent, P.bright][i % 3]
		draw_polyline([p, p + Vector2.from_angle(angle) * 6, p + Vector2.from_angle(angle + 0.36) * 11], ink, 4, true)
