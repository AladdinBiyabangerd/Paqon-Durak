extends Control

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
signal replay_requested

const Design = preload("res://scripts/table_theme.gd")
const ActionButton = preload("res://scenes/ui/components/GameActionButton.gd")
const LOSS_ART = preload("res://assets/craft/bad-hand.svg")
const PLAY_ICON = preload("res://assets/rule-play.svg")

const Art = preload("res://scenes/ui/components/TerraceArt.gd")
var picture := Art.illustration(Art.CROWN, Design.TOUCH)
var quip := Label.new()
var summary := Label.new()
var title := Label.new()
var replay := ActionButton.new()
var panel := PanelContainer.new()
const Badge = preload("res://scenes/ui/components/ChipBadge.gd")
var celebration := Control.new()
var portrait: Texture2D
var elapsed := 0.0
var gain := 0
var last_line := {}
var shown_reason := ""

func _line_for(result: String, reason: String) -> String:
	if reason in ["left", "disconnect"]:
		return tr("END_" + reason.to_upper())
	var group := "DRAW" if result == "MATCH_DRAW" else ("WIN" if result == "MATCH_WIN" else "LOSS")
	if result == "MATCH_LOST_TIME" or reason == "timeout":
		group = "THEIR_TIME" if result == "MATCH_WIN" else "MY_TIME"
	var pick: int = (int(last_line.get(group, -1)) + 1) % 3
	last_line[group] = pick
	return tr(group + "_QUIP" + ("" if pick == 0 else str(pick + 1)))

var balance := -1
var chip_index := 0
signal coin_landed

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	fit_playfield(Design.HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Design.pearl_panel())
	add_child(panel)
	panel.resized.connect(_center_panel)
	panel.minimum_size_changed.connect(_fit_panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	panel.add_child(row)
	row.add_child(picture)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 0)
	row.add_child(labels)
	for label in [title, quip, summary]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = Design.RESULT_MODAL_SIZE.x - Design.TOUCH - 3 * Design.LOBBY_GAP
		label.size.x = label.custom_minimum_size.x
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE if label == title else Design.SHELL_META_SIZE)
		label.add_theme_color_override("font_color", Design.PALETTE.ink if label == title else Design.CARD_BACK_SHADE)
		labels.add_child(label)
	add_child(replay)
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	replay.pressed.connect(func(): replay_requested.emit())
	replay.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	_layout()

	celebration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(celebration)
	celebration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	celebration.draw.connect(_draw_win)
	set_process(false)

func present(value: String, detail := "", face: Texture2D = null, net := 0, reduced := false, reason := "") -> void:
	var win := value == "MATCH_WIN"
	if visible and title.text == tr(value) and summary.text == detail and shown_reason == reason:
		return
	shown_reason = reason
	portrait = face if face else Art.portrait(0)
	chip_index = 0
	elapsed = 2.0 if reduced else 0.0
	gain = net
	balance = -1
	celebration.visible = win
	set_process(win and not reduced)
	celebration.queue_redraw()
	var loss := value in ["MATCH_LOSS", "MATCH_LOST_TIME"]
	var draw_game := value == "MATCH_DRAW"
	picture.visible = true
	picture.texture = LOSS_ART if loss else Art.item(Art.CARDS if draw_game else Art.CROWN)
	quip.visible = win or loss or draw_game
	quip.text = _line_for(value, reason) if quip.visible else ""
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	summary.text = detail
	summary.visible = not detail.is_empty() and (net != 0 or not quip.visible)
	title.text = tr(value)
	_layout()
	visible = true
	Motion.enter(panel)
	if loss:
		Motion.shake(picture)
	Motion.pulse(replay.surface)
	queue_redraw()

func dismiss() -> void:
	replay.disabled = false
	set_process(false)
	visible = false
	celebration.hide()

func set_balance(amount: int) -> void:
	if visible and gain > 0:
		balance = amount
		celebration.queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if gain > 0 and chip_index < 3 and elapsed >= 0.98 + 0.22 * chip_index:
		chip_index += 1
		coin_landed.emit()
	celebration.queue_redraw()
	if elapsed >= 1.65:
		set_process(false)

func _draw_win() -> void:
	var center := Vector2(Design.LOBBY_GAP + Design.ONLINE_SEAT_SIZE.x / 2, size.y - 46) + Design.AVATAR_OFFSET
	var enter := ease(clampf(elapsed / 0.32, 0, 1), 0.32)
	var drop := smoothstep(0, 0.42, elapsed)
	var bounce := sin(PI * clampf((elapsed - 0.42) / 0.23, 0, 1))
	var crown := center - Vector2(0, 32 + (1 - drop) * 44 + bounce * 5)
	celebration.draw_set_transform(crown, -0.20 * (1 - drop) - 0.08, Vector2.ONE)
	celebration.draw_texture_rect(Art.item(Art.CROWN), Rect2(-20,-20,40,40), false, Color(Design.PAPER, enter))
	celebration.draw_set_transform(Vector2.ZERO)
	for i in 22:
		var t := (elapsed - (i % 5) * 0.065) / 1.18
		if t <= 0 or t >= 1:
			continue
		var x := size.x * (0.09 + 0.82 * float(i * 7 % 23) / 22.0)
		var y := panel.position.y - 28 - 96 * sin(t * PI) + t * 100
		var color: Color = [Design.PALETTE.accent, Design.PAPER_EDGE, Design.PAPER][i % 3]
		celebration.draw_set_transform(Vector2(x, y), t * TAU + i, Vector2.ONE)
		celebration.draw_rect(Rect2(-3, -6, 6, 12), Color(color, sin(PI * t)))
	celebration.draw_set_transform(Vector2.ZERO)
	var burst := clampf((elapsed - 0.32) / 0.76, 0, 1)
	if burst > 0 and burst < 1:
		for i in 14:
			var ray := Vector2.from_angle(TAU * i / 14)
			var p := center + ray * (21 + 17 * burst) * Vector2(1.3, 0.65)
			celebration.draw_line(p, p + ray * 8, Color(Design.PALETTE.fiş, sin(PI * burst)), 3, true)
	if gain > 0 and (elapsed < 1.6 or balance >= 0):
		_draw_chips(center)

func _draw_chips(center: Vector2) -> void:
	var width := maxf(92.0, ThemeDB.fallback_font.get_string_size(str(balance), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 56.0)
	var rect := Rect2(Vector2((size.x - width) / 2, panel.position.y - 50), Vector2(width, 44))
	if balance >= 0:
		Badge.draw_badge(celebration, rect, balance)
	else:
		celebration.draw_style_box(Design.pearl_panel(), rect)
		celebration.draw_texture_rect(Badge.COIN, Rect2(rect.position + Vector2(7,12), Vector2(20,20)), false)
		celebration.draw_string(ThemeDB.fallback_font, rect.position + Vector2(34,28), tr("LOBBY_CHIPS"),
			HORIZONTAL_ALIGNMENT_LEFT, 96, Design.SHELL_META_SIZE, Design.PALETTE.ink)
	for i in 9:
		var t := (elapsed - 0.42 - i * 0.055) / 0.56
		if t <= 0 or t >= 1:
			continue
		var side := 1 if i % 2 == 0 else -1
		var p := center.lerp(rect.position + Vector2(17, 22), t)
		p.x += side * (24 + i * 3) * sin(PI * t)
		var extent := Vector2(9 + 15 * absf(cos(TAU * t)), 24)
		celebration.draw_texture_rect(Badge.COIN, Rect2(p - extent / 2, extent), false)

func fit_playfield(height: float, width := Design.WIDTH) -> void:
	position.x = (Design.WIDTH - width) / 2.0
	size = Vector2(width, height)
	if is_node_ready():
		_layout()

func _center_panel() -> void:
	panel.position = (size - panel.size) * 0.5

func _fit_panel() -> void:
	# Wrapped labels can shrink once the row receives its final width.
	panel.size = Vector2(Design.RESULT_MODAL_SIZE.x, panel.get_combined_minimum_size().y)
	_center_panel()

func _layout() -> void:
	_fit_panel()
	replay.size = Vector2(204, Design.action_height(self))
	replay.position = Vector2(size.x / 2 - 72, size.y - 46 - replay.size.y / 2)
	celebration.queue_redraw()
