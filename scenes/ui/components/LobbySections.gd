extends RefCounted

const Deck = preload("res://scripts/deck.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Palette = ThemeKit.Palette
static var E = ThemeKit.Emerald
const Cup = preload("res://assets/lobby/cup.png")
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
	var goal: VBoxContainer = ui._card(ui._body)
	ui._label(goal, ui.tr("GAME_RULE_GOAL"), Design.SHELL_SECTION_SIZE, E.accent, ui.BrandFont)
	ui._label(goal, ui.tr("GAME_RULE_INTRO"), Design.SHELL_BODY_SIZE, E.text)
	var panel: VBoxContainer = ui._card(ui._body)
	var rules := [["ATTACK", "RULES_LEAD"], ["DEFEND", "RULES_COVER"]]
	if ui._settings.mode == "perevodnoy":
		rules.append(["TRANSFER_SHORT", "GAME_RULE_TRANSFER"])
	rules.append_array([["MATCH_DONE", "GAME_RULE_LIMIT"], ["PASS", "GAME_RULE_PASS"], ["TAKE", "GAME_RULE_TAKE"]])
	for pair in rules:
		var body := VBoxContainer.new()
		panel.add_child(body)
		ui._label(body, ui.tr(pair[0]), Design.SHELL_SECTION_SIZE, E.accent, ui.BrandFont)
		ui._label(body, ui.tr(pair[1]), Design.SHELL_BODY_SIZE, E.text)
		if pair[0] == "ATTACK":
			var example := ui._line(panel) as HBoxContainer
			example.alignment = BoxContainer.ALIGNMENT_CENTER
			_example(example, ["7♠", "9♠"])
			var hint := ui._label(example, ui.tr("RULES_MATCH"), Design.SHELL_META_SIZE, E.accent, ui._bold) as Label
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

static func center_message(ui, message: String, hint := "") -> void:
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	ui._body.add_child(column)
	var title: Label = ui._label(column, message, Design.SHELL_TITLE_SIZE, E.text, ui.BrandFont)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not hint.is_empty():
		ui._label(column, hint).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func ranks(ui, entries: Array) -> void:
	if entries.is_empty():
		if ui.page == "ranking":
			center_message(ui, ui.tr("ECONOMY_EMPTY"), ui.tr("RANK_START"))
			ui._footer.get_parent().show()
			var play := ui._button(ui._footer, ui.tr("PLAY_NOW"), ui._quick_match, true) as Button
			ui._set_icon(play, ui._glyph(ui.Glyph.PLAY), ThemeKit.SMALL_ICON, E.ink)
		else:
			ui._label(ui._body, ui.tr("ECONOMY_EMPTY")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	if ui.page == "ranking":
		_leader(ui, entries[0])
	var list := ui._card(ui._body) as VBoxContainer
	for i in entries.size():
		_rank_row(ui, list, entries[i], i + 1)

static func _rank_row(ui, list: VBoxContainer, entry: Dictionary, place: int) -> void:
	var row: HBoxContainer = ui._line(list)
	if place > 1:
		row.draw.connect(func():
			var y := -floorf(Design.LOBBY_GAP * 0.5)
			row.draw_line(Vector2(0, y), Vector2(row.size.x, y), E.edge))
	var position: Label = ui._single_line(row, str(place), E.accent)
	position.custom_minimum_size.x = Design.SHELL_SECTION_SIZE
	position.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	position.add_theme_font_override("font", ui._bold)
	var portrait: TextureRect = ui._icon(Art.portrait(place), Color.WHITE, ThemeKit.MIN_TOUCH_DP)
	row.add_child(portrait)
	portrait.draw.connect(func():
		portrait.draw_arc(portrait.size * 0.5, portrait.size.x * 0.5, 0, TAU, 64, E.gold, 2, true))
	var label := ui._single_line(row, str(entry.name), E.text) as Label
	label.add_theme_font_override("font", ui._bold)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ui._single_line(row, ui.tr("ECONOMY_WINS") % int(entry.wins), E.text)

static func _leader(ui, entry: Dictionary) -> void:
	var hero := Control.new()
	hero.custom_minimum_size.y = Design.SHELL_HERO_HEIGHT
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._body.add_child(hero)
	hero.draw.connect(func():
		var rect := Rect2(Vector2.ZERO, hero.size).grow_individual(Design.LOBBY_PADDING, 0, Design.LOBBY_PADDING, 0)
		var source := Vector2(Cup.get_width(), Cup.get_width() * rect.size.y / rect.size.x)
		hero.draw_texture_rect_region(Cup, rect, Rect2(0, 160, source.x, source.y)))
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(E.bg, 0), E.bg])
	var fade := ThemeKit.backdrop(gradient)
	hero.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -Design.SHELL_NAV_HEIGHT
	fade.offset_left = -Design.LOBBY_PADDING
	fade.offset_right = Design.LOBBY_PADDING
	var score := HBoxContainer.new()
	hero.add_child(score)
	score.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	score.offset_top = -ThemeKit.MIN_TOUCH_DP
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	var player: Label = ui._single_line(score, str(entry.name), E.text)
	player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var wins: Label = ui._single_line(score, " · " + ui.tr("ECONOMY_WINS") % int(entry.wins), E.text)
	for label in [player, wins]:
		label.add_theme_font_override("font", ui.BrandFont)
		label.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
		label.add_theme_color_override("font_shadow_color", E.bg)
	var width: float = ui.BrandFont.get_string_size(player.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_TITLE_SIZE).x
	var fit := func():
		var available := score.size.x - wins.get_combined_minimum_size().x - score.get_theme_constant("separation")
		player.custom_minimum_size.x = clampf(ceilf(width), 0, maxf(available, 0))
	score.resized.connect(fit)
	fit.call()
