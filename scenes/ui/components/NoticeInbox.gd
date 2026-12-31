extends Node

const Bell = preload("res://assets/lobby/bell.svg")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
var api := preload("res://scripts/online_connection.gd").new()
var ui
var bell: Button
var count := Label.new()
var items: Array = []
var account_uid := ""
const BASE_DELAY := 60000
var delay := BASE_DELAY
var rows := {}
var next_sync := 0
var sending := {}
var pending: Array[Dictionary] = []
var loaded := false
var failed := false
var toast: Label
var gift_pending := false
var last_gift := ""

func setup(shell) -> void:
	ui = shell
	add_child(api)
	api.economy_received.connect(_received)
	api.economy_failed.connect(_error)
	bell = ui._button(ui._header, "", open)
	bell.name = "Inbox"
	bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bell.add_child(count)
	count.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	count.offset_left = -ThemeKit.SMALL_ICON
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.custom_minimum_size.x = ThemeKit.SMALL_ICON
	reset()

func reset() -> void:
	api.stop()
	api.clear_validators()
	rows.clear()
	loaded = false
	delay = BASE_DELAY
	items.clear()
	pending.clear()
	sending = {}
	account_uid = GuestIdentity.uid
	next_sync = 0
	last_gift = ""
	gift_pending = false
	failed = false
	if is_instance_valid(toast):
		toast.queue_free()
	badge()

func badge() -> void:
	var unread := 0
	for item in items:
		if not item.opened:
			unread += 1
	count.text = str(unread)
	count.visible = unread > 0
	bell.accessibility_name = tr("SET_NOTICES") + " · " + count.text
	bell.tooltip_text = bell.accessibility_name

func style() -> void:
	ui._set_icon(bell, Bell, 26)
	bell.add_theme_color_override("icon_normal_color", ui.Emerald.text)
	bell.add_theme_stylebox_override("focus", ThemeKit.emerald_focus())
	for state in ["normal", "hover", "pressed"]:
		bell.add_theme_stylebox_override(state, ThemeKit.box(Color.TRANSPARENT if state == "normal" else ui.Emerald.panel, ThemeKit.CHIP_RADIUS))
	count.add_theme_stylebox_override("normal", ThemeKit.box(ui.Emerald.gold, ThemeKit.CHIP_RADIUS))
	count.add_theme_color_override("font_color", ui.Emerald.ink)
	badge()

func open() -> void:
	if ui.page == "inbox" or failed:
		delay = BASE_DELAY
		next_sync = 0
	sync()
	if ui.page != "inbox":
		ui._show_page("inbox")

# Called only while the lobby is safe to update, never over a match.
func sync() -> void:
	if account_uid != GuestIdentity.uid:
		reset()
	if ui._background or ui._fullscreen or not ui.is_visible_in_tree():
		return
	if account_uid.is_empty() or api.active or GuestIdentity.changing:
		return
	if gift_pending and pending.is_empty() and not ui._loading:
		gift_pending = false
		ui.profile_invalidated.emit()
		ui._request_data("profile")
		return
	if Time.get_ticks_msec() < next_sync:
		return
	next_sync = Time.get_ticks_msec() + delay
	sending = pending.front() if not pending.is_empty() else {}
	if sending.is_empty():
		api.start("inbox", {})
	else:
		api.clear_validators()
		api.start("community", sending)

func event(id: String, opened: bool) -> void:
	if account_uid != GuestIdentity.uid:
		reset()
	var command := {"action":"inbox_open" if opened else "inbox_received", "code":id}
	if not pending.has(command):
		pending.append(command)
	next_sync = 0
	sync()

func _error(_key: String) -> void:
	failed = true
	next_sync = Time.get_ticks_msec() + 15000
	if ui.page == "inbox":
		ui._render(false)

func _received(data: Dictionary) -> void:
	if account_uid != GuestIdentity.uid:
		reset()
		return
	var recovering := failed
	if data.get("unchanged", false) and sending.is_empty():
		failed = false
		_backoff()
		if recovering and ui.page == "inbox":
			ui._render(false)
		return
	if not data.get("items") is Array:
		_error("")
		return
	failed = false
	var first := not loaded
	loaded = true
	var previous := items
	items = data.items
	if previous == items and sending.is_empty() and not first:
		_backoff()
	else:
		delay = BASE_DELAY
		next_sync = Time.get_ticks_msec() + delay
	if sending.has("code"):
		pending.pop_front()
		GuestIdentity.acknowledge_notice(sending.code)
		for item in items:
			if item.id == sending.code:
				if sending.action == "inbox_open":
					_route(item)
				elif not item.opened:
					_announce(item)
				break
	if not pending.is_empty():
		next_sync = 0
	badge()
	for item in items:
		if item.category == "gift":
			if last_gift != item.id:
				gift_pending = true
				last_gift = item.id
			break
	if ui.page == "inbox":
		if recovering or first or (previous.is_empty() != items.is_empty()):
			ui._render(false)
		elif previous != items:
			_update_rows()

func _backoff() -> void:
	delay = mini(delay * 2, 300000)
	next_sync = 0 if not pending.is_empty() else Time.get_ticks_msec() + delay

func _copy(item: Dictionary) -> Dictionary:
	var lang := TranslationServer.get_locale().get_slice("_", 0)
	var localized: Dictionary = item.payload.get(lang, {})
	return item.payload.az if localized.get("title", "").is_empty() else localized

func _announce(item: Dictionary) -> void:
	if not ui.visible or ui.page == "inbox" or is_instance_valid(toast):
		return
	toast = Label.new()
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.text = _copy(item).body
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_stylebox_override("normal", ui.TableStyle.card())
	toast.add_theme_color_override("font_color", ui.Emerald.text)
	toast.size.x = ui._header.size.x
	toast.position = Vector2(-bell.position.x, bell.size.y + Design.LOBBY_GAP)
	toast.z_index = 5
	bell.add_child(toast)
	get_tree().create_timer(4.0).timeout.connect(toast.queue_free)

func _route(item: Dictionary) -> void:
	match item.payload.route:
		"balance": ui._show_page("design", "diamonds")
		"shop": ui._show_page("design", "chips")
		"friends": ui._show_page("friends")
		"bonus": ui._show_page("economy")
		"vip": ui._show_page("design", "vip")
		"tournament": ui._show_page("tournament")
		"home": ui.select_tab(ui.Tab.PROFILE, false)
		_:
			if ui.page != "inbox":
				ui._show_page("inbox")

func build() -> void:
	var row = ui.TableStyle.heading(ui, tr("SET_NOTICES"), Bell, true)
	var refresh = ui._button(row, "", open)
	ui.TableStyle.round_icon(ui, refresh, ui.Glyph.REFRESH)
	refresh.accessibility_name = tr("RETRY")
	if failed:
		ui._label(ui._body, tr("INBOX_ERROR"))
	elif items.is_empty():
		ui._label(ui._body, tr("MEMBER_WAIT" if api.active and not loaded else "INBOX_EMPTY"))
	rows.clear()
	_update_rows()

func _update_rows() -> void:
	var retained := {}
	for item in items:
		var row: Dictionary = rows.get(item.id, {})
		if row.is_empty() or row.item != item or not is_instance_valid(row.panel):
			if not row.is_empty():
				_remove_row(row)
			row = {"item":item, "panel":_create_row(item)}
		retained[item.id] = row
		# Place after the heading, in server order, without losing scroll or focus.
		if row.panel.get_index() != retained.size():
			ui._body.move_child(row.panel, retained.size())
	for id in rows:
		if not retained.has(id):
			_remove_row(rows[id])
	rows = retained

func _remove_row(row: Dictionary) -> void:
	if is_instance_valid(row.panel):
		ui._body.remove_child(row.panel)
		row.panel.queue_free()

func _create_row(item: Dictionary) -> PanelContainer:
	var box = ui._card(ui._body)
	var copy := _copy(item)
	var title: String = copy.title if item.opened else tr("INBOX_NEW") + " · " + copy.title
	ui._label(box, title, Design.SHELL_SECTION_SIZE, ui.Emerald.text, ui._bold)
	ui._label(box, copy.body)
	var action = ui._button(box, tr("INBOX_OPEN"), event.bind(item.id, true), not item.opened)
	var icons := {"gift":ui.Home.Gift, "cup":ui._glyph(ui.Glyph.RANK), "news":Bell}
	ui._set_icon(action, icons.get(item.payload.icon, Bell), 24)
	return box.get_parent()
