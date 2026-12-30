extends Control

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
signal replay_requested

const Design = preload("res://scripts/table_theme.gd")
const ActionButton = preload("res://scenes/ui/components/GameActionButton.gd")
const LOSS_ART = preload("res://assets/craft/bad-hand.svg")
const PLAY_ICON = preload("res://assets/rule-play.svg")

const Style = preload("res://scenes/ui/components/TableLobbyStyle.gd")
const EXIT_ICON = preload("res://assets/craft/exit.svg")
const CHIP = preload("res://assets/lobby/chip.png")
const PAD := Design.LOBBY_PADDING
const WIDTH := Design.WIDTH - 3 * PAD
static var E = Design.E
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
var picture := Art.illustration(Art.CROWN, Design.TOUCH)
var quip := Label.new()
var summary := Label.new()
var title := Label.new()
var replay := ActionButton.new()
var leave := ActionButton.new()
var ready_count := Label.new()
var panel := PanelContainer.new()
var column := VBoxContainer.new()
var row := BoxContainer.new()
var labels := VBoxContainer.new()
var compact := false
var spectator := false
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
var format_amount: Callable
var balance_text := ""
var balance_surface := Design.hud(false, 22)
var chip_index := 0
signal coin_landed

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	fit_playfield(Design.HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.resized.connect(_center_panel)
	panel.minimum_size_changed.connect(_fit_panel)
	_build_content()
	_build_actions()
	draw.connect(func():
		if not compact:
			draw_rect(Rect2(Vector2.ZERO, size), Color(E.ink, 0.52)))
	celebration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(celebration)
	celebration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	celebration.draw.connect(_draw_win)
	set_process(false)

func _build_content() -> void:
	panel.add_child(column)
	column.add_child(row)
	for box in [column, row, labels]:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", Design.LOBBY_GAP)
	row.add_child(title)
	row.add_child(picture)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.draw.connect(func():
		if not compact:
			picture.draw_arc(picture.size / 2, picture.size.x / 2, 0, TAU, 64, E.gold, 2, true))
	row.add_child(labels)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in [title, quip, summary, ready_count]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var prominent: bool = label == title or label == summary
		label.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE if prominent else Design.SHELL_BODY_SIZE)
		label.add_theme_color_override("font_color", E.text if prominent else E.muted)
		if prominent:
			label.add_theme_font_override("font", Style.Title)
		if label != title:
			labels.add_child(label)
	ready_count.hide()

func _build_actions() -> void:
	leave.secondary = true
	for button in [replay, leave]:
		button.emerald = true
		column.add_child(button)
		button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	replay.pressed.connect(func(): replay_requested.emit())

func _configure_layout(practice: bool) -> void:
	compact = practice
	var surface := Design.hud()
	surface.bg_color = E.bg
	surface.border_color = Design.HUD_EDGE if practice else E.gold
	surface.set_content_margin_all(1 if practice else PAD)
	if Design.ThemeKit.themed():
		surface.bg_color = Design.ThemeKit.tokens.popup
	panel.add_theme_stylebox_override("panel", surface)
	row.vertical = not practice
	labels.add_theme_constant_override("separation", 0 if practice else Design.ACTION_GAP)
	var heading_parent: Container = labels if practice else row
	if title.get_parent() != heading_parent:
		title.reparent(heading_parent, false)
		heading_parent.move_child(title, 0)
	var target: Control = self if practice else column
	if replay.get_parent() != target:
		replay.reparent(target, false)
		if not practice:
			column.move_child(replay, leave.get_index())
	if practice:
		title.remove_theme_font_override("font")
	else:
		title.add_theme_font_override("font", Style.Title)
	var minimum := Design.RESULT_MODAL_SIZE.x - Design.TOUCH - 3 * Design.LOBBY_GAP if practice else WIDTH - 2 * PAD
	for label in [title, quip, summary, ready_count]:
		label.custom_minimum_size.x = minimum
		label.size.x = minimum
	title.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE if practice else Design.SHELL_TITLE_SIZE)
	leave.set_content(tr("EXIT"), EXIT_ICON)
	leave.visible = not practice
	ready_count.hide()
	picture.queue_redraw()

func show_readiness(seats: Array) -> void:
	var count := seats.filter(func(seat): return seat.role == "ready").size()
	ready_count.text = tr("REPLAY_COUNT") % [count, seats.size()]
	ready_count.show()
	picture.hide()
	quip.hide()
	_fit_panel()

func present(value: String, detail := "", face: Texture2D = null, net := 0,
		reduced := false, reason := "", practice := false) -> void:
	var win := value == "MATCH_WIN"
	if visible and compact == practice and title.text == tr(value) and summary.text == detail and shown_reason == reason:
		return
	shown_reason = reason
	spectator = value == "ONLINE_WATCH_DONE"
	_configure_layout(practice)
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
	picture.texture = portrait
	if practice:
		picture.texture = LOSS_ART if loss else Art.item(Art.CARDS if draw_game else Art.CROWN)
	quip.visible = win or loss or draw_game
	quip.text = _line_for(value, reason) if quip.visible else ""
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	replay.visible = not spectator
	summary.text = detail
	summary.visible = not detail.is_empty() and (net != 0 or not quip.visible)
	if spectator:
		summary.remove_theme_font_override("font")
	else:
		summary.add_theme_font_override("font", Style.Title)
	summary.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE if spectator else Design.SHELL_TITLE_SIZE)
	title.text = tr(value)
	if Design.ThemeKit.themed():
		var tokens := Design.ThemeKit.tokens
		title.add_theme_color_override("font_color", tokens.success if win else (tokens.error if loss else tokens.warning))
		for label in [summary, quip, ready_count]:
			label.add_theme_color_override("font_color", tokens.text)
	_layout()
	visible = true
	if not spectator:
		Motion.enter(panel)
	if loss:
		Motion.shake(picture)
	if not spectator:
		Motion.pulse(replay.surface)
	queue_redraw()

func dismiss() -> void:
	replay.disabled = false
	spectator = false
	set_process(false)
	visible = false
	celebration.hide()

func set_balance(amount: int) -> void:
	if visible and gain > 0:
		balance = amount
		balance_text = format_amount.call(amount) if format_amount.is_valid() else str(amount)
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
	var caption := balance_text if balance >= 0 else tr("LOBBY_CHIPS")
	var font := title.get_theme_default_font()
	var width := maxf(92.0, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_META_SIZE).x + 50)
	var rect := Rect2(Vector2((size.x - width) / 2, panel.position.y - 50), Vector2(width, 44))
	celebration.draw_style_box(balance_surface, rect)
	celebration.draw_texture_rect(CHIP, Rect2(rect.position + Vector2(7,12), Vector2(20,20)), false)
	celebration.draw_string(font, rect.position + Vector2(34,28), caption,
		HORIZONTAL_ALIGNMENT_LEFT, width - 40, Design.SHELL_META_SIZE, E.text)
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
	panel.size = Vector2(Design.RESULT_MODAL_SIZE.x if compact else WIDTH, panel.get_combined_minimum_size().y)
	_center_panel()

func _layout() -> void:
	var height := maxf(Design.ThemeKit.touch_minimum(get_window()).y, Design.TOUCH)
	replay.custom_minimum_size.y = Design.action_height(self) if compact else maxf(height, Design.action_height(self))
	leave.custom_minimum_size.y = height
	if compact:
		replay.size = Vector2(204, replay.custom_minimum_size.y)
		replay.position = Vector2(size.x / 2 - 72, size.y - 46 - replay.size.y / 2)
	_fit_panel()
	celebration.queue_redraw()
