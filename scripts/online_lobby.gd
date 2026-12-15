extends PanelContainer

signal requested(kind: String, settings: Dictionary)
signal start_requested(fill_with_bots: bool)
signal closed

const Design = preload("res://scripts/table_theme.gd")
const Deck = preload("res://scripts/deck.gd")
const Craft = preload("res://scripts/table_craft.gd")
const Palette = Design.PALETTE

var content := VBoxContainer.new()
var code: LineEdit
var feedback: Label
var room_code := ""
var settings: Dictionary = {}

func _ready() -> void:
	var theme_style := Deck.box(Palette.panel, Design.LAYOUT.radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		theme_style.set_content_margin(side, Design.LOBBY_PADDING)
	add_theme_stylebox_override("panel", theme_style)
	var lobby_theme := Theme.new()
	lobby_theme.default_font_size = 16
	for type in ["Button", "LineEdit", "Label", "PopupMenu"]:
		for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			lobby_theme.set_color(color, type, Palette.ink)
	for type in ["Button", "LineEdit", "PopupMenu"]:
		for style in ["normal", "hover", "pressed", "read_only", "panel"]:
			var box := Craft.panel(false, "hover" if style == "hover" else "normal").duplicate() as StyleBoxTexture
			box.content_margin_left = Design.LOBBY_GAP
			box.content_margin_right = Design.LOBBY_GAP
			lobby_theme.set_stylebox(style, type, box)
	theme = lobby_theme
	add_child(content)
	content.add_theme_constant_override("separation", Design.LOBBY_GAP)
	hide()

func configure(selected_settings: Dictionary) -> void:
	_clear()
	settings = selected_settings.duplicate()
	_title("ONLINE")
	_pair("LOBBY_PUBLIC", _request.bind("public"), "LOBBY_CREATE", _request.bind("create"))
	var row := HBoxContainer.new()
	content.add_child(row)
	code = LineEdit.new()
	code.placeholder_text = tr("LOBBY_CODE")
	code.accessibility_name = tr("LOBBY_CODE")
	code.max_length = 6
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(code)
	_button(row, "LOBBY_JOIN", _request.bind("join"))
	_button(row, "LOBBY_WATCH", _request.bind("watch"))
	_add_feedback()
	_button(content, "CANCEL", func(): closed.emit())
	show()

func show_room(view: Dictionary) -> void:
	_clear()
	room_code = view.room_code
	_title("LOBBY_PRIVATE")
	var code_line := _caption(room_code, 32)
	code_line.add_theme_color_override("font_color", Palette.accent)
	_button(content, "LOBBY_COPY", func(): DisplayServer.clipboard_set(room_code))
	var options: Dictionary = view.options
	var speed_label := "FAST" if options.speed == "fast" else "NORMAL"
	var mode_label := "PODKIDNOY" if options.mode == "podkidnoy" else "TRANSFER_SHORT"
	var throw_label := "LOBBY_NEIGHBORS" if options.throw == "neighbors" else "LOBBY_ALL"
	_caption("%s · %s · %s\n%s · %s %s" % [
		options.deck, tr(speed_label) % (12 if options.speed == "fast" else 18), tr(mode_label), tr(throw_label), options.entry, tr("LOBBY_CHIPS")], 15)
	var occupied := 0
	for i in view.occupied.size():
		var status := "LOBBY_EMPTY"
		if view.occupied[i]:
			occupied += 1
			status = "YOU" if i == int(view.seat) else "LOBBY_OCCUPIED"
		_caption("%s  ·  %s" % [tr("LOBBY_SEAT") % (i + 1), tr(status)], 16)
	_add_feedback()
	if view.host:
		var start := _button(content, "LOBBY_START", func(): start_requested.emit(false))
		start.disabled = occupied < 2
		if occupied < view.occupied.size():
			var fill := _button(content, "LOBBY_BOTS", func(): start_requested.emit(true))
			fill.disabled = occupied < 2
	else:
		_caption(tr("LOBBY_WAIT_HOST"), 16)
	_button(content, "EXIT", func(): closed.emit())
	show()

func show_error(key: String) -> void:
	if is_instance_valid(feedback):
		feedback.text = tr(key)

func _clear() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

func _title(key: String) -> void:
	var label := _caption(tr(key), 26)
	label.add_theme_font_override("font", preload("res://assets/Fraunces.ttf"))

func _caption(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = Design.LOBBY_WIDTH - 2 * Design.LOBBY_PADDING
	label.add_theme_font_size_override("font_size", font_size)
	content.add_child(label)
	return label

func _button(parent: Container, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _pair(left_key: String, left: Callable, right_key: String, right: Callable) -> void:
	var row := HBoxContainer.new()
	content.add_child(row)
	_button(row, left_key, left)
	_button(row, right_key, right)

func _add_feedback() -> void:
	feedback = _caption("", 14)
	feedback.add_theme_color_override("font_color", Palette.accent)

func _request(kind: String) -> void:
	var room := code.text.strip_edges().to_upper()
	if kind in ["join", "watch"] and room.length() != 6:
		show_error("LOBBY_INVALID_CODE")
		return
	var options := settings.duplicate()
	options.code = room
	if kind in ["create", "public"]:
		var legacy: bool = kind == "public" and options.players == 2 and options.mode == "podkidnoy" and options.throw == "all"
		if kind == "public" and options.entry > 0:
			show_error("LOBBY_ENTRY_PRIVATE")
			return
		if options.deck == 24 and options.players > 3 or options.deck == 52 and not legacy:
			show_error("LOBBY_INVALID_DECK")
			return
	requested.emit(kind, options)
