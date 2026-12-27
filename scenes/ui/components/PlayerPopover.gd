extends Control

const Design = preload("res://scripts/table_theme.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Contrast = preload("res://scenes/ui/components/IconContrast.gd")
const Sheet = preload("res://assets/craft/profile-icons.svg")
const Cup = preload("res://assets/lobby/tournament_cup.svg")
const P = ThemeKit.Palette
const WIDTH := 324.0
const PAD := 16.0
enum Icon { ADD, FLAG, CLOSE, GAME, WIN, CROWN, COPY }

var close := Motion.TouchButton.new()
var copy := Motion.TouchButton.new()
var friend := Action.new()
var report := Action.new()
var title := Label.new()
var id_label := Label.new()
var notice := Label.new()
var bold := ThemeKit.embolden(ThemeDB.fallback_font)
var vip := false
var tip := 0.0
var code := ""
var values := []
var captions := []
var touch := 60.0
var badge_x := 0.0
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
	_label(title, Design.SHELL_TITLE_SIZE, P.ink)
	_label(id_label, Design.SHELL_BODY_SIZE, P.option_ink)
	_label(notice, Design.SHELL_META_SIZE, P.ink)
	title.position = Vector2(PAD, 8)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	id_label.position = Vector2(PAD, 43)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	_flat(close, tr("CLOSE"), icon(Icon.CLOSE))
	_flat(copy, tr("LOBBY_COPY"), icon(Icon.COPY))
	report.secondary = true
	for button in [friend, report]:
		add_child(button)
		button.add_theme_stylebox_override("focus", focus_style())
		button.caption.add_theme_font_override("font", bold)
	friend.surface.draw.connect(_draw_rim)
	report.set_content("", icon(Icon.FLAG))
	report.caption.hide()
	report.accessibility_name = tr("PLAYER_REPORT")
	report.tooltip_text = tr("PLAYER_REPORT")
	copy.pressed.connect(_copy_id)

func _label(node: Label, points: int, ink: Color) -> void:
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", bold)
	node.add_theme_font_size_override("font_size", points)
	node.add_theme_color_override("font_color", ink)
	add_child(node)

static func focus_style() -> StyleBoxFlat:
	var style := ThemeKit.box(P.tint, ThemeKit.CONTROL_RADIUS)
	style.draw_center = false
	style.border_color = P.brand
	style.set_border_width_all(3)
	style.set_expand_margin_all(2)
	return style

func _flat(button: Button, caption: String, glyph: Texture2D) -> void:
	button.accessibility_name = caption
	button.tooltip_text = caption
	for key in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", focus_style())
	add_child(button)
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = glyph
	button.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	image.size = Vector2.ONE * Design.ACTION_ICON_SIZE
	image.position = (button.size - image.size) / 2
	Contrast.apply(image, P.muted if button == close else P.accent)
	Motion.bind_button(button, image)

func present(nickname: String, data: Dictionary) -> void:
	code = str(data.get("code", ""))
	vip = data.get("vip", false)
	touch = maxf(60, ThemeKit.touch_minimum(get_window()).y)
	size = Vector2(WIDTH, 152 + touch + PAD)
	title.text = nickname
	var space := WIDTH - PAD - touch - (78 if vip else 0)
	title.size = Vector2(space, 34)
	badge_x = minf(space, bold.get_string_size(nickname, 0, -1, Design.SHELL_TITLE_SIZE).x) + PAD + 8
	id_label.text = "ID " + code if not code.is_empty() else tr("PLAYER_UNAVAILABLE")
	id_label.reset_size()
	close.size = Vector2.ONE * touch
	close.position = Vector2(WIDTH - touch, 0)
	copy.visible = not code.is_empty()
	copy.position = Vector2(minf(PAD + id_label.size.x - 6, WIDTH - touch * 2), 55 - touch / 2)
	copy.size = Vector2.ONE * touch
	friend.position = Vector2(PAD, 152)
	friend.size = Vector2(WIDTH - PAD * 2 - touch - Design.ACTION_GAP, touch)
	report.position = Vector2(WIDTH - PAD - touch, 152)
	report.size = Vector2.ONE * touch
	notice.hide()
	close.accessibility_name = tr("CLOSE")
	copy.accessibility_name = tr("LOBBY_COPY")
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
	Contrast.apply(friend.glyph, P.muted if friend.disabled else P.panel)
	friend.surface.queue_redraw()
	report.disabled = reported or busy or code.is_empty()
	report.glyph.texture = icon(Icon.WIN if reported else Icon.FLAG)
	report.accessibility_name = tr("PLAYER_REPORTED" if reported else "PLAYER_REPORT")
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

func message(key: String) -> void:
	notice.text = tr(key)
	notice.position = Vector2(PAD, 160 + touch)
	notice.size = Vector2(WIDTH - 2 * PAD, 54)
	notice.show()
	size.y = notice.position.y + notice.size.y + 8
	queue_redraw()

func _draw() -> void:
	if values.is_empty():
		return
	var card := ThemeKit.card()
	card.shadow_color = Design.SHADOW
	if vip:
		card.border_color = P.gold
		card.set_border_width_all(2)
	draw_style_box(card, Rect2(Vector2.ZERO, size))
	var arrow := PackedVector2Array([Vector2(tip - 14, 3), Vector2(tip, -14), Vector2(tip + 14, 3)])
	draw_colored_polygon(arrow, P.panel)
	draw_polyline(arrow, card.border_color, 2, true)
	if vip:
		_vip_header()
	draw_line(Vector2(PAD, 81), Vector2(WIDTH - PAD, 81), P.edge, 1.5)
	for i in 3:
		_stat(i)

func _vip_header() -> void:
	for row in 3:
		for column in 7:
			var at := Vector2(WIDTH - 18 - column * 20 - (row % 2) * 10, 16 + 20 * row)
			var tint := Color(P.gold, 0.16 - 0.018 * column - 0.016 * row)
			var points := PackedVector2Array()
			for i in 17:
				points.append(at + Vector2.UP.rotated(i * PI / 8) * (10 if i % 2 == 0 else 7))
			draw_polyline(points, tint, 1.5, true)
	var badge := ThemeKit.box(P.deep, 13)
	draw_style_box(badge, Rect2(badge_x, 12, 69, 26))
	draw_texture_rect(icon(Icon.CROWN), Rect2(badge_x + 6, 14, 22, 22), false)
	draw_string(bold, Vector2(badge_x + 31, 31), "VIP", 0, -1, 16, P.gold_tint)

func _draw_rim() -> void:
	if not vip or friend.disabled:
		return
	var rim := ThemeKit.box(P.gold, ThemeKit.CONTROL_RADIUS)
	rim.border_color = P.gold
	rim.draw_center = false
	rim.set_border_width_all(2)
	friend.surface.draw_style_box(rim, Rect2(Vector2.ZERO, friend.surface.size))

func _stat(i: int) -> void:
	var width := (WIDTH - PAD) / 3.0
	var x := PAD / 2 + width * i
	if i:
		draw_line(Vector2(x, 94), Vector2(x, 138), P.edge, 1.5)
	var glyph: Texture2D = [icon(Icon.GAME), icon(Icon.WIN), Cup][i]
	var points := Design.SHELL_SECTION_SIZE
	while points > 12 and bold.get_string_size(values[i], 0, -1, points).x > width - 36:
		points -= 1
	var left := x + (width - 30 - bold.get_string_size(values[i], 0, -1, points).x) / 2
	draw_texture_rect(glyph, Rect2(left, 89, 26, 26), false)
	draw_string(bold, Vector2(left + 30, 109), values[i], 0, -1, points, P.ink)
	draw_string(ThemeDB.fallback_font, Vector2(x, 135), captions[i], HORIZONTAL_ALIGNMENT_CENTER, width, Design.SHELL_META_SIZE, P.option_ink)
