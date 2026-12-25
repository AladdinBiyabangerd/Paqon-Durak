extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Frame = preload("res://scenes/ui/components/AvatarFrame.gd")
const Deck = preload("res://scripts/deck.gd")
const Tone = Design.PALETTE
const Sword = preload("res://assets/craft/hud-sword.svg")
const Shield = preload("res://assets/craft/hud-shield.svg")
const Tray = preload("res://assets/craft/bito-inlay.svg")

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

static func fan(board: Node2D, at: Vector2, cards: int, scale: float, progress := 1.0) -> void:
	var count := mini(cards, 6)
	for i in count:
		var offset := i - (count - 1) * 0.5
		var target := at + Vector2(offset * scale * 29, offset * offset * minf(1.4, scale * 4.0))
		Deck.draw_card(board, "", Design.LAYOUT.stock.lerp(target, progress), offset * 0.11, scale)

static func seat(board, at: Vector2, index: int, label: String, count: int,
		active: bool, role: String, local: bool, show_fan: bool, photo: Texture2D = null) -> void:
	var ink: Color = Color.WHITE if active else Tone.ink
	var bounds := Rect2(at - Design.ONLINE_SEAT_SIZE / 2, Design.ONLINE_SEAT_SIZE)
	var panel := Design.action_panel() if active else Design.pearl_panel()
	panel.set_corner_radius_all(int(bounds.size.y / 2))
	panel.border_color = Tone.press if active else Design.PAPER_EDGE
	panel.shadow_size = 3
	board.draw_style_box(panel, bounds)
	var center := at + Vector2(-39, 0)
	var face: Texture2D = board.lobby.portrait.face if local else photo
	board.draw_texture_rect(face if face else Art.portrait(index), Rect2(center - Vector2.ONE * 20, Vector2.ONE * 40), false)
	if local:
		Frame.decorate(board, center, 20)
	var width := 47 if role in ["attacker", "defender"] else 70
	var font: Font = board.font
	var display_size := 16
	while display_size > 13 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, display_size).x > width:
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
		if show_fan:
			fan(board, at + Vector2(0, 55), count, 0.35)
		else:
			fan(board, at + Vector2(0, 35), count, 0.19)
	board._label(board.tr("COUNT") % count, at + Vector2(-15, 17), 15, ink if active else Tone.engraving)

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
	var zone := Rect2(at - Vector2(30, 44), Vector2(60, 88))
	var area := Deck.box(Color(Tone.engraving, 0.09), 8)
	area.set_border_width_all(1)
	area.border_color = Color(Tone.engraving, 0.48)
	board.draw_style_box(area, zone)
	var label: String = board.tr("BITO")
	if count:
		label += " · %d" % count
	engraving(board, at + Vector2(0, -68), label, false)
	for i in mini(count, 3):
		Deck.draw_card(board, "", at + Vector2(0, 2 - i * 3), 0.09, 0.78)

static func phase(board, at: Vector2, defending: bool, timed: bool) -> void:
	var rect := Rect2(at - Vector2(102, 24), Vector2(204, 48))
	board.draw_style_box(Design.pearl_panel(), rect)
	board.draw_texture_rect(Shield if defending else Sword,
		Rect2(at - Vector2(91, 12), Vector2.ONE * 24), false, Tone.accent)
	var key := "GAME_DEFEND" if defending else "GAME_ATTACK"
	board._label(board.tr(key), at + Vector2(-7 if timed else 12, 6), 17, Tone.ink, true)
	if timed:
		board.draw_circle(at + Vector2(77, 0), 18, Tone.accent, true, -1, true)
