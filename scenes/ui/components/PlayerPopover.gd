extends Control

const Design = preload("res://scripts/table_theme.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Style = preload("res://scenes/ui/components/TableLobbyStyle.gd")
const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Sheet = preload("res://assets/craft/profile-icons.svg")
static var E = ThemeKit.Emerald
const PAD := Design.LOBBY_PADDING
const WIDTH := Design.WIDTH - 3 * PAD
const INNER := WIDTH - 2 * PAD
const FACE_SIZE := 76.0
const FACE_Y := 54.0
const STATS_HEIGHT := 74.0
enum Icon { ADD, FLAG, CLOSE, GAME, WIN, CROWN, COPY }

var close := Action.new()
var copy := Action.new()
var friend := Action.new()
var report := Action.new()
var title := Label.new()
var id_label := Label.new()
var notice := Label.new()
var bold := ThemeKit.embolden(ThemeDB.fallback_font)
var vip := false
var face: Texture2D
var code := ""
var values := []
var captions := []
var touch := 60.0
var stats_y := 0.0
static var icons := {}

static func icon(index: int) -> AtlasTexture:
	if icons.has(index):
		return icons[index]
	var glyph := AtlasTexture.new()
	glyph.atlas = Sheet
	var unit := Sheet.get_height()
	glyph.region = Rect2(index * unit, 0, unit, unit)
	glyph.filter_clip = true
	icons[index] = glyph
	return glyph

func _ready() -> void:
	hide()
	z_index = 5
	_label(title, Design.SHELL_TITLE_SIZE, E.text)
	title.add_theme_font_override("font", Style.Title)
	title.position = Vector2(PAD, Design.LOBBY_GAP)
	title.size = Vector2(INNER, 36)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(id_label, Design.SHELL_BODY_SIZE, E.muted)
	_label(notice, Design.SHELL_META_SIZE, E.accent)
	notice.size.x = INNER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	for button in [copy, friend, report, close]:
		button.emerald = true
		button.secondary = button != friend
		add_child(button)
		button.caption.add_theme_font_size_override("font_size",
			Design.SHELL_SECTION_SIZE if button == friend else Design.SHELL_BODY_SIZE)
	copy.pressed.connect(_copy_id)

func _label(node: Label, points: int, ink: Color) -> void:
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", points)
	node.add_theme_color_override("font_color", ink)
	add_child(node)

static func focus_style() -> StyleBoxFlat:
	return ThemeKit.emerald_focus(ThemeKit.CHIP_RADIUS)

func _layout() -> void:
	touch = maxf(Design.TOUCH, ThemeKit.touch_minimum(get_window()).y)
	var row := Vector2(INNER, touch)
	copy.position = Vector2(PAD, FACE_Y + FACE_SIZE + Design.LOBBY_GAP)
	copy.size = row
	id_label.position = copy.position
	id_label.size = row
	stats_y = copy.get_rect().end.y
	var y := stats_y + STATS_HEIGHT
	for button in [friend, report, close]:
		button.position = Vector2(PAD, y)
		button.size = row
		y += touch + Design.LOBBY_GAP
	size = Vector2(WIDTH, close.get_rect().end.y + PAD)

func present(nickname: String, data: Dictionary) -> void:
	code = str(data.get("code", ""))
	vip = data.get("vip", false)
	title.add_theme_color_override("font_color", E.text)
	id_label.add_theme_color_override("font_color", E.muted)
	notice.add_theme_color_override("font_color", E.accent)
	title.text = nickname
	copy.visible = not code.is_empty()
	copy.set_content("ID " + code, icon(Icon.COPY))
	copy.accessibility_name = tr("LOBBY_COPY") + " · " + code
	copy.tooltip_text = tr("LOBBY_COPY")
	id_label.visible = code.is_empty()
	id_label.text = tr("PLAYER_UNAVAILABLE")
	close.set_content(tr("CLOSE"), icon(Icon.CLOSE))
	notice.hide()
	_layout()
	var games := int(data.get("games", 0))
	var ratio := roundi(100.0 * int(data.get("wins", 0)) / games) if games > 0 else 0
	values = [str(games), "%d%%" % ratio if games else "—", str(int(data.get("cups", 0)))] if not code.is_empty() else ["—","—","—"]
	captions = [tr("PLAYER_GAMES"), tr("PLAYER_WIN"), tr("PLAYER_CUPS")]
	accessibility_name = tr("PLAYER_VIEW") % nickname + (" VIP" if vip else "")
	accessibility_description = "%s %s, %s %s, %s %s" % [values[0], captions[0], values[1], captions[1], values[2], captions[2]]
	show()
	queue_redraw()

func controls(label: String, locked: bool, reported: bool, busy: bool) -> void:
	friend.set_content(label, icon(Icon.ADD))
	var points := Design.SHELL_SECTION_SIZE
	while points > 14 and bold.get_string_size(label, 0, -1, points).x > friend.size.x - 44:
		points -= 1
	friend.caption.add_theme_font_size_override("font_size", points)
	friend.disabled = locked or busy or code.is_empty()
	report.disabled = reported or busy or code.is_empty()
	report.set_content(tr("PLAYER_REPORT"), icon(Icon.WIN if reported else Icon.FLAG))
	if reported:
		report.accessibility_name = tr("PLAYER_REPORTED")
	report.tooltip_text = report.accessibility_name
	var buttons := [close, copy, friend, report].filter(func(b): return b.visible and not b.disabled)
	for i in buttons.size():
		var prev: NodePath = buttons[i - 1].get_path()
		var next: NodePath = buttons[(i + 1) % buttons.size()].get_path()
		buttons[i].focus_previous = prev
		buttons[i].focus_next = next
		buttons[i].focus_neighbor_left = prev
		buttons[i].focus_neighbor_top = prev
		buttons[i].focus_neighbor_right = next
		buttons[i].focus_neighbor_bottom = next

func _copy_id() -> void:
	DisplayServer.clipboard_set(code)
	message("SHELL_COPIED")

func clear_message() -> void:
	notice.hide()
	size.y = close.get_rect().end.y + PAD

func message(key: String) -> void:
	notice.text = tr(key)
	notice.position = Vector2(PAD, close.get_rect().end.y + Design.ACTION_GAP)
	notice.show()
	notice.size.y = notice.get_minimum_size().y
	size.y = notice.get_rect().end.y + PAD

func _draw() -> void:
	if values.is_empty():
		return
	var card := Design.hud()
	card.bg_color = ThemeKit.tokens.popup if ThemeKit.themed() else E.bg
	card.border_color = E.gold if vip else (E.edge if ThemeKit.themed() else Design.HUD_EDGE)
	draw_style_box(card, Rect2(Vector2.ZERO, size))
	var photo := Rect2((WIDTH - FACE_SIZE) / 2, FACE_Y, FACE_SIZE, FACE_SIZE)
	if face:
		draw_texture_rect(face, photo, false)
	draw_arc(photo.get_center(), FACE_SIZE / 2, 0, TAU, 64, E.gold, 2, true)
	if vip:
		var badge := Rect2(photo.end.x + Design.LOBBY_GAP, photo.get_center().y - 14, 68, 28)
		draw_style_box(ThemeKit.emerald_surface(true), badge)
		draw_texture_rect(icon(Icon.CROWN), Rect2(badge.position + Vector2(6, 3), Vector2.ONE * 22), false)
		draw_string(bold, badge.position + Vector2(31, 20), "VIP", 0, -1, 16, E.text)
	for i in 3:
		_stat(i)

func _stat(i: int) -> void:
	var width := INNER / 3.0
	var x := PAD + width * i
	var points := Design.SHELL_TITLE_SIZE
	while points > 12 and Style.Title.get_string_size(values[i], 0, -1, points).x > width - Design.ACTION_GAP:
		points -= 1
	draw_string(Style.Title, Vector2(x, stats_y + 31), values[i], HORIZONTAL_ALIGNMENT_CENTER, width, points, E.text)
	draw_string(title.get_theme_default_font(), Vector2(x, stats_y + 57), captions[i],
		HORIZONTAL_ALIGNMENT_CENTER, width, Design.SHELL_META_SIZE, E.muted)
