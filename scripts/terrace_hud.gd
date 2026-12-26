extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Frame = preload("res://scenes/ui/components/AvatarFrame.gd")
const Deck = preload("res://scripts/deck.gd")
const Tone = Design.PALETTE
const Sword = preload("res://assets/craft/hud-sword.svg")
const Shield = preload("res://assets/craft/hud-shield.svg")
const Tray = preload("res://assets/craft/bito-inlay.svg")

# Reflection centers and radii in uncropped artwork coordinates.
static func water(texture: Texture2D) -> Vector4:
	if texture == Art.TABLE:
		return Vector4(0.88, 0.19, 0.135, 0.031)
	var scenes := preload("res://scripts/member_style.gd").DESIGNS
	if texture == scenes.scene_goygol:
		return Vector4(0.47, 0.198, 0.232, 0.018)
	if texture == scenes.scene_istanbul:
		return Vector4(0.925, 0.18, 0.086, 0.032)
	if texture == scenes.scene_venesiya:
		return Vector4(0.81, 0.201, 0.087, 0.018)
	return Vector4.ZERO

static func seat_origin(seat: int, local: int, total: int, width: float, height: float) -> Vector2:
	var margin := (width - Design.WIDTH) / 2.0
	if seat == local:
		return Vector2(Design.ONLINE_SEAT_SIZE.x / 2 + Design.LOBBY_GAP - margin, height - 46)
	var rivals := total - int(local >= 0)
	var order := seat if local < 0 else posmod(seat - local - 1, total)
	var first := ceili(rivals / 2.0) if rivals > 3 else rivals
	var second := order >= first
	var columns := rivals - first if second else first
	var column := order - first if second else order
	var gap := minf(width / 3.0 - 5.0, 185.0)
	var y := 142.0 if rivals == 1 else 119.0
	if rivals > 3:
		y = 181.0 if second else 96.0
	return Vector2(Design.WIDTH / 2.0 + (column - (columns - 1) / 2.0) * gap, y)

static func fan(board: Node2D, at: Vector2, cards: int, scale: float, thinking := false) -> void:
	var count := mini(cards, 5)
	for i in count:
		var offset := i - (count - 1) * 0.5
		var target := at + Vector2(offset * scale * 23, offset * offset * scale)
		var lift := 0.0
		if thinking:
			var phase := Time.get_ticks_msec() * 0.006 - i * 0.94
			lift = pow(maxf(0, sin(phase)), 3.0)
			target += Vector2(offset * lift, 6.5 * lift)
		Deck.draw_card(board, "", target, offset * 0.085 - lift * 0.08, scale)

static func seat(board, at: Vector2, index: int, label: String, count: int,
		active: bool, role: String, local: bool, show_fan: bool, photo: Texture2D = null, bot := false) -> void:
	var ink: Color = Color.WHITE if active else Tone.ink
	var bounds := Rect2(at - Design.ONLINE_SEAT_SIZE / 2, Design.ONLINE_SEAT_SIZE)
	var panel := Design.action_panel() if active else Design.pearl_panel()
	panel.set_corner_radius_all(int(bounds.size.y / 2))
	panel.border_color = Tone.press if active else Design.PAPER_EDGE
	panel.shadow_size = 3
	board.draw_style_box(panel, bounds)
	var center := at + Design.AVATAR_OFFSET
	var face: Texture2D = board.lobby.portrait.face if local else photo
	if role == "empty":
		board.draw_circle(center, 20, Tone.icon_badge, true, -1, true)
		board.draw_line(center - Vector2(9, 0), center + Vector2(9, 0), Tone.accent, 3, true)
		board.draw_line(center - Vector2(0, 9), center + Vector2(0, 9), Tone.accent, 3, true)
		board._label(label, at + Vector2(19, 5), 13, Tone.ink, true)
		return
	board.draw_texture_rect(face if face else Art.portrait(index), Rect2(center - Vector2.ONE * 20, Vector2.ONE * 40), false)
	if local:
		Frame.decorate(board, center, 20)
	if role == "ready":
		var mark := center + Vector2(15, 13)
		board.draw_circle(mark, 12, Design.PAPER, true, -1, true)
		board.draw_circle(mark, 10, Design.READY_GREEN, true, -1, true)
		board.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4), mark + Vector2(5, -4)]), Design.PAPER, 2.5, true)
	if role in ["attacker", "defender", "passed"]:
		var ring: Color = Tone.muted if role == "passed" else (Tone.accent if role == "defender" else Design.RED_CARD)
		board.draw_arc(center, 22, 0, TAU, 48, Color.WHITE, 5, true)
		board.draw_arc(center, 22, 0, TAU, 48, ring, 3, true)
	var width := 47 if role in ["attacker", "defender"] else 70
	var font: Font = board.font
	var display_size := Design.SHELL_META_SIZE
	while display_size > Design.SHELL_META_SIZE and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, display_size).x > width:
		display_size -= 1
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, display_size).x > width:
		while not label.is_empty() and font.get_string_size(label + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, display_size).x > width:
			label = label.left(-1)
		label += "…"
	board._label(label, at + Vector2(-15, -3), display_size, ink)
	if role in ["attacker", "defender"]:
		var icon := Sword if role == "attacker" else Shield
		board.draw_texture_rect(icon, Rect2(at + Vector2(34, -21), Vector2.ONE * 20), false, ink)
	if count > 0 and not local:
		fan(board, at + Design.FAN_OFFSET, count, 0.26 if show_fan else 0.17,
			active and bot and not board.lobby.reduced_motion)
	if role in ["ready", "waiting"]:
		var status := "REPLAY_READY" if role == "ready" else "ONLINE_WAITING_SEAT"
		board._label(board.tr(status), at + Vector2(-15, 16), 13, Design.READY_GREEN if role == "ready" else Tone.engraving)
		return
	board._label(board.tr("PASS") if role == "passed" else board.tr("COUNT") % count, at + Vector2(-15, 17), 15, ink if active else Tone.engraving)

static func engraving(board, at: Vector2, label: String, stock: bool) -> void:
	var font: Font = board.font
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var start := at - Vector2((width + 26) * 0.5, 0)
	for offset in [1.0, 0.0]:
		var ink: Color = Design.PAPER if offset > 0 else Tone.engraving
		var pos := start + Vector2(0, offset)
		for i in 2:
			var size := Vector2(13, 17) if stock else Vector2(18, 11)
			var rect := Rect2(pos + Vector2(i * 4, -9 + i * 3), size)
			board.draw_rect(rect, ink, false, 1.5, true)
		board._label(label, pos + Vector2(26, 6), 16, ink)

static func discard(board, at: Vector2, count: int) -> void:
	if count == 0:
		return
	for i in mini(count, 3):
		Deck.draw_card(board, "", at + Vector2(i * 3, 3 - i * 4), 0.12 * (i - 1), Design.VELVET_STOCK_SCALE)
	engraving(board, at + Vector2(-6, -47), str(count), false)

static func phase(board, at: Vector2, defending: bool, timed: bool, opacity := 1.0) -> void:
	var rect := Rect2(at - Vector2(102, 24), Vector2(204, 48))
	var panel := Design.pearl_panel().duplicate() as StyleBoxFlat
	panel.bg_color.a *= opacity
	panel.border_color.a *= opacity
	panel.shadow_color.a *= opacity
	board.draw_style_box(panel, rect)
	board.draw_texture_rect(Shield if defending else Sword,
		Rect2(at - Vector2(91, 12), Vector2.ONE * 24), false, Color(Tone.accent, opacity))
	var key := "GAME_DEFEND" if defending else "GAME_ATTACK"
	board._label(board.tr(key), at + Vector2(-7 if timed else 12, 6), 17, Color(Tone.ink, opacity), true)
	if timed:
		board.draw_circle(at + Vector2(77, 0), 18, Color(Tone.accent, opacity), true, -1, true)

static func rematch(board, game, at: Vector2) -> void:
	var ready := 0
	var open := false
	for player in game.seats:
		ready += int(player.role == "ready")
		open = open or player.role == "empty"
	var text: String = board.tr("REPLAY_WAIT" if open else "REPLAY_CONFIRM")
	if game.entry_failed:
		text = board.tr("REPLAY_FEE")
	if not board.online_status.is_empty():
		text = board.tr(board.online_status)
	var size := Vector2(Design.RESULT_MODAL_SIZE.x, 108)
	board.draw_style_box(Design.pearl_panel(), Rect2(at - size / 2, size))
	board.draw_texture_rect(board.TIMER_ICON, Rect2(at + Vector2(-155, -32), Vector2.ONE * 24), false, Tone.accent)
	board._label(text, at + Vector2(10, -14), 16 if not game.entry_failed else 14, Tone.ink, true)
	var status: String = board.tr("REPLAY_COUNT") % [ready, game.seats.size()]
	board._label(status, at + Vector2(-99, 26), 15, Tone.press, true)
	board._label("%s %s" % [board.lobby._amount(game.entry), board.tr("LOBBY_CHIPS")], at + Vector2(89, 26), 15, Tone.ink, true)
	for i in game.seats.size():
		var offset: float = (i - (game.seats.size() - 1) * 0.5) * 15.0
		var color: Color = Design.READY_GREEN if game.seats[i].role == "ready" else Tone.rim
		board.draw_circle(at + Vector2(offset, 20), 5, color, true, -1, true)
