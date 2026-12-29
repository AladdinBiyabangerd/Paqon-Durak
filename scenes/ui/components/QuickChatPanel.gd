extends Control

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
signal chosen(reaction: String)

const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const Style = preload("res://scenes/ui/components/TableLobbyStyle.gd")
const Pill = preload("res://scenes/ui/components/IconChoicePill.gd")
const ChatIcon = preload("res://assets/craft/chat.svg")
const ExitIcon = preload("res://assets/craft/exit.svg")
const PHRASES := ["hello", "luck", "nice", "thanks", "congrats", "again", "good", "bye"]
const EMOJI := {"laugh":"😂", "like":"👍", "cool":"😎", "wow":"😮",
	"clap":"👏", "think":"🤔", "sweat":"😅", "fire":"🔥", "crown":"👑", "diamond":"💎", "rocket":"🚀", "star":"🌟"}

# The wire format stays unchanged. Both clients select the same phrase
# variant for a given match and reaction, even after reconnecting.
var hand_id := ""
var muted := false
var next_send := 0
var heading := Label.new()
var close := Pill.new()
var mute := Pill.new()
var choices: Array[Button] = []
var bubbles := {}
var emoji_font := SystemFont.new()

func _ready() -> void:
	hide()
	z_index = 8
	draw.connect(func(): draw_rect(Rect2(Vector2.ZERO, size), Color(Style.E.ink, 0.52)))
	emoji_font.font_names = PackedStringArray(["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"])
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	var style := Design.hud()
	style.set_content_margin_all(Design.LOBBY_PADDING)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	panel.add_child(column)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", Style.Title)
	heading.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
	heading.add_theme_color_override("font_color", Style.E.text)
	column.add_child(heading)
	var phrases := _grid(column, 2)
	for key in PHRASES:
		_choice(phrases, key)
	var icons := _grid(column, 4)
	for key in EMOJI:
		_choice(icons, key)
	var actions := _grid(column, 2)
	_add(actions, mute, tr("CHAT_MUTE"), ChatIcon, _toggle)
	_add(actions, close, tr("CHAT_CLOSE"), ExitIcon, hide)

func open() -> void:
	heading.text = tr("CHAT")
	for i in PHRASES.size():
		choices[i].caption.text = _caption(PHRASES[i])
		choices[i].accessibility_name = choices[i].caption.text
		choices[i]._fit_caption()
	_style(mute, tr("CHAT_UNMUTE" if muted else "CHAT_MUTE"), ChatIcon)
	_style(close, tr("CHAT_CLOSE"), ExitIcon)
	for i in range(16, choices.size()):
		choices[i].visible = MemberStyle.vip()
	show()
	Motion.enter(self)
	_refresh_choices()
	if muted or choices[0].disabled:
		mute.grab_focus()
	else:
		choices[0].grab_focus()

func _grid(parent: Control, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.custom_minimum_size.x = Design.WIDTH - 4 * Design.LOBBY_PADDING
	for axis in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(axis, Design.LOBBY_GAP)
	parent.add_child(grid)
	return grid

func _add(grid: GridContainer, item: Pill, title: String, icon: Texture2D, action: Callable) -> void:
	_style(item, title, icon)
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.pressed.connect(action)
	grid.add_child(item)

func _style(item: Pill, title: String, icon: Texture2D) -> void:
	item.set_choice(title, icon, false, false, true)
	item.use_emerald()
	Style.Contrast.apply(item.glyph, Style.E.text)
	item.custom_minimum_size.y = maxf(Design.TOUCH, Style.ThemeKit.touch_minimum(get_window()).y)
	item.glyph.custom_minimum_size = Vector2.ONE * Design.ACTION_ICON_SIZE

func _choice(grid: GridContainer, key: String) -> void:
	var item := Pill.new()
	_add(grid, item, _caption(key), ChatIcon, _select.bind(key))
	if EMOJI.has(key):
		item.glyph.hide()
		item.caption.add_theme_font_override("font", emoji_font)
		item.caption.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
	choices.append(item)

func _caption(key: String) -> String:
	if EMOJI.has(key):
		return EMOJI[key]
	var variant := posmod((hand_id + ":" + key).hash(), 3)
	return tr("CHAT_" + key.to_upper() + ("" if variant == 0 else str(variant + 1)))

func _select(key: String) -> void:
	if not visible or muted or Time.get_ticks_msec() < next_send:
		return
	chosen.emit(key)
	hide()

func _process(_delta: float) -> void:
	if visible and not muted and choices[0].disabled and Time.get_ticks_msec() >= next_send:
		_refresh_choices()

func _refresh_choices() -> void:
	var blocked := muted or Time.get_ticks_msec() < next_send
	for item in choices:
		item.disabled = blocked
		item.surface.queue_redraw()

func _toggle() -> void:
	muted = not muted
	_style(mute, tr("CHAT_UNMUTE" if muted else "CHAT_MUTE"), ChatIcon)
	clear_chat()

func clear_chat() -> void:
	hide()
	for bubble in bubbles.values():
		bubble.queue_free()
	bubbles.clear()

func display(seat: int, key: String, at: Vector2, local: bool, reduced := false) -> void:
	if muted or (key not in PHRASES and not EMOJI.has(key)):
		return
	if bubbles.has(seat):
		bubbles[seat].queue_free()
	var bubble := PanelContainer.new()
	bubbles[seat] = bubble
	bubble.mouse_filter = MOUSE_FILTER_IGNORE
	bubble.z_index = 5
	var surface := Design.hud(local)
	surface.set_content_margin_all(Design.HUD_ICON_GAP)
	bubble.add_theme_stylebox_override("panel", surface)
	var label := Label.new()
	label.text = _caption(key)
	if not EMOJI.has(key):
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 180
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Style.E.text)
	label.add_theme_font_size_override("font_size", Design.TIMER_FONT_SIZE)
	if EMOJI.has(key):
		label.add_theme_font_override("font", emoji_font)
		label.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE + Design.LOBBY_GAP)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	bubble.add_child(label)
	get_parent().add_child(bubble)
	bubble.size = bubble.get_combined_minimum_size().max(Vector2(Design.ONLINE_SEAT_SIZE.x, Design.SHELL_SPACING + Design.LOBBY_GAP))
	bubble.position = at - bubble.size / 2
	if local:
		bubble.position.x = (Design.WIDTH - bubble.size.x) / 2
		bubble.position.y = Design.LAYOUT.hint.y + size.y - Design.HEIGHT - bubble.size.y
	else:
		bubble.position.y = at.y + Design.ONLINE_SEAT_SIZE.y / 2 + Design.HUD_ICON_GAP
	bubble.position.x = clampf(bubble.position.x, 0, Design.WIDTH - bubble.size.x)
	var tween := bubble.create_tween()
	if EMOJI.has(key):
		var compact: bool = not local and at.y < Design.LAYOUT.rival_profile.y
		if compact:
			label.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
		var extent: float = Design.SHELL_SPACING + Design.LOBBY_GAP if compact else Design.ONLINE_SEAT_SIZE.y - Design.LOBBY_GAP
		bubble.size = Vector2.ONE * extent
		bubble.pivot_offset = bubble.size / 2
		var avatar := at + Design.AVATAR_OFFSET
		var rise := 64.0 if local else minf(52.0, avatar.y - extent / 2)
		var destination := avatar - bubble.pivot_offset - Vector2(0, rise)
		var ceiling := Design.TOP_BET.end.y + 4.0
		destination.y = maxf(destination.y, ceiling + 4.0)
		if destination.y + bubble.size.y > avatar.y - Design.TURN_RING_RADIUS:
			destination.x += Design.TURN_RING_RADIUS
		destination.x = clampf(destination.x, position.x, position.x + size.x - bubble.size.x)
		bubble.position = destination
		if not reduced:
			bubble.scale = Vector2.ONE * 0.35
			bubble.position.y += 19
			bubble.rotation = -0.18
			tween.tween_property(bubble, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(bubble, "position", destination, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(bubble, "rotation", 0.0, 0.29)
			tween.tween_property(bubble, "position:y", maxf(ceiling, destination.y - 6), 1.12)
			tween.tween_property(bubble, "modulate:a", 0.0, 0.26)
			tween.parallel().tween_property(bubble, "position:y", maxf(ceiling, destination.y - 18), 0.26)
		else:
			tween.tween_interval(1.9)
	else:
		tween.tween_interval(2.5)
	tween.tween_callback(func():
		bubbles.erase(seat)
		bubble.queue_free())
