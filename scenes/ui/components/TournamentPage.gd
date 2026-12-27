extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const ROUNDS := ["CUP_ROUND_1", "CUP_ROUND_2", "CUP_ROUND_3"]
var event := {}

func build(ui) -> void:
	ui._section_header(tr("CUP_TITLE"), ui._glyph(ui.Glyph.RANK))
	var rules: Dictionary = ui._profile.get("tournament", {})
	var state := str(event.get("state", ""))
	if not state.is_empty():
		_status(ui, state)
	if rules.is_empty() or not ui._data_error.is_empty():
		if ui._loading:
			ui._status_card(tr("MEMBER_WAIT"), ui.Glyph.CLOCK)
		else:
			ui._status_card(tr(ui._data_error if not ui._data_error.is_empty() else "CUP_UNAVAILABLE"), ui.Glyph.REFRESH)
			ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("profile"))
		return
	var prize = ui.Sections.banner(ui, "CUP_PRIZE", "", ui.Art.CROWN)
	var payout = ui._line(prize)
	payout.add_child(ui._icon(ui._glyph(ui.Glyph.ALMAZ), ui.Palette.panel))
	var amount = ui._label(payout, tr("DIAMOND_COUNT") % ui._amount(int(rules.prize)),
		Design.SHELL_TITLE_SIZE, ui.Palette.deep, ui._bold)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stages = ui._card(ui._body)
	ui._label(stages, tr("CUP_RULES"), Design.SHELL_BODY_SIZE, ui.Palette.brand, ui._bold).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stages(ui, stages, int(event.get("round", 0)))
	if not ui._waiting.is_empty():
		if state == "queue":
			var waiting = ui._card(ui._body)
			var row = ui._line(waiting)
			row.add_theme_constant_override("separation", ui.LobbyTheme.CONTROL_PADDING)
			for index in 8:
				var filled := index < int(event.count)
				var slot = ui._icon(ui._glyph(ui.Glyph.AVATAR), ui.Palette.panel, ui.LobbyTheme.SMALL_ICON)
				slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if not filled:
					slot.texture = ui.IconContrast.tinted(slot.texture, ui.Palette.edge, false)
				row.add_child(slot)
			ui._label(waiting, tr("CUP_ENTRY") % (tr("DIAMOND_COUNT") % str(int(rules.entry))))
			_action(ui, tr("CANCEL"), ui.Glyph.BACK, ui.queue_cancelled.emit, false)
		return
	var info = ui._card(ui._body)
	var entry := tr("DIAMOND_COUNT") % str(int(rules.entry))
	ui._label(info, tr("CUP_FEE") % (tr("DIAMOND_COUNT") % str(int(rules.fee))))
	if not rules.active:
		ui._label(info, tr("CUP_ENTRY") % entry, Design.SHELL_BODY_SIZE, ui.Palette.ink, ui._bold)
	if not rules.active and ui._diamond_balance < int(rules.entry):
		var missing := int(rules.entry) - int(ui._diamond_balance)
		ui._label(info, tr("CUP_MISSING") % missing, Design.SHELL_META_SIZE, ui.Palette.deep)
		if ui._profile.get("first_daily_diamond", false) and not ui._profile.get("daily_claimed", false):
			_action(ui, tr("FIRST_BONUS") % int(ui._profile.daily_chips), ui.Glyph.ALMAZ, ui._request_data.bind("bonus"))
			return
		_action(ui, tr("CUP_BUY"), ui.Glyph.ALMAZ, ui._show_page.bind("design", "diamonds"))
	else:
		var title := tr("CUP_RETURN") if rules.active else tr("CUP_JOIN") % entry
		_action(ui, title, ui.Glyph.PLAY, _join.bind(ui, rules))

func _stages(ui, panel, current: int) -> void:
	var line = ui._line(panel)
	for index in ROUNDS.size():
		var step := VBoxContainer.new()
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if index == 0:
			step.size_flags_stretch_ratio = 1.35
		line.add_child(step)
		var active := index + 1 == current
		var ink: Color = ui.Palette.deep if active else ui.Palette.muted
		var row = ui._line(step)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		ui._stat(row, str(8 >> index), ui.Glyph.PEOPLE, ui.Palette.tint, ink)
		if active:
			row.add_child(ui._icon(ui._glyph(ui.Glyph.PLAY), ui.Palette.panel, ui.LobbyTheme.SMALL_ICON))
		var title = ui._label(step, tr(ROUNDS[index]), Design.SHELL_BODY_SIZE, ink, ui._bold if active else null)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _status(ui, state: String) -> void:
	var text := tr(ui._waiting) if state == "connecting" else tr("CUP_" + state.to_upper())
	var glyph = ui.Glyph.CLOCK
	match state:
		"queue":
			text = text % int(event.count)
		"champion":
			text = text % (tr("DIAMOND_COUNT") % str(int(event.prize)))
			glyph = ui.Glyph.CROWN
		"eliminated":
			text = text % tr(ROUNDS[int(event.round) - 1])
			glyph = ui.Glyph.RANK
		"advanced":
			glyph = ui.Glyph.PLAY
	ui._status_card(text, glyph)

func _action(ui, title: String, icon: int, callback: Callable, primary := true) -> void:
	ui._footer.get_parent().show()
	var button = ui._button(ui._footer, title, callback, primary)
	button.name = "TournamentAction"
	ui._set_icon(button, ui._glyph(icon), Design.SHELL_ICON_SIZE, ui.Palette.panel if primary else ui.Palette.accent)
	button.disabled = primary and ui._loading

func _join(ui, rules: Dictionary) -> void:
	if not ui._waiting.is_empty() or ui._loading or not ui._room.is_empty():
		return
	ui.requested.emit("tournament", {"players": 2, "deck": 36, "mode": "podkidnoy",
		"speed": "normal", "throw": "all", "entry": int(rules.entry), "resume_only": bool(rules.active)})
