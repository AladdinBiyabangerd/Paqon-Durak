extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Frame = preload("res://scenes/ui/components/AvatarFrame.gd")
const Deck = preload("res://scripts/deck.gd")
static var Tone = Design.E
const Tint = preload("res://scenes/ui/components/IconContrast.gd")
const Online = preload("res://scripts/online_match.gd")
const Sword = preload("res://assets/craft/hud-sword.svg")
const Shield = preload("res://assets/craft/hud-shield.svg")
const ProfileArt = preload("res://scenes/ui/components/PlayerPopover.gd")
const Tray = preload("res://assets/craft/bito-inlay.svg")
const Title = preload("res://assets/Fraunces.ttf")

# Reflection centers and radii in uncropped artwork coordinates.
static func water(texture: Texture2D) -> Vector4:
	if texture == Art.TABLE:
		return Vector4(0.88, 0.19, 0.135, 0.031)
	var scenes := preload("res://scripts/member_style.gd").DESIGNS
	if texture == scenes.get("scene_goygol"):
		return Vector4(0.47, 0.198, 0.232, 0.018)
	if texture == scenes.get("scene_istanbul"):
		return Vector4(0.925, 0.18, 0.086, 0.032)
	if texture == scenes.get("scene_venesiya"):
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
		y = 209.0 if second else 119.0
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
		active: bool, role: String, local: bool, show_fan: bool, photo: Texture2D = null, bot := false, vip := false) -> void:
	var ink: Color = Tone.text
	var bounds := Rect2(at - Design.ONLINE_SEAT_SIZE / 2, Design.ONLINE_SEAT_SIZE)
	var panel := Design.hud(active, int(bounds.size.y / 2))
	if vip:
		panel.border_color = Tone.gold
		panel.set_border_width_all(2)
	panel.shadow_size = 3
	board.draw_style_box(panel, bounds)
	var center := at + Design.AVATAR_OFFSET
	var face: Texture2D = board.lobby.portrait.face if local and not (role in ["waiting", "ready"] and photo) else photo
	if role == "empty":
		board.draw_circle(center, 20, Tone.panel, true, -1, true)
		board.draw_line(center - Vector2(9, 0), center + Vector2(9, 0), Tone.accent, 3, true)
		board.draw_line(center - Vector2(0, 9), center + Vector2(0, 9), Tone.accent, 3, true)
		board._label(label, at + Vector2(19, 5), 13, Tone.text, true)
		return
	board.draw_texture_rect(face if face else Art.portrait(index), Rect2(center - Vector2.ONE * 20, Vector2.ONE * 40), false)
	if role == "ready":
		var mark := center + Vector2(15, 13)
		board.draw_circle(mark, 12, Design.PAPER, true, -1, true)
		board.draw_circle(mark, 10, Design.READY_GREEN, true, -1, true)
		board.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4), mark + Vector2(5, -4)]), Design.PAPER, 2.5, true)
	if role in ["attacker", "defender", "passed"]:
		var ring: Color = Tone.muted if role == "passed" else (Tone.accent if role == "defender" else Tone.rim)
		board.draw_arc(center, 22, 0, TAU, 48, Tone.bg, 5, true)
		board.draw_arc(center, 22, 0, TAU, 48, ring, 3, true)
	if local:
		Frame.decorate(board, center, 18 if role in ["attacker", "defender", "passed"] else 20)
	if vip:
		board.draw_arc(center, 21, 0, TAU, 48, Tone.gold, 3, true)

	var text_x := -11
	var width := 56 - text_x
	var timed: bool = active and not local and board.turn_deadline > 0
	seat_text(board, label, at + Vector2(text_x, -3), width - (26 if timed else 0), ink)
	if role in ["attacker", "defender"]:
		var icon := Sword if role == "attacker" else Shield
		var badge := center + Vector2(14, 14)
		board.draw_circle(badge, 11, Tone.bg, true, -1, true)
		board.draw_texture_rect(Tint.tinted(icon, Tone.accent), Rect2(badge - Vector2.ONE * 9, Vector2.ONE * 18), false)
	if count > 0 and not local:
		var single: bool = not board.state is Online or board.state.seats.size() == 2
		var offset := Vector2(0, 58) if single else Design.FAN_OFFSET
		fan(board, at + offset, count, 0.49 if single else (0.26 if show_fan else 0.17),
			active and bot and not board.lobby.reduced_motion)
	if role in ["ready", "waiting"]:
		var status := "REPLAY_READY" if role == "ready" else "ONLINE_WAITING_SEAT"
		seat_text(board, board.tr(status), at + Vector2(text_x, 16), width, Tone.accent if role == "ready" else Tone.muted)
		return
	var total: String = board.tr("PASS") if role == "passed" else board.tr("COUNT") % count
	seat_text(board, total, at + Vector2(text_x, 17), width, ink if active else Tone.muted)

static func seat_text(board, label: String, at: Vector2, width: int, ink: Color) -> void:
	var font: Font = board.font
	var point := Design.SHELL_META_SIZE
	while point > 14 and font.get_string_size(label, 0, -1, point).x > width:
		point -= 1
	if font.get_string_size(label, 0, -1, point).x > width:
		while not label.is_empty() and font.get_string_size(label + "…", 0, -1, point).x > width:
			label = label.left(-1)
		label += "…"
	board.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, point, ink)

static func pile_count(board, at: Vector2, count: int) -> void:
	var ink: Color = Tone.text if board.velvet_material.get_shader_parameter("baku") else Tone.ink
	board._label(str(count), at - Vector2(0, 40), 19, ink, true)

static func discard(board, at: Vector2, count: int) -> void:
	if count == 0:
		var title: String = board.tr("BITO")
		var width: float = maxf(56, board.font.get_string_size(title, 0, -1, Design.SHELL_META_SIZE).x + 12)
		at.x -= (width - 56) * 0.5
		board.draw_style_box(Design.hud(false, 13), Rect2(at - Vector2(width / 2, 30), Vector2(width, 60)))
		board.draw_texture_rect(Tint.tinted(board.CARD_COUNT_ICON, Tone.gold), Rect2(at - Vector2(11, 23), Vector2(22, 22)), false)
		board._label(title, at + Vector2(0, 19), Design.SHELL_META_SIZE, Tone.text, true)
		return
	for i in mini(count, 3):
		Deck.draw_card(board, "", at + Vector2(i * 3, 3 - i * 4), 0.12 * (i - 1), Design.VELVET_STOCK_SCALE)
	pile_count(board, at, count)

static func turn_timer(board, seconds: int) -> void:
	var at := Design.PHASE_AT
	if board._display_center().size() <= 6:
		at.y += board.extra_height * 0.18
	var phase := "HUD_DEFEND" if board.state.phase in [board.Phase.DEFEND, board.Phase.TAKE] else "HUD_ATTACK"
	var text: String = board.tr(phase) + " · " + board.tr("SECONDS") % seconds
	var width: float = board.font.get_string_size(text, 0, -1, Design.TIMER_FONT_SIZE).x
	var size := Vector2(width + 54, 40)
	board.clock_layer.draw_style_box(Design.hud(seconds <= 5, 20), Rect2(at - size / 2, size))
	var icon := Rect2(at - Vector2(width / 2 + 22, 10), Vector2(20, 20))
	board.clock_layer.draw_texture_rect(Tint.tinted(board.TIMER_ICON, Tone.accent), icon, false)
	board._clock_label(text, at + Vector2(13, 6), Design.TIMER_FONT_SIZE, Tone.text)

static func rematch(board, game, at: Vector2) -> void:
	var ready := 0
	for player in game.seats:
		ready += int(player.role == "ready")
	var text: String = board.tr("REPLAY_CONFIRM" if game.table_full() else "REPLAY_WAIT")
	if game.entry_failed:
		text = board.tr("REPLAY_FEE")
	if not board.online_status.is_empty():
		text = board.tr(board.online_status)
	var extra := Design.SHELL_BODY_SIZE + Design.LOBBY_GAP if game.auto_fill else 0
	var width := Design.RESULT_MODAL_SIZE.x
	var point := Design.SHELL_META_SIZE
	var font: Font = board.font
	var text_width := width - 72
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, text_width, point).y
	var size := Vector2(width, 108 + extra + height - font.get_height(point))
	if board.seat_controls.fee_exit.visible:
		var first: Rect2 = board.replay_button.get_rect()
		var actions := first.merge(board.seat_controls.fee_exit.get_rect())
		var header := size.y + Design.SHELL_TITLE_SIZE + Design.LOBBY_GAP
		var box := actions.grow_individual(0, header, 0, 0).grow(Design.LOBBY_PADDING)
		var surface := Design.hud()
		surface.border_color = Tone.gold
		board.draw_rect(Rect2(-board.side_space, 0, board.hand_width, Design.HEIGHT + board.extra_height), Color(Tone.ink, 0.52))
		board.draw_style_box(surface, box)
		board._label(board.tr("REPLAY"), Vector2(at.x, box.position.y + Design.LOBBY_PADDING + Design.SHELL_TITLE_SIZE),
			Design.SHELL_TITLE_SIZE, Tone.text, true, Title)
		at.y = first.position.y - size.y / 2
	else:
		board.draw_style_box(Design.hud(), Rect2(at - size / 2, size))
	var line := at + Vector2(10, -20 - extra * 0.5)
	var icon := Rect2(line + Vector2(-165, -12), Vector2.ONE * Design.ACTION_ICON_SIZE)
	board.draw_texture_rect(Tint.tinted(board.TIMER_ICON, Tone.gold), icon, false)
	board.draw_multiline_string(font, line + Vector2(-text_width / 2, font.get_ascent(point) - height / 2),
		text, HORIZONTAL_ALIGNMENT_CENTER, text_width, point, -1, Tone.text)
	at.y += (height - font.get_height(point) - extra) * 0.5
	if game.auto_fill:
		board._label(board.tr("AUTO_RIVALS"), at + Vector2.DOWN * 16, point, Tone.text, true)
	var status: String = board.tr("REPLAY_COUNT") % [ready, game.seats.size()]
	board._label(status, at + Vector2(-99, 26 + extra), 15, Tone.accent, true)
	var amount: String = "%s %s" % [board.lobby._amount(game.entry), board.tr("LOBBY_CHIPS")]
	board._label(amount, at + Vector2(85, 26 + extra), Design.SHELL_META_SIZE, Tone.text, true)

static func message(board, at: Vector2, text: String) -> void:
	var width: float = minf(board.hand_width - 2 * Design.LOBBY_GAP,
		board.font.get_string_size(text, 0, -1, Design.SHELL_META_SIZE).x + 28)
	var height: float = board.font.get_multiline_string_size(text, 0, width - 24, Design.SHELL_META_SIZE).y
	var size := Vector2(width, 16 + height)
	var box := Rect2(at - size / 2, size)
	board.draw_style_box(Design.hud(), box)
	board.draw_multiline_string(board.font, box.position + Vector2(12, 8 + board.font.get_ascent(Design.SHELL_META_SIZE)),
		text, HORIZONTAL_ALIGNMENT_CENTER, width - 24, Design.SHELL_META_SIZE, -1, Tone.text)
