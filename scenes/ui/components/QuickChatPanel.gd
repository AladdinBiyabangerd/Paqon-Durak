extends Control

signal faces_changed
signal chosen(reaction: String)

const R = preload("res://scripts/reactions.gd")
const D = preload("res://scripts/table_theme.gd")
const Pill = preload("res://scenes/ui/components/IconChoicePill.gd")
const SEND_INTERVAL_MS := 1000
const HOLD_MS := 480
var library := R.new()
var next_send := 0
var muted := false
var panel := PanelContainer.new()
var grid := GridContainer.new()
var tabs := GridContainer.new()
var choices: Array[Button] = []
var bubbles := {}
var pack := ""
var start := Vector2.ZERO
var tracking := false
var pressed_key := ""
var deadline := 0
var suppress := false
var trigger := Pill.new()
var edge := float(D.TOUCH)

func _ready() -> void:
	hide()
	z_index = 8
	mouse_filter = MOUSE_FILTER_IGNORE
	var style := D.hud()
	style.set_content_margin_all(D.LOBBY_GAP)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", D.LOBBY_GAP)
	panel.add_child(column)
	for group in [grid, tabs]:
		column.add_child(group)
		group.columns = 5
		for axis in ["h_separation","v_separation"]:
			group.add_theme_constant_override(axis, D.LOBBY_GAP)
	resized.connect(_place)
	panel.minimum_size_changed.connect(_place)
	visibility_changed.connect(_reset_press)
	trigger.hide()
	trigger.use_emerald()
	trigger.pressed.connect(open)
	trigger.mouse_default_cursor_shape = CURSOR_POINTING_HAND

func sync_trigger(enabled: bool, right_edge: float, center_y: float) -> void:
	trigger.visible = enabled and not muted
	if not trigger.visible:
		clear_chat()
		return
	var label := tr("MATCH_STICKERS")
	if trigger.caption.text != label:
		trigger.set_choice(label, R.texture("laugh"), false, false, true)
	trigger.custom_minimum_size = Vector2(D.TURN_ACTION_SIZE.x, D.action_height(self)).max(D.ThemeKit.touch_minimum(get_window()))
	trigger.size = trigger.custom_minimum_size
	trigger.position = Vector2(right_edge - trigger.size.x, center_y - trigger.size.y / 2)

func refresh_palette() -> void:
	var style := D.hud()
	if D.ThemeKit.themed():
		style.bg_color = D.ThemeKit.tokens.popup
	style.set_content_margin_all(D.LOBBY_GAP)
	panel.add_theme_stylebox_override("panel", style)

func open() -> void:
	if muted:
		return
	if visible:
		hide()
		return
	library.restore(GuestIdentity.uid)
	show()
	show_pack("favorites")

func _place() -> void:
	if not visible:
		return
	panel.size = panel.get_combined_minimum_size()
	var bottom: float = D.LAYOUT.hint.y + size.y - D.HEIGHT
	panel.position = Vector2((size.x - panel.size.x) / 2, maxf(D.LOBBY_GAP, bottom - panel.size.y))

func show_pack(value: String) -> void:
	_reset_press()
	var packs := R.packs()
	pack = value if value in packs else "favorites"
	choices.clear()
	for group in [grid, tabs]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	var items := library.keys(pack)
	grid.columns = 4 if items.size() <= 8 else 5
	tabs.columns = mini(5, packs.size())
	var rows := ceili(float(items.size()) / grid.columns) + ceili(float(packs.size()) / tabs.columns)
	var available: float = D.LAYOUT.hint.y + size.y - D.HEIGHT - D.MATCH_SEAT_Y - D.MATCH_SEAT_HEIGHT / 2
	var fit := floorf((available - (rows + 2) * D.LOBBY_GAP) / rows)
	edge = maxf(minf(D.TOUCH, fit), D.ThemeKit.touch_minimum(get_window()).x)
	edge = minf(edge, floorf((size.x - 6 * D.LOBBY_GAP) / 5))
	for key in items:
		var item := _tile(grid, R.texture(key), _name_for(key), key in library.pinned)
		item.accessibility_description = tr("REACTION_PIN")
		item.button_down.connect(_hold.bind(key))
		item.pressed.connect(_select.bind(key))
		choices.append(item)
	for id in packs:
		var image := R.HEART if id == "favorites" else R.texture(library.keys(id)[0])
		var title: String = R.Art.PACKS.get(id, {"favorites":tr("REACTION_FAV"),"free":tr("REACTIONS"),"vip":"VIP"}.get(id))
		var tab := _tile(tabs, image, title, id == pack)
		if id == "favorites":
			tab.glyph.modulate = D.E.accent
		tab.pressed.connect(show_pack.bind(id))
	_refresh_choices()
	_place()
	if not choices.is_empty() and not choices[0].disabled:
		choices[0].grab_focus()

func _name_for(key: String) -> String:
	if R.Art.valid(key):
		return "%s · %d" % [R.Art.PACKS[key.left(-2)], int(key.right(1)) + 1]
	return tr("EMOTE_" + key.to_upper())

func _tile(parent: GridContainer, image: Texture2D, label: String, selected: bool) -> Pill:
	var item := Pill.new()
	item.toggle_mode = true
	item.set_choice("", R.HEART, selected, false, true)
	parent.add_child(item)
	item.use_emerald()
	item.glyph.material = null
	item.glyph.texture = image
	item.glyph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.caption.hide()
	item.accessibility_name = label
	item.add_theme_stylebox_override("focus", D.ThemeKit.emerald_focus())
	item.custom_minimum_size = Vector2.ONE * edge
	item.glyph.custom_minimum_size = Vector2.ONE * (edge - (D.LOBBY_GAP if parent == grid else D.SHELL_SPACING))
	return item

func _reset_press() -> void:
	tracking = false
	pressed_key = ""
	suppress = false

func _hold(key: String) -> void:
	suppress = false
	pressed_key = key
	deadline = Time.get_ticks_msec() + HOLD_MS

func intercept(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed:
			if not panel.get_rect().has_point(point):
				if not trigger.get_rect().has_point(point + position):
					hide()
				return true
			_reset_press()
			tracking = true
			start = point
		elif tracking:
			tracking = false
			pressed_key = ""
			var delta := point - start
			if absf(delta.x) > D.MATCH_FACE_SIZE and absf(delta.x) > absf(delta.y):
				var packs := R.packs()
				show_pack(packs[posmod(packs.find(pack) - signi(int(delta.x)), packs.size())])
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and tracking and start.distance_to(get_global_transform_with_canvas().affine_inverse() * event.position) > D.LOBBY_GAP:
		pressed_key = ""
		suppress = true
	return true

func _process(_delta: float) -> void:
	for bubble in bubbles.values():
		if bubble.has_meta("motion") and bubble.get_meta("motion").is_running():
			faces_changed.emit()
			break
	if not visible:
		return
	var now := Time.get_ticks_msec()
	if not choices.is_empty() and choices[0].disabled and now >= next_send:
		_refresh_choices()
	if not pressed_key.is_empty() and now >= deadline:
		if R.allowed(pressed_key):
			library.remember(pressed_key, true)
		show_pack(pack)
		suppress = true

func _refresh_choices() -> void:
	for item in choices:
		item.disabled = muted or Time.get_ticks_msec() < next_send
		item.surface.queue_redraw()

func _select(key: String) -> void:
	pressed_key = ""
	if suppress or not visible or muted or Time.get_ticks_msec() < next_send or not R.allowed(key):
		return
	chosen.emit(key)
	hide()

func clear_chat() -> void:
	hide()
	for bubble in bubbles.values():
		bubble.queue_free()
	bubbles.clear()

func display(seat: int, key: String, local: bool, reduced := false) -> void:
	if muted:
		return
	var image := R.texture(key)
	if image == null:
		return
	if local:
		library.remember(key)
	if bubbles.has(seat):
		bubbles[seat].queue_free()
	var item := TextureRect.new()
	item.texture = image
	item.hide()
	add_child(item)
	bubbles[seat] = item
	R.Art.animate(item, key.left(-2) if R.Art.valid(key) else "sticker_cats", reduced)
	if item.has_meta("motion"):
		var motion: Tween = item.get_meta("motion")
		motion.finished.connect(faces_changed.emit)
	var life := item.create_tween()
	life.tween_interval(2.0)
	life.tween_callback(func():
		if bubbles.get(seat) == item:
			bubbles.erase(seat)
			faces_changed.emit()
		item.queue_free())
	faces_changed.emit()
