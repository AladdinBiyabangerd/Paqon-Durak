extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const TreePanel = preload("res://scenes/ui/components/TournamentTree.gd")
const Champion = preload("res://scenes/ui/components/TournamentChampion.gd")
var event := {}
var schedule := preload("res://scenes/ui/components/TournamentSchedule.gd").new()
var last_draw := ""
var previous: Array = []
var celebrated := ""
var celebration_start := 0

func build(ui) -> void:
	var rules: Dictionary = ui._profile.get("tournament", {})
	var state := str(event.get("state", ""))
	if state == "champion":
		_champion(ui, rules)
		return
	if state in ["advanced","schedule"] and event.has("bracket"):
		_tree(ui)
		return
	ui._section_header(tr("CUP_TITLE"), ui._glyph(ui.Glyph.RANK))
	if not state.is_empty():
		_status(ui, state)
	if rules.is_empty() or not ui._data_error.is_empty():
		if ui._loading:
			ui._status_card(tr("MEMBER_WAIT"), ui.Glyph.CLOCK)
		else:
			ui._status_card(tr(ui._data_error if not ui._data_error.is_empty() else "CUP_UNAVAILABLE"), ui.Glyph.REFRESH)
			ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("profile"))
		return
	var total := int(event.get("required_players",rules.get("required_players",rules.get("size",8))))
	var count := int(event.get("count",rules.get("count",0)))
	var queued := state.is_empty() and bool(rules.get("queued", false))
	if queued:
		ui._status_card(tr("CUP_JOINED") % [count,total], ui.Glyph.RANK)
	elif state.is_empty() and not rules.active:
		ui._status_card(tr("CUP_COUNT") % [count,total,maxi(total-count,0)], ui.Glyph.PEOPLE)
	var prize = ui.Sections.banner(ui, "CUP_PRIZE", "", ui.Art.CROWN)
	var payout = ui._line(prize)
	payout.add_child(ui._icon(ui._glyph(ui.Glyph.ALMAZ), ui.Palette.panel))
	var amount = ui._label(payout, tr("DIAMOND_COUNT") % ui._amount(int(rules.prize)),
		Design.SHELL_TITLE_SIZE, ui.Palette.deep, ui._bold)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stages = ui._card(ui._body)
	ui._label(stages, tr("CUP_RULES") % total, Design.SHELL_BODY_SIZE, ui.Palette.brand, ui._bold).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stages(ui, stages, total)
	if not ui._waiting.is_empty():
		return
	if queued:
		var waiting = ui._card(ui._body)
		ui._label(waiting, tr("CUP_ENTRY") % (tr("DIAMOND_COUNT") % str(int(rules.entry))))
		ui._label(waiting, tr("CUP_RULE_INFO"))
		_action(ui, tr("CUP_CANCEL"), ui.Glyph.REMOVE, ui.queue_cancelled.emit, false)
		return
	var info = ui._card(ui._body)
	var entry := tr("DIAMOND_COUNT") % str(int(rules.entry))
	ui._label(info, tr("CUP_FEE") % (tr("DIAMOND_COUNT") % str(int(rules.fee))))
	if not rules.active:
		ui._label(info, tr("CUP_RULE_INFO"))
		ui._label(info, tr("CUP_ENTRY") % entry, Design.SHELL_BODY_SIZE, ui.Palette.ink, ui._bold)
		ui._label(info, tr("CUP_TERMS"))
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

func round_name(total: int, number: int, short := false) -> String:
	var remaining := nearest_po2(total) >> (number - 1)
	if remaining == 2:
		return tr("CUP_ROUND_3")
	if short and remaining == 8:
		return tr("CUP_QUARTER")
	if short or remaining > 8:
		return "1/%d " % (remaining >> 1) + tr("CUP_ROUND_3")
	return tr("CUP_ROUND_2" if remaining == 4 else "CUP_ROUND_1")

func _stages(ui, panel, total: int) -> void:
	var line = ui._line(panel)
	var remaining := nearest_po2(total)
	var number := 1
	while remaining >= 2:
		if line.get_child_count() == 3:
			line = ui._line(panel)
		var step := VBoxContainer.new()
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(step)
		var row = ui._line(step)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		ui._stat(row, str(mini(total,remaining)), ui.Glyph.PEOPLE, ui.Palette.tint, ui.Palette.muted)
		var title = ui._label(step, round_name(total,number,remaining >= 8))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		remaining >>= 1
		number += 1

func _status(ui, state: String) -> void:
	var text := tr(ui._waiting) if state == "connecting" else tr("CUP_" + state.to_upper())
	var glyph = ui.Glyph.CLOCK
	match state:
		"eliminated":
			text = text % round_name(int(event.get("required_players",8)), int(event.round))
			glyph = ui.Glyph.RANK
		"advanced":
			glyph = ui.Glyph.PLAY
	ui._status_card(text, glyph)

func _action(ui, title: String, icon: int, callback: Callable, primary := true) -> void:
	ui._footer.get_parent().show()
	var button = ui._button(ui._footer, title, callback, primary)
	button.name = "TournamentAction"
	ui._set_icon(button, ui._glyph(icon), Design.SHELL_ICON_SIZE, ui.Palette.panel if primary else ui.Palette.accent)
	button.disabled = ui._loading

func _join(ui, rules: Dictionary, cancel := false) -> void:
	if not ui._waiting.is_empty() or ui._loading or not ui._room.is_empty():
		return
	ui.requested.emit("tournament", {"players": 2, "deck": 36, "mode": "podkidnoy",
		"speed": "normal", "throw": "all", "entry": int(rules.entry), "resume_only": bool(rules.active),
		"tournament_id": str(rules.get("tournament_id", "")), "cancel_queue": cancel})

func _tree(ui) -> void:
	var header = ui._section_header(tr("CUP_TREE"), ui._glyph(ui.Glyph.RANK))
	var compact: bool = ui.size.x / maxf(1,ui.size.y) > 0.65
	var row = header if compact else ui._line(ui._body)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", ui.LobbyTheme.gradient_box(ui.Palette.accent, ui.Palette.deep,
		ui.LobbyTheme.CHIP_RADIUS, Design.LOBBY_GAP, true))
	row.add_child(pill)
	var title = ui._label(pill, "  " + round_name(int(event.get("required_players",8)), int(event.round), compact) + "  ", Design.SHELL_SECTION_SIZE if compact else Design.SHELL_TITLE_SIZE, ui.Palette.panel, ui._bold)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	if event.has("window") and not schedule.build(ui,event):
		return
	var panel = ui._card(ui._body)
	panel.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tree := TreePanel.new()
	if event.bracket.winners.size() > 16:
		var scroll := ScrollContainer.new()
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(scroll)
		scroll.add_child(tree)
		var index: int = event.bracket.leaves.find(event.bracket.self)
		scroll.set_deferred("scroll_horizontal",maxi(0,index * 44 - 160))
	else:
		panel.add_child(tree)
	var id := str(event.tournament_id)
	tree.configure(ui, event.bracket, previous if last_draw == id else [])
	previous = event.bracket.winners
	last_draw = id
	if not event.has("window"):
		_strip(ui, tr("CUP_OPPONENT"), ui.Glyph.CLOCK, false)
	_strip(ui, tr("CUP_REWARD") % (tr("DIAMOND_COUNT") % str(int(event.prize))), ui.Glyph.ALMAZ, true)

func _strip(ui, text: String, icon: int, gold: bool) -> void:
	var panel = ui._card(ui._body)
	var style = panel.get_parent().get_theme_stylebox("panel")
	if gold:
		style.bg_color = ui.Palette.gold_tint
	var row = ui._line(panel)
	row.custom_minimum_size.y = Design.SHELL_SECTION_SIZE * 2
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(ui._icon(ui._glyph(icon), ui.Palette.panel))
	var title = ui._label(row, text, Design.SHELL_SECTION_SIZE, ui.Palette.brand, ui._bold)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_OFF

func _champion(ui, rules: Dictionary) -> void:
	ui._section_header(tr("CUP_TITLE"), ui._glyph(ui.Glyph.RANK))
	var view := Champion.new()
	ui._body.add_child(view)
	var id := str(event.get("tournament_id", "preview"))
	if celebrated != id:
		celebrated = id
		celebration_start = Time.get_ticks_msec()
	view.configure(ui, int(event.prize), (Time.get_ticks_msec() - celebration_start) / 1000.0)
	ui._footer.get_parent().show()
	var home = ui._button(ui._footer, tr("CUP_HOME"), ui._show_page.bind(""), true)
	home.name = "CupHome"
	ui._set_icon(home, ui._glyph(ui.Glyph.HOME), Design.SHELL_ICON_SIZE, ui.Palette.panel)
	if rules.is_empty() or not ui._data_error.is_empty():
		_action(ui, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, ui._request_data.bind("profile"), false)
	elif ui._diamond_balance < int(rules.entry) or rules.active:
		_action(ui, tr("CUP_TITLE"), ui.Glyph.RANK, ui._show_page.bind("tournament", "vip", false), false)
	else:
		var title := tr("CUP_AGAIN") % (tr("DIAMOND_COUNT") % str(int(rules.entry)))
		_action(ui, title, ui.Glyph.REFRESH, _join.bind(ui, rules), false)
	ui._footer.get_node("TournamentAction").disabled = ui._loading
