extends RefCounted

# Only a live online hand uses this layout. The lobby, rematch, results and
# practice retain their own seat sizes and positions.
const D = preload("res://scripts/table_theme.gd")
const Game = preload("res://scripts/online_match.gd")
const Hud = preload("res://scripts/terrace_hud.gd")
const Radius = D.MATCH_SEAT_RADIUS

var notices := {}
var flashes := {}
var paths := {}

func reset() -> void:
	notices.clear()
	flashes.clear()

static func _step(board, rivals: int) -> float:
	return minf(D.MATCH_SEAT_STEP, (board.hand_width - D.LOBBY_GAP * 2 + D.MATCH_SEAT_GAP) / rivals)

static func bounds(board, index: int) -> Rect2:
	var game: Game = board.state
	if index == game.seat:
		var center := Vector2(D.WIDTH / 2, D.TOOLBAR_Y + board.extra_height)
		return Rect2(center - D.MATCH_SELF_SIZE / 2, D.MATCH_SELF_SIZE)
	var rivals := maxi(1, game.seats.size() - int(game.seat >= 0))
	var order := index if game.seat < 0 else posmod(index - game.seat - 1, game.seats.size())
	var step := _step(board, rivals)
	var at := Vector2(D.WIDTH / 2 + (order - (rivals - 1) * 0.5) * step, D.MATCH_SEAT_Y)
	var size := Vector2(minf(D.MATCH_SEAT_MAX, step - D.MATCH_SEAT_GAP), D.MATCH_SEAT_HEIGHT)
	return Rect2(at - size / 2, size)

static func role(game: Game, view: Dictionary) -> String:
	if view.role == "defender":
		return "HUD_DEFEND"
	if game.attacking_seat() == int(view.seat):
		return "HUD_ATTACK"
	return ""

static func description(board, view: Dictionary) -> String:
	var game: Game = board.state
	var words := PackedStringArray([board.tr("COUNT") % int(view.card_count)])
	var status := role(game, view)
	if not status.is_empty():
		words.append(board.tr(status))
	if int(view.seat) == game.active_seat:
		words.append(board.tr("HUD_TURN"))
	elif int(view.seat) == game.seat and not game.legal.is_empty():
		words.append(board.tr("HUD_ADD"))
	if view.get("passed", false):
		words.append(board.tr("PASS"))
	if view.role == "finished":
		words.append(board.tr("ONLINE_FINISHED"))
	if view.role == "defender" and game.picking_up():
		words.append(board.tr("HUD_TAKING"))
	if view.get("disconnect_deadline_ms", 0) > 0:
		words.append(board.tr("ONLINE_DISCONNECT"))
	return " · ".join(words)

func receive(game: Game, previous: Array, old_center: Array, now: int, initial: bool) -> void:
	if initial or game.center.is_empty() or not game.in_play() or (not old_center.is_empty() and game.center[0] != old_center[0]):
		reset()
	if not game.in_play():
		return
	for view in game.seats:
		var i := int(view.seat)
		var prior: Dictionary = previous[i] if not initial and i < previous.size() else {}
		if view.get("passed", false):
			if not prior.get("passed", false):
				notices[i] = {"key":"PASS", "end":now + D.MATCH_NOTICE_MS}
		elif view.role == "defender" and game.picking_up():
			if initial or not notices.has(i) or notices[i].key != "HUD_TAKING":
				notices[i] = {"key":"HUD_TAKING", "end":now + D.MATCH_NOTICE_MS}
		else:
			notices.erase(i)
	if initial:
		return
	for slot in range(2, mini(game.center.size(), game.sources.size()), 2):
		if not game.center[slot].is_empty() and game.center[slot] not in old_center:
			flashes[int(game.sources[slot])] = now + D.MATCH_HIGHLIGHT_MS

static func _color(key: String) -> Color:
	return D.MATCH_DEFENSE if key == "HUD_DEFEND" else D.MATCH_ATTACK

static func _label(board, label: String, at: Vector2, width: float) -> void:
	var font: Font = board.font
	var point := D.SHELL_META_SIZE
	while point > 14 and font.get_string_size(label, 0, -1, point).x > width:
		point -= 1
	if font.get_string_size(label, 0, -1, point).x > width:
		while label.length() > 1 and font.get_string_size(label + "…", 0, -1, point).x > width:
			label = label.left(-1)
		label += "…"
	var baseline := at + Vector2(-width / 2, (font.get_ascent(point) - font.get_descent(point)) / 2)
	board.draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, width, point, D.INK_CARD)

static func _badge(layer: Node2D, board, text: String, at: Vector2, ink: Color, point: int) -> void:
	var w: float = maxf(23, board.font.get_string_size(text, 0, -1, point).x + 10)
	var box := Rect2(at - Vector2(w / 2, 11), Vector2(w, 22))
	layer.draw_style_box(D.ThemeKit.box(D.PAPER, 13), box.grow(1.5))
	layer.draw_style_box(D.ThemeKit.box(ink, 11), box)
	var base: float = (board.font.get_ascent(point) - board.font.get_descent(point)) * 0.5
	layer.draw_string(board.font, at + Vector2(-w / 2, base), text, HORIZONTAL_ALIGNMENT_CENTER, w, point, D.PAPER)

static func draw_seat(board, view: Dictionary, label: String, portrait: int, vip: bool) -> void:
	var game: Game = board.state
	var i := int(view.seat)
	var local := i == game.seat
	var rect := bounds(board, i)
	var at := rect.get_center()
	var key := role(game, view)
	var count: int = board._visible_count(i, int(view.card_count))
	if not local and count > 0:
		Hud.fan(board, at + D.MATCH_FAN, count, 0.25,
			game.active_seat == i and view.get("bot", false) and not board.lobby.reduced_motion)
	var panel := D.pearl_panel()
	panel.set_corner_radius_all(Radius)
	panel.border_color = D.CARD_EDGE_DEPTH if key.is_empty() or game.active_seat == i else _color(key)
	panel.set_border_width_all(1 if key.is_empty() else 3)
	if view.role == "finished":
		panel.bg_color = D.PAPER_SHADE
	board.draw_style_box(panel, rect)
	var face := at + (D.MATCH_SELF_AVATAR if local else D.MATCH_AVATAR)
	var texture: Texture2D = board.lobby.portrait.face if local else board.seat_faces.get(i)
	var extent := Vector2.ONE * D.MATCH_FACE_SIZE
	var tint := Color(D.PAPER, 0.55) if view.role == "finished" else D.PAPER
	board.draw_texture_rect(texture if texture else Hud.Art.portrait(portrait), Rect2(face - extent/2, extent), false, tint)
	if local:
		Hud.Frame.decorate(board, face, D.MATCH_FACE_SIZE / 2)
	if vip:
		var crown := Hud.ProfileArt.icon(Hud.ProfileArt.Icon.CROWN)
		var offset := Vector2(-10, -29) if local else Vector2(-27, -26)
		board.draw_texture_rect(crown, Rect2(face + offset, Vector2.ONE * 20), false)
	_draw_identity(board, label, key, rect, face, count, local, i == game.active_seat)

static func _draw_identity(board, label: String, key: String, rect: Rect2, face: Vector2,
		count: int, local: bool, active: bool) -> void:
	var at := rect.get_center()
	var caption := at + (Vector2(24, -10 if active else 0) if local else Vector2(0, 27))
	_label(board, label, caption, 57 if local else rect.size.x - 8)
	_badge(board, board, str(count), face + Vector2(18, 15), D.INK_CARD, 15)
	if key.is_empty():
		return
	var badge := face + Vector2(-18, 15)
	board.draw_circle(badge, 13, D.PAPER, true, -1, true)
	board.draw_circle(badge, 11.5, _color(key), true, -1, true)
	var glyph := Hud.Shield if key == "HUD_DEFEND" else Hud.Sword
	board.draw_texture_rect(glyph, Rect2(badge - Vector2.ONE * 10, Vector2.ONE * 20), false)

# Parameterize the outline by distance, so the clock runs at the same speed
# over long edges and corners, independent of the aspect ratio.
func _outline(size: Vector2) -> Curve2D:
	if paths.has(size):
		return paths[size]
	var path := Curve2D.new()
	var half := size / 2
	path.add_point(Vector2(0, -half.y))
	for corner in 4:
		var angle := (corner - 1) * PI / 2
		var center := (half - Vector2.ONE * Radius) * Vector2.from_angle(angle + PI / 4).sign()
		for segment in 9:
			path.add_point(center + Vector2.from_angle(angle + segment * PI / 16) * Radius)
	path.add_point(Vector2(0, -half.y))
	if paths.size() >= 8:
		paths.clear()
	paths[size] = path
	return path

func _progress(layer: Node2D, rect: Rect2, fraction: float, color: Color, stroke: float) -> void:
	var path := _outline(rect.size)
	var track := path.get_baked_points()
	for i in track.size():
		track[i] += rect.get_center()
	layer.draw_polyline(track, D.PAPER, stroke + 3, true)
	layer.draw_polyline(track, D.CARD_EDGE_DEPTH, stroke, true)
	var line := PackedVector2Array()
	var length := path.get_baked_length() * fraction
	var distance := 0.0
	while distance < length:
		line.append(rect.get_center() + path.sample_baked(distance))
		distance += 3.0
	line.append(rect.get_center() + path.sample_baked(length))
	if line.size() >= 2:
		layer.draw_polyline(line, color, stroke, true)
		layer.draw_circle(line[0], stroke / 2, color, true, -1, true)
		layer.draw_circle(line[-1], stroke * 0.72, color, true, -1, true)

static func _wake(board, when: int) -> void:
	if board.next_clock_draw == 0 or when < board.next_clock_draw:
		board.next_clock_draw = when

func draw_clock(board, view: Dictionary) -> void:
	var game: Game = board.state
	var i := int(view.seat)
	var local := i == game.seat
	var rect := bounds(board, i)
	var at := rect.get_center()
	var now: int = board.match_menu.now()
	var layer: Node2D = board.clock_layer
	var disconnect := int(view.get("disconnect_deadline_ms", 0))
	if disconnect > 0:
		var seconds: int = board._clock_seconds(game.received_ms + disconnect - game.server_time_ms)
		_badge(layer, board, board.tr("SECONDS") % seconds, at - Vector2(0, rect.size.y / 2), D.INK_CARD, 15)
		return
	if notices.has(i) and notices[i].end > now:
		var notice: Dictionary = notices[i]
		var y := -rect.size.y / 2 if local else rect.size.y / 2 + 12
		_badge(layer, board, board.tr(notice.key), at + Vector2(0, y), D.INK_CARD, 14)
		_wake(board, notice.end)
	if flashes.get(i, 0) > now:
		var left: int = flashes[i] - now
		var halo := D.ThemeKit.box(Color.TRANSPARENT, Radius + 3)
		halo.border_color = Color(D.MATCH_ATTACK, 1.0 if board.lobby.reduced_motion else float(left) / D.MATCH_HIGHLIGHT_MS)
		halo.set_border_width_all(3)
		layer.draw_style_box(halo, rect.grow(4))
		_wake(board, flashes[i] if board.lobby.reduced_motion else now + 50)
	if game.active_seat == i and board.turn_deadline > 0:
		_draw_timer(board, rect, role(game, view), local, now)

func _draw_timer(board, rect: Rect2, key: String, local: bool, now: int) -> void:
	var remaining: int = maxi(0, board.turn_deadline - now)
	var seconds: int = board._clock_seconds(board.turn_deadline)
	var fraction := clampf(float(remaining) / maxi(1, board.online_turn_length), 0, 1)
	var urgent := seconds <= 5
	var pulse := 0.0
	if not board.lobby.reduced_motion and remaining > 0:
		if urgent:
			pulse = 1.0 + cos(TAU * remaining / 1000.0)
		_wake(board, now + 66)
	# Keep the defender green even in the last five seconds.
	_progress(board.clock_layer, rect, fraction, _color(key), 4.0 + pulse)
	var pos := rect.get_center() + (Vector2(24, 12) if local else Vector2(0, -rect.size.y/2))
	_badge(board.clock_layer, board, str(seconds), pos, D.MATCH_ATTACK if urgent else _color(key), D.TIMER_FONT_SIZE)
