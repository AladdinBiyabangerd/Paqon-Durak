extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
var choosing := false
var leaving := false
var picked: Array[int] = []
var offset := 0
var current := ""
var first := 0

func _stamp(epoch: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 240))
	var local := Time.get_datetime_dict_from_unix_time(epoch + bias * 60)
	return "%02d.%02d %02d:%02d" % [local.day, local.month, local.hour, local.minute]

func _now(event: Dictionary) -> int:
	return int(event.now) + floori((Time.get_ticks_msec() - int(event.received)) / 1000.0)

func _caption(ui, panel, text: String, strong := false) -> Label:
	var label = ui._label(panel, text, Design.SHELL_SECTION_SIZE if strong else Design.SHELL_BODY_SIZE,
		ui.Palette.brand if strong else ui.Palette.muted, ui._bold if strong else null)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func _button(ui, panel, text: String, icon: int, action: Callable, primary := false) -> Button:
	var button = ui._button(panel, text, action, primary)
	ui._set_icon(button, ui._glyph(icon), Design.SHELL_ICON_SIZE, ui.Palette.panel if primary else ui.Palette.accent)
	return button

func build(ui, event: Dictionary) -> bool:
	var w: Dictionary = event.window
	var key := "%s-%d-%d" % [event.tournament_id,int(event.slot),int(event.revision)]
	if key != current:
		current = key
		choosing = false
		leaving = false
		picked.clear()
	var panel = ui._card(ui._body)
	var now := _now(event)
	_caption(ui, panel, tr("CUP_TIME") % [_stamp(w.round_starts_at),_stamp(w.round_ends_at)])
	if leaving:
		_caption(ui, panel, tr("CUP_NO_REFUND"), true)
		_button(ui, panel, tr("CUP_LEAVE_CONFIRM"), ui.Glyph.EXIT, _send.bind(ui, "cup_forfeit", []))
		_button(ui, panel, tr("CANCEL"), ui.Glyph.BACK, _mode.bind(ui, ""))
		return false
	if choosing and now < (w.round_starts_at + w.round_ends_at) / 2:
		_picker(ui, panel, w, now)
		return false
	if now < int(w.round_starts_at):
		var child := int(event.slot) * 2 + int(event.seat)
		var base: int = event.bracket.winners.size()
		if event.bracket.has("leaves") and child * 2 >= base and event.bracket.leaves[child * 2 + 1 - base] == -2:
			_caption(ui, panel, tr("CUP_BYE"), true)
		_caption(ui, panel, tr("CUP_OPEN_AT") % _stamp(w.round_starts_at), true)
		_countdown(ui, panel, event, int(w.round_starts_at), false)
	elif w.match_scheduled_at > 0:
		_locked(ui, panel, event, now)
	else:
		_offers(ui, panel, event, now)
	var row = ui._line(ui._footer)
	ui._footer.get_parent().show()
	var home := _button(ui, row, tr("CUP_HOME"), ui.Glyph.HOME, ui.room_left.emit)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var leave := _button(ui, row, tr("CUP_LEAVE"), ui.Glyph.EXIT, _mode.bind(ui, "leave"))
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return true

func _offers(ui, panel, event: Dictionary, now: int) -> void:
	var w: Dictionary = event.window
	var mine: bool = w.proposer == event.bracket.self
	if mine:
		_caption(ui, panel, tr("CUP_PENDING"), true)
	if w.slots:
		for slot in w.slots:
			if mine:
				_caption(ui, panel, _stamp(slot))
			elif slot >= now:
				_button(ui, panel, tr("CUP_ACCEPT") % _stamp(slot), ui.Glyph.CLOCK, _send.bind(ui,"cup_accept",[int(slot)]))
	if not mine:
		_button(ui, panel, tr("CUP_COUNTER" if w.slots else "CUP_PROPOSE"), ui.Glyph.CLOCK, _mode.bind(ui,"pick"), true)
	_caption(ui, panel, tr("CUP_DEFAULT") % _stamp(w.round_ends_at - 10800))

func _locked(ui, panel, event: Dictionary, now: int) -> void:
	var w: Dictionary = event.window
	_caption(ui, panel, tr("CUP_AUTO" if w.automatic else "CUP_LOCKED") % _stamp(w.match_scheduled_at), true)
	if now < w.match_scheduled_at:
		_countdown(ui, panel, event, int(w.match_scheduled_at), false)
	elif now < w.grace_ends_at:
		if w.joined[int(event.seat)]:
			_caption(ui, panel, tr("CUP_TABLE_JOINED"))
		else:
			_button(ui, panel, tr("CUP_TABLE"), ui.Glyph.PLAY, _send.bind(ui,"cup_join",[]), true).name = "JoinTable"
		_countdown(ui, panel, event, int(w.grace_ends_at), true)

func _countdown(ui, panel, event: Dictionary, target: int, grace: bool) -> void:
	var label := _caption(ui, panel, "")
	var timer := Timer.new()
	label.add_child(timer)
	var update := func():
		var left := maxi(0, target - _now(event))
		var stamp := "%02d:%02d:%02d" % [floori(left / 3600.0),floori(left / 60.0) % 60,left % 60]
		label.text = tr("CUP_GRACE" if grace else "CUP_COUNTDOWN") % stamp
		if left == 0:
			timer.stop()
			ui._render.call_deferred(false)
	timer.timeout.connect(update)
	timer.start(1)
	update.call()

func _mode(ui, mode: String) -> void:
	choosing = mode == "pick"
	leaving = mode == "leave"
	offset = 0
	first = ceili((_now(ui.cup.event) + 1) / 1800.0) * 1800
	picked.clear()
	ui._render()

func _picker(ui, panel, w: Dictionary, now: int) -> void:
	_caption(ui, panel, tr("CUP_CHOOSE") + "  ·  %d/3" % picked.size(), true)
	var last := int(w.round_ends_at) - 3600
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", Design.LOBBY_GAP)
	grid.add_theme_constant_override("v_separation", Design.LOBBY_GAP)
	panel.add_child(grid)
	for i in 6:
		var at := first + (offset + i) * 1800
		if at > last:
			break
		var item = ui._selector(grid, _stamp(at).replace(" ", "\n"), ui.Glyph.CLOCK, picked.has(at), _toggle.bind(ui, at))
		item.custom_minimum_size.y = Design.TOUCH
		item.disabled = at < now or (picked.size() == 3 and not picked.has(at))
	var row = ui._line(panel)
	ui._selector(row, tr("SET_BACK"), ui.Glyph.BACK, false, _page.bind(ui,-6)).disabled = offset == 0
	ui._selector(row, tr("CUP_NEXT"), ui.Glyph.PLAY, false, _page.bind(ui,6)).disabled = first + (offset + 6) * 1800 > last
	if not picked.is_empty():
		_caption(ui, panel, " · ".join(picked.map(_stamp)))
	ui._footer.get_parent().show()
	var actions = ui._line(ui._footer)
	var cancel := _button(ui, actions, tr("CANCEL"), ui.Glyph.BACK, _mode.bind(ui,""))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var send := _button(ui, actions, tr("CUP_SEND"), ui.Glyph.ENTER, _send.bind(ui,"cup_offer",picked.duplicate()), true)
	send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send.disabled = picked.is_empty()

func _page(ui, delta: int) -> void:
	offset += delta
	ui._render(false)

func _toggle(ui, at: int) -> void:
	if picked.has(at):
		picked.erase(at)
	elif picked.size() < 3:
		picked.append(at)
	ui._render(false)

func _send(ui, action: String, slots: Array) -> void:
	choosing = false
	leaving = false
	ui.cup_command.emit(action, slots)
