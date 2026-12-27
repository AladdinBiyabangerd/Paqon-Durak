extends RefCounted

const Deck = preload("res://scripts/deck.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Palette = ThemeKit.Palette
const Design = preload("res://scripts/table_theme.gd")

static func banner(ui, title: String, body: String, picture: int, big := false) -> VBoxContainer:
	var card := ui._card(ui._body) as VBoxContainer
	var panel := card.get_parent() as PanelContainer
	panel.add_theme_stylebox_override("panel", ThemeKit.gradient_box(
		Palette.panel, Palette.gold_tint if picture == Art.CROWN else Palette.hero_end, ThemeKit.CARD_RADIUS, Design.LOBBY_PADDING, false, true))
	var row := ui._line(card) as HBoxContainer
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	row.add_child(column)
	if not title.is_empty():
		ui._label(column, ui.tr(title), 24 if big else Design.SHELL_SECTION_SIZE, Palette.brand, ui._bold)
	if not body.is_empty():
		ui._label(column, ui.tr(body), Design.SHELL_BODY_SIZE, Palette.muted)
	row.add_child(Art.illustration(picture, 158 if big else 104))
	return column

static func spotlight(ui, picture: int, limit: int) -> void:
	var center := Control.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.y = 120
	ui._body.add_child(center)
	var art := Art.illustration(picture, 0)
	center.add_child(art)
	center.resized.connect(func():
		art.size = Vector2.ONE * minf(limit, minf(center.size.x, center.size.y))
		art.position = (center.size - art.size) * 0.5)

static func rules(ui) -> void:
	banner(ui, "GAME_RULE_GOAL", "GAME_RULE_INTRO", Art.BOOK)
	ui._body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	for pair in [["ATTACK", ui.Glyph.THROW, "RULES_LEAD"], ["DEFEND", ui.Glyph.CARDS, "RULES_COVER"],
			["PASS", ui.Glyph.EXIT, "GAME_RULE_PASS"], ["TAKE", ui.Glyph.ADJACENT, "GAME_RULE_TAKE"]]:
		var panel := ui._card(ui._body) as VBoxContainer
		var row := ui._line(panel) as HBoxContainer
		ui._badge(row, ui._glyph(pair[1]), Palette.tint, ThemeKit.SMALL_ICON, Design.ACTION_PADDING * 2)
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(body)
		ui._label(body, ui.tr(pair[0]), Design.SHELL_BODY_SIZE, Palette.brand, ui._bold)
		ui._label(body, ui.tr(pair[2]), Design.SHELL_BODY_SIZE)
		if pair[0] == "ATTACK":
			var example := ui._line(panel) as HBoxContainer
			example.alignment = BoxContainer.ALIGNMENT_CENTER
			_example(example, ["7♠", "9♠"])
			var hint := ui._label(example, ui.tr("RULES_MATCH"), Design.SHELL_META_SIZE, Palette.deep, ui._bold) as Label
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_example(example, ["7♦", "9♣"])

static func _example(row: Container, values: Array) -> void:
	var area := Control.new()
	area.custom_minimum_size = Vector2(Design.SHELL_TILE_HEIGHT, Design.TOUCH)
	row.add_child(area)
	var cards := Node2D.new()
	area.add_child(cards)
	area.resized.connect(cards.queue_redraw)
	cards.draw.connect(func():
		for index in values.size():
			var offset := Vector2((index - 0.5) * Design.ACTION_PADDING * 2, 0)
			Deck.draw_card(cards, values[index], area.size / 2 + offset, 0, 0.62))

static func seats(ui, room: Dictionary) -> int:
	var count := 0
	var names: Array = room.get("nicknames", [])
	var heading := ui._section_header(ui.tr("ROOM_PLAYERS"), ui._glyph(ui.Glyph.PEOPLE)) as HBoxContainer
	var grid := GridContainer.new()
	grid.columns = 2
	for axis in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(axis, Design.LOBBY_GAP)
	ui._body.add_child(grid)
	for i in room.occupied.size():
		var occupied := bool(room.occupied[i])
		count += int(occupied)
		var card := ui._card(grid) as VBoxContainer
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := ui._line(card) as HBoxContainer
		if occupied:
			var face: Texture2D = ui.portrait.face if i == room.seat else room.get("faces",{}).get(i)
			row.add_child(ui._icon(face if face else Art.portrait(1 + i % 5), Color.WHITE, 44))
		else:
			ui._badge(row, ui._glyph(ui.Glyph.AVATAR), Palette.tint, 24, 44)
		var labels := VBoxContainer.new()
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(labels)
		ui._label(labels, ui.tr("LOBBY_SEAT") % (i + 1), Design.SHELL_META_SIZE)
		var status := "YOU" if i == room.seat else ("LOBBY_OCCUPIED" if occupied else "LOBBY_EMPTY")
		var display: String = ui.tr(status)
		if occupied and i != room.seat and i < names.size() and not str(names[i]).is_empty():
			display = str(names[i]).trim_prefix("Paqon_")
		var player := ui._single_line(labels, display, Palette.brand) as Label
		player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		player.add_theme_font_override("font", ui._bold)
	ui._single_line(heading, "%d / %d" % [count, room.occupied.size()], Palette.deep)
	return count

static func ranks(ui, entries: Array) -> void:
	var first := 0
	if ui.page == "ranking":
		if entries.is_empty():
			banner(ui, "ECONOMY_EMPTY", "RANK_START", Art.CROWN)
		else:
			_leader(ui, entries[0])
			first = 1
	if entries.is_empty():
		if ui.page == "ranking":
			ui._footer.get_parent().show()
			var play := ui._button(ui._footer, ui.tr("PLAY_NOW"), ui._quick_match, true) as Button
			ui._set_icon(play, ui._glyph(ui.Glyph.PLAY), ThemeKit.SMALL_ICON, Palette.panel)
		else:
			ui._label(ui._body, ui.tr("ECONOMY_EMPTY")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	if entries.size() == first:
		return
	var list := ui._card(ui._body) as VBoxContainer
	for i in range(first, entries.size()):
		var row := ui._line(list) as HBoxContainer
		row.custom_minimum_size.y = ThemeKit.BADGE_SIZE
		ui._stat(row, str(i + 1), ui.Glyph.RANK, Palette.gold_tint if i == 0 else Palette.tint,
			Palette.gold_ink if i == 0 else Palette.deep)
		row.add_child(ui._icon(Art.portrait(i + 1), Color.WHITE, 44))
		var label := ui._single_line(row, str(entries[i].name), Palette.brand) as Label
		label.add_theme_font_override("font", ui._bold)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ui._single_line(row, ui.tr("ECONOMY_WINS") % int(entries[i].wins), Palette.deep)

static func _leader(ui, entry: Dictionary) -> void:
	var card := ui._card(ui._body) as VBoxContainer
	var panel := card.get_parent() as PanelContainer
	panel.add_theme_stylebox_override("panel", ThemeKit.gradient_box(
		Palette.panel, Palette.gold_tint, ThemeKit.CARD_RADIUS, Design.LOBBY_PADDING, false, true))
	card.add_child(Art.illustration(Art.CROWN, 104))
	var portrait := ui._icon(Art.portrait(1), Color.WHITE, 84) as TextureRect
	card.add_child(portrait)
	var title := ui._single_line(card, str(entry.name), Palette.brand) as Label
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_override("font", ui._bold)
	title.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	var score := ui._line(card) as HBoxContainer
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	ui._stat(score, "1", ui.Glyph.RANK, Palette.panel, Palette.gold_ink)
	ui._single_line(score, ui.tr("ECONOMY_WINS") % int(entry.wins), Palette.gold_ink)
