extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const CupArt = preload("res://assets/lobby/cup.png")
static var E = preload("res://scripts/lobby_theme.gd").Emerald
const TreePanel = preload("res://scenes/ui/components/TournamentTree.gd")
const Champion = preload("res://scenes/ui/components/TournamentChampion.gd")
var event := {}
var showing_rules := false
var schedule := preload("res://scenes/ui/components/TournamentSchedule.gd").new()
var last_draw := ""
var previous: Array = []
var celebrated := ""
var celebration_start := 0

func build(ui) -> void:
	var rules: Dictionary = ui._profile.get("tournament", {})
	var state := str(event.get("state", ""))
	if state in ["champion","eliminated"]:
		_result(ui, rules, state)
		return
	if state in ["advanced","schedule"] and event.has("bracket"):
		_tree(ui)
		return
	var unavailable: bool = rules.is_empty() or not ui._data_error.is_empty()
	ui.TableStyle.heading(ui, tr("CUP_TITLE"), ui._glyph(ui.Glyph.RANK))
	if not unavailable:
		_banner(ui, int(rules.prize))
	if not state.is_empty():
		_status(ui, state)
	if unavailable:
		if not ui._loading:
			ui._status_card(tr(ui._data_error if not ui._data_error.is_empty() else "CUP_UNAVAILABLE"), ui.Glyph.REFRESH)
			ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("profile"))
		return
	var needs_diamonds: bool = not rules.active and ui._diamond_balance < int(rules.entry)
	var queued := state.is_empty() and bool(rules.get("queued", false))
	_registration(ui, rules, state, queued, needs_diamonds)
	if ui._waiting.is_empty():
		_entry(ui, rules, queued, needs_diamonds)

func _registration(ui, rules: Dictionary, state: String, queued: bool, needs_diamonds: bool) -> void:
	var total := int(event.get("required_players",rules.get("required_players",rules.get("size",8))))
	var count := int(event.get("count",rules.get("count",0)))
	if queued:
		ui._status_card(tr("CUP_JOINED") % [count,total], ui.Glyph.RANK)
	elif state.is_empty() and not rules.active:
		var row = ui._line(ui._body)
		var left = ui._label(row, tr("CUP_REMAINING") % maxi(total-count,0), Design.SHELL_SECTION_SIZE, E.text, ui.TableStyle.Title)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ui._icon(ui.TableStyle.icon(ui._glyph(ui.Glyph.PEOPLE)), Color.WHITE))
		ui._label(row, "%d / %d" % [count, total], Design.SHELL_BODY_SIZE, E.text, ui._bold).autowrap_mode = TextServer.AUTOWRAP_OFF
	if rules.active and not queued:
		return
	if not queued and needs_diamonds and ui._waiting.is_empty():
		_note(ui, tr("CUP_MISSING") % (int(rules.entry) - int(ui._diamond_balance)), E.accent)
	_progress(ui, total, count)
	if showing_rules and state.is_empty():
		_note(ui, tr("CUP_DRAW_INFO"))
		_note(ui, tr("CUP_RULE_INFO"))
		_note(ui, tr("CUP_TERMS"))
		ui._selector(ui._body, tr("SET_BACK"), ui.Glyph.BACK, false, _toggle_rules.bind(ui))
		return
	var tree := TreePanel.new()
	tree.preview_seats(ui, total, count)
	_mount(ui, tree)

func _progress(ui, total: int, count: int) -> void:
	var progress := HBoxContainer.new()
	progress.add_theme_constant_override("separation", 3)
	ui._body.add_child(progress)
	for i in mini(total, 16):
		var segment := ColorRect.new()
		segment.custom_minimum_size.y = Design.LOBBY_GAP
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.color = E.gold if i * total < count * mini(total, 16) else E.panel
		progress.add_child(segment)

func _toggle_rules(ui) -> void:
	showing_rules = not showing_rules
	ui._render(false)

func _entry(ui, rules: Dictionary, queued: bool, needs_diamonds: bool) -> void:
	var entry := tr("DIAMOND_COUNT") % str(int(rules.entry))
	if not rules.active or queued:
		if not showing_rules:
			var total := int(rules.get("required_players",rules.get("size",8)))
			ui._selector(ui._body, tr("CUP_RULES") % total, ui.Glyph.BOOK, false, _toggle_rules.bind(ui)).name = "CupRules"
		_note(ui, tr("CUP_ENTRY") % entry, E.muted)
	if queued:
		_action(ui, tr("CUP_CANCEL"), ui.Glyph.REMOVE, ui.queue_cancelled.emit, false)
		return
	if needs_diamonds:
		if ui._profile.get("first_daily_diamond", false) and not ui._profile.get("daily_claimed", false):
			_action(ui, tr("FIRST_BONUS") % int(ui._profile.daily_chips), ui.Glyph.ALMAZ, ui._request_data.bind("bonus"))
			return
		_action(ui, tr("CUP_BUY"), ui.Glyph.ALMAZ, ui._show_page.bind("design", "diamonds"))
	else:
		var title := tr("CUP_RETURN") if rules.active else tr("CUP_JOIN") % entry
		_action(ui, title, ui.Glyph.PLAY if rules.active else ui.Glyph.ALMAZ, _join.bind(ui, rules))

func round_name(total: int, number: int, short := false) -> String:
	var remaining := nearest_po2(total) >> (number - 1)
	if remaining == 2:
		return tr("CUP_ROUND_3")
	if short and remaining == 8:
		return tr("CUP_QUARTER")
	if short or remaining > 8:
		return "1/%d " % (remaining >> 1) + tr("CUP_ROUND_3")
	return tr("CUP_ROUND_2" if remaining == 4 else "CUP_ROUND_1")

func _note(ui, text: String, color: Color = E.text) -> void:
	var label = ui._label(ui._body, text, Design.SHELL_BODY_SIZE, color, ui._bold if color != E.muted else null)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _banner(ui, prize: int) -> void:
	var row = ui._line(ui._body)
	row.custom_minimum_size.y = Design.SHELL_TILE_HEIGHT
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([E.bg, Color(E.bg, 0)])
	var fade := GradientTexture1D.new()
	fade.gradient = gradient
	row.draw.connect(func():
		var rect := Rect2(Vector2.ZERO, row.size).grow_individual(0, Design.LOBBY_PADDING, Design.LOBBY_PADDING, 0)
		var width := rect.size.y * CupArt.get_width() / 445.0
		rect.position.x = rect.size.x - width
		rect.size.x = width
		row.draw_texture_rect_region(CupArt, rect, Rect2(0, 133, CupArt.get_width(), 445))
		rect.size.x *= 0.38
		row.draw_texture_rect(fade, rect, false))
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var title = ui._label(column, tr("CUP_PRIZE"), Design.SHELL_BODY_SIZE, E.text, ui._bold)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var amount = ui._label(column, tr("DIAMOND_COUNT") % ui._amount(prize), Design.SHELL_TITLE_SIZE, E.accent, ui._bold)
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF
	amount.accessibility_name = tr("CUP_PRIZE") + " · " + amount.text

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
	if primary:
		var width: float = ui.TableStyle.Title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_TITLE_SIZE).x
		var space: float = ui._body.size.x - Design.SHELL_ICON_SIZE - Design.LOBBY_GAP * 3
		button.add_theme_font_size_override("font_size", clampi(floori(Design.SHELL_TITLE_SIZE * space / maxf(1, width)), 16, Design.SHELL_TITLE_SIZE))
	if icon == ui.Glyph.ALMAZ:
		button.icon = ui.GemIcon
		ui._center_action(button, Design.SHELL_ICON_SIZE)
	else:
		ui._set_icon(button, ui._glyph(icon))
	button.disabled = ui._loading

func _join(ui, rules: Dictionary, cancel := false) -> void:
	if not ui._waiting.is_empty() or ui._loading or not ui._room.is_empty():
		return
	ui.requested.emit("tournament", {"players": 2, "deck": 36, "mode": "podkidnoy",
		"speed": "normal", "throw": "all", "entry": int(rules.entry), "resume_only": bool(rules.active),
		"tournament_id": str(rules.get("tournament_id", "")), "cancel_queue": cancel})

func _tree(ui) -> void:
	var heading = ui.TableStyle.heading(ui, tr("CUP_TREE"), ui._glyph(ui.Glyph.RANK))
	if event.get("quick", false):
		schedule.navigation(ui, heading)
	var row = ui._line(ui._body)
	var count := int(event.get("required_players",8))
	var remaining := nearest_po2(count) >> (int(event.round) - 1)
	var title = ui._label(row, round_name(count, int(event.round), remaining >= 8),
		Design.SHELL_SECTION_SIZE, E.accent, ui.TableStyle.Title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(ui._icon(ui.GemIcon, Color.WHITE))
	var prize = ui._label(row, tr("DIAMOND_COUNT") % ui._amount(int(event.prize)), Design.SHELL_SECTION_SIZE, E.text, ui._bold)
	prize.autowrap_mode = TextServer.AUTOWRAP_OFF
	var position: int = ui._body.get_child_count()
	if event.has("window") and not schedule.build(ui,event):
		if schedule.choosing and event.bracket.winners.size() <= 8:
			var preview := TreePanel.new()
			preview.configure(ui, event.bracket, event.bracket.winners)
			ui._body.move_child(_mount(ui, preview), position)
		return
	var tree := TreePanel.new()
	var id := str(event.tournament_id)
	tree.configure(ui, event.bracket, previous if last_draw == id else [])
	var panel := _mount(ui, tree)
	ui._body.move_child(panel, position)
	previous = event.bracket.winners
	last_draw = id
	if not event.has("window"):
		ui._status_card(tr("CUP_OPPONENT"), ui.Glyph.CLOCK)

func _mount(ui, tree: TreePanel) -> Control:
	var panel = ui._card(ui._body)
	panel.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	if tree.leaves.size() > 8:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT * 4
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(scroll)
		scroll.add_child(tree)
		tree.follow_player(scroll)
	else:
		panel.add_child(tree)
	return panel.get_parent()

func _champion(ui) -> void:
	var view := Champion.new()
	ui._body.add_child(view)
	var id := str(event.get("tournament_id", "preview"))
	if celebrated != id:
		celebrated = id
		celebration_start = Time.get_ticks_msec()
	view.configure(ui, int(event.prize), (Time.get_ticks_msec() - celebration_start) / 1000.0)

func _result(ui, rules: Dictionary, state: String) -> void:
	ui.TableStyle.heading(ui, tr("CUP_RESULT"), ui._glyph(ui.Glyph.RANK))
	if state == "champion":
		_champion(ui)
	else:
		_status(ui, state)
	if event.has("bracket"):
		var tree := TreePanel.new()
		tree.configure(ui, event.bracket, previous if last_draw == event.get("tournament_id","") else [])
		_mount(ui, tree)
	ui._footer.get_parent().show()
	var home = ui._button(ui._footer, tr("CUP_HOME"), ui._show_page.bind(""), false)
	home.name = "CupHome"
	ui._set_icon(home, ui._glyph(ui.Glyph.HOME), Design.SHELL_ICON_SIZE, ui.Palette.panel)
	if rules.is_empty() or not ui._data_error.is_empty():
		_action(ui, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, ui._request_data.bind("profile"), false)
	elif ui._diamond_balance < int(rules.entry) or rules.active:
		_action(ui, tr("CUP_TITLE"), ui.Glyph.RANK, ui._show_page.bind("tournament", "vip", false), false)
	else:
		var title := tr("CUP_AGAIN") % (tr("DIAMOND_COUNT") % str(int(rules.entry)))
		_action(ui, title, ui.Glyph.REFRESH, _join.bind(ui, rules), true)
	ui._footer.move_child(home, -1)
	ui._footer.get_node("TournamentAction").disabled = ui._loading
