extends Control

const ThemeTokens = preload("res://scripts/lobby_theme.gd")
const P = ThemeTokens.Palette
const Design = preload("res://scripts/table_theme.gd")
const Trophy = preload("res://assets/lobby/tournament_cup.svg")

var faces: Array[Texture2D] = []
var winners: Array = []
var mine := -1
var leaves: Array = []
var levels := 0
var bold: Font
var progress := 1.0
var previous: Array = []

func configure(ui, bracket: Dictionary, last: Array) -> void:
	name = "TournamentTree"
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	bold = ui._bold
	mine = int(bracket.self)
	winners = bracket.winners
	leaves = bracket.get("leaves", range(winners.size()))
	levels = roundi(log(maxi(2,leaves.size())) / log(2))
	custom_minimum_size = Vector2(leaves.size() * 44 if leaves.size() > 16 else 0, 420 if levels == 4 else 88 + levels * 104)
	previous = last
	for player in bracket.players:
		faces.append(ui.portrait.remote(player))
	if mine >= 0 and mine < faces.size() and ui.portrait.face:
		faces[mine] = ui.portrait.face
	accessibility_name = tr("CUP_TREE") + " · " + tr("YOU") + " " + str(mine + 1)
	if not ui.reduced_motion and previous != winners:
		progress = 0.0
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(_animate, 0.0, 1.0, 0.48)

func _animate(value: float) -> void:
	progress = value
	queue_redraw()

func _player(node: int) -> int:
	return int(leaves[node - leaves.size()]) if node >= leaves.size() else int(winners[node])

func _point(node: int) -> Vector2:
	var level := floori(log(node) / log(2) + 0.001)
	var count := 1 << level
	return Vector2((node - count + 0.5) * size.x / count, lerpf(57, size.y - 32, level / float(levels)))

func _draw() -> void:
	if winners.size() != leaves.size() or leaves.size() < 2:
		return
	for highlighted in [false, true]:
		for node in range(2, leaves.size() * 2):
			var ours := _player(node) == mine
			if ours != highlighted:
				continue
			var a := _point(node)
			var b := _point(node >> 1)
			var y := lerpf(a.y, b.y, 0.5)
			var end := Vector2(b.x, y) if ours and _player(node >> 1) != mine else b
			draw_polyline([a, Vector2(a.x,y), Vector2(b.x,y), end], P.accent if ours else P.quiet, 4 if ours else 2.5, true)
	for node in range(leaves.size() * 2 - 1, 1, -1):
		_draw_player(node)
	draw_texture_rect(Trophy, Rect2(_point(1) - Vector2.ONE * 54, Vector2.ONE * 108), false)

func _draw_player(node: int) -> void:
	var index := _player(node)
	var pos := _point(node)
	var columns := 1 << floori(log(node) / log(2) + 0.001)
	var radius := minf(28 if levels >= 4 else 35, size.x / (maxi(4,columns) * 2.55))
	if node >= leaves.size():
		radius = minf(22, size.x / (columns * 2.38))
	if index == -2:
		_text("—",pos,P.nav,Design.SHELL_SECTION_SIZE)
		return
	if index < 0 or index >= faces.size():
		draw_circle(pos, radius, P.option, true, -1, true)
		for i in 16:
			draw_arc(pos, radius, i * TAU / 16, (i + 0.6) * TAU / 16, 5, P.nav, 2, true)
		_text("?", pos, P.muted, 25)
		return
	if node < leaves.size() and progress < 1 and (previous.size() <= node or int(previous[node]) != index):
		var child := node * 2
		pos = _point(child if _player(child) == index else child + 1).lerp(pos, progress)
		radius *= lerpf(0.55, 1.0, progress)
	var ours := index == mine
	if radius < 13:
		draw_circle(pos, radius + 1, P.accent if ours else P.edge, true, -1, true)
		draw_texture_rect(faces[index], Rect2(pos - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
		if ours and _player(node >> 1) != mine:
			var label := Vector2(clampf(pos.x, 29, size.x-29),pos.y + 23)
			draw_style_box(ThemeTokens.box(P.deep, ThemeTokens.CONTROL_RADIUS), Rect2(label - Vector2(29,13), Vector2(58,26)))
			_text(tr("YOU"),label,P.panel,Design.SHELL_META_SIZE)
		return
	draw_circle(pos + Vector2.DOWN * 3, radius + 3, P.shadow, true, -1, true)
	draw_circle(pos, radius + 2, P.accent if ours else P.edge, true, -1, true)
	draw_circle(pos, radius, P.panel, true, -1, true)
	draw_texture_rect(faces[index], Rect2(pos - Vector2.ONE * (radius - 2), Vector2.ONE * (radius - 2) * 2), false)
	if ours and _player(node >> 1) != mine:
		var tag := pos - Vector2(0, radius + 19)
		tag.x = clampf(tag.x,29,size.x-29)
		draw_style_box(ThemeTokens.box(P.deep, ThemeTokens.CONTROL_RADIUS), Rect2(tag - Vector2(29,13), Vector2(58,26)))
		_text(tr("YOU"), tag, P.panel, Design.SHELL_META_SIZE)
		if node < leaves.size():
			check(self, pos + Vector2.ONE * radius * 0.72, minf(13, radius * 0.48))

func _text(value: String, center: Vector2, ink: Color, height: int) -> void:
	var baseline := (bold.get_ascent(height) - bold.get_descent(height)) * 0.5
	draw_string(bold, center + Vector2(-40, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, 80, height, ink)

static func check(canvas: Control, pos: Vector2, radius: float) -> void:
	canvas.draw_circle(pos, radius + 2, P.panel, true, -1, true)
	canvas.draw_circle(pos, radius, Design.READY_GREEN, true, -1, true)
	canvas.draw_polyline([pos + Vector2(-0.5,0) * radius, pos + Vector2(-0.12,0.38) * radius,
		pos + Vector2(0.55,-0.36) * radius], P.panel, radius * 0.22, true)
