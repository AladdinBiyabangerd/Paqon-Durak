extends Control

const ThemeTokens = preload("res://scripts/lobby_theme.gd")
static var E = ThemeTokens.Emerald
const Design = preload("res://scripts/table_theme.gd")
const HEADER := 32
var column_gap := 28

var faces: Array[Texture2D] = []
var winners: Array = []
var mine := -1
var leaves: Array = []
var levels := 0
var bold: Font
var progress := 1.0
var previous: Array = []
var headings: Array[String] = []
var labels: Array[String] = []
var preview := false
var header_offset := 0
var normal := ThemeTokens.box(E.bg, ThemeTokens.CONTROL_RADIUS / 2)
var selected := ThemeTokens.box(E.selected, ThemeTokens.CONTROL_RADIUS / 2)

func _layout(ui) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	bold = ui._bold
	levels = roundi(log(maxi(2,leaves.size())) / log(2))
	if levels > 4:
		column_gap = Design.LOBBY_GAP + ThemeTokens.CONTROL_PADDING
	for i in levels:
		var title: String = ui.cup.round_name(leaves.size(), i + 1, levels - i >= 3)
		if levels > 4 and i + 1 < levels:
			title = "1/%d" % (leaves.size() >> (i + 1))
		headings.append(title)
	normal.set_border_width_all(1)
	normal.border_color = E.edge
	selected.set_border_width_all(1)
	selected.border_color = E.rim
	selected.shadow_color = E.shadow
	selected.shadow_size = 4
	var pitch := 23 if preview else 26
	custom_minimum_size = Vector2(0, HEADER + pitch * leaves.size())

func preview_seats(ui, total: int) -> void:
	preview = true
	leaves = range(nearest_po2(total))
	winners.resize(leaves.size())
	winners.fill(-1)
	# Registration shows the seats only. No results are assigned until the draw.
	for i in leaves.size():
		var seat := ceili((i + 1) * float(total) / leaves.size())
		if seat == labels.size():
			leaves[i] = -2
		else:
			leaves[i] = labels.size()
			labels.append(tr("LOBBY_SEAT") % seat)
	_layout(ui)
	accessibility_name = tr("CUP_TREE") + " · " + ", ".join(headings)

func configure(ui, bracket: Dictionary, last: Array) -> void:
	name = "TournamentTree"
	mine = int(bracket.self)
	winners = bracket.winners
	leaves = bracket.get("leaves", range(winners.size()))
	_layout(ui)
	previous = last
	for player in bracket.players:
		faces.append(ui.portrait.remote(player))
		labels.append(tr("LOBBY_SEAT") % faces.size())
	if mine >= 0 and mine < faces.size():
		if ui.portrait.face:
			faces[mine] = ui.portrait.face
		labels[mine] = ui._name.text if not ui._name.text.is_empty() else tr("YOU")
	accessibility_name = tr("CUP_TREE") + " · " + tr("YOU") + " " + str(mine + 1)
	if not ui.reduced_motion and previous != winners:
		progress = 0.0
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(_animate, 0.0, 1.0, 0.48)

func follow_player(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(value: float):
		header_offset = roundi(value)
		queue_redraw())
	var index := leaves.find(mine)
	if index < 0:
		return
	var pitch := (custom_minimum_size.y - HEADER) / leaves.size()
	scroll.set_deferred("scroll_vertical", maxi(0, roundi(index * pitch) - Design.SHELL_NAV_HEIGHT))

func _animate(value: float) -> void:
	progress = value
	queue_redraw()

func _player(node: int) -> int:
	return int(leaves[node - leaves.size()]) if node >= leaves.size() else int(winners[node])

# Heap nodes 2 and 3 are the finalists. Node 1 is the eventual champion.
func _point(node: int) -> Vector2:
	var level := floori(log(node) / log(2) + 0.001)
	var count := 1 << level
	return Vector2((levels - level + 0.5) * (size.x + column_gap) / levels - column_gap * 0.5,
		HEADER + (node - count + 0.5) * (size.y - HEADER) / count)

func _draw() -> void:
	if winners.size() != leaves.size() or leaves.size() < 2:
		return
	var width := (size.x + column_gap) / levels - column_gap
	for highlighted in [false, true]:
		for node in range(4, leaves.size() * 2):
			var ours := mine >= 0 and _player(node) == mine
			if ours != highlighted:
				continue
			var a := _point(node)
			var b := _point(node >> 1)
			var x := (a.x + b.x) * 0.5
			var end := Vector2(x,b.y) if ours and _player(node >> 1) != mine else b
			draw_polyline([a, Vector2(x,a.y), Vector2(x,b.y), end], E.rim if ours else E.edge, 3.5 if ours else 2, true)
	var height := minf(36, (size.y - HEADER) / leaves.size() - 3)
	for node in range(leaves.size() * 2 - 1, 1, -1):
		_draw_player(node, Vector2(width, height))
	if header_offset > 0:
		draw_rect(Rect2(0, header_offset, size.x, HEADER), E.panel)
	for i in levels:
		_text(headings[i], Vector2(_point(leaves.size() >> i).x, header_offset + HEADER * 0.4), E.accent, width)

func _draw_player(node: int, extent: Vector2) -> void:
	var index := _player(node)
	var pos := _point(node)
	var known := index >= 0 and index < labels.size()
	if known and node < leaves.size() and progress < 1 and (previous.size() <= node or int(previous[node]) != index):
		var child := node * 2
		pos = _point(child if _player(child) == index else child + 1).lerp(pos, progress)
		extent *= lerpf(0.55, 1.0, progress)
	var ours := known and index == mine
	draw_style_box(selected if ours else normal, Rect2(pos - extent / 2, extent))
	var label := labels[index] if known else ("×" if index == -2 else "—")
	var available := extent.x - 6
	if known and levels > 4:
		label = tr("YOU") if ours else "#%d" % (index + 1)
	elif known and not preview:
		var radius := minf(12, (extent.y - 6) * 0.5)
		var avatar := pos + Vector2.LEFT * (available * 0.5 - radius - 2)
		draw_circle(avatar, radius + 1, E.gold, true, -1, true)
		draw_texture_rect(faces[index], Rect2(avatar - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
		pos.x += radius + 3
		available -= radius * 2 + 6
		if not ours and available < 48:
			label = "#%d" % (index + 1)
	_text(label, pos, E.text if known else E.muted, available)

func _text(value: String, center: Vector2, ink: Color, width: float) -> void:
	var height := Design.SHELL_BODY_SIZE
	while height > 14 and bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > width:
		height -= 1
	if bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > width:
		var short := value.left(14)
		while short.length() > 0 and bold.get_string_size(short + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > width:
			short = short.left(-1)
		value = short + "…"
	var baseline := (bold.get_ascent(height) - bold.get_descent(height)) * 0.5
	draw_string(bold, center + Vector2(-width / 2, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, width, height, ink)

static func check(canvas: Control, pos: Vector2, radius: float) -> void:
	canvas.draw_circle(pos, radius + 2, E.text, true, -1, true)
	canvas.draw_circle(pos, radius, Design.READY_GREEN, true, -1, true)
	canvas.draw_polyline([pos + Vector2(-0.5,0) * radius, pos + Vector2(-0.12,0.38) * radius,
		pos + Vector2(0.55,-0.36) * radius], E.text, radius * 0.22, true)
