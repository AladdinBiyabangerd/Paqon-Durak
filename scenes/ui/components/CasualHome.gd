extends Control

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Palette = ThemeKit.Palette
const Design = preload("res://scripts/table_theme.gd")
const Deck = preload("res://scripts/deck.gd")
const Gift = preload("res://assets/lobby/bonus.svg")
const Play = preload("res://assets/rule-play.svg")

const Mark = preload("res://assets/lobby/paqon-ace.svg")
const Wordmark = preload("res://assets/lobby/paqon-type.svg")
const Suits = [
	preload("res://assets/lobby/club.svg"), preload("res://assets/lobby/diamond.svg"),
	preload("res://assets/lobby/heart.svg"), preload("res://assets/lobby/spade.svg")
]

var cards := Node2D.new()
var compact := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 150 if compact else 280
	add_child(cards)
	cards.draw.connect(_draw_deck)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var height := 212.0 if compact else 442.0
	var factor := minf(size.x / 384.0, size.y / height)
	if compact:
		factor = minf(factor, 1.0)
	cards.position = Vector2(size.x * 0.5, (size.y - height * factor) / 2)
	cards.scale = Vector2.ONE * factor

func _draw_deck() -> void:
	if compact:
		for i in 3:
			var offset := i - 1
			Deck.draw_card(cards, ["Q♦", "K♣", "A♥"][i],
				Vector2(78 * offset, 93 + 20 * absf(offset)), offset * 0.25, 1.55)
		return
	var badge := Rect2(-133, 26, 96, 96)
	cards.draw_style_box(ThemeKit.box(Palette.bevel, ThemeKit.CHIP_RADIUS),
		badge.grow_individual(0, 0, 0, ThemeKit.CONTROL_PADDING))
	cards.draw_style_box(ThemeKit.box(Palette.accent, ThemeKit.CHIP_RADIUS), badge)
	cards.draw_texture_rect(Mark, badge.grow(18), false)
	cards.draw_texture_rect(Wordmark, Rect2(-17, 29, 150, 90), false)
	var pivot := Vector2(0, 297)
	var offsets := [Vector2(-133, -90), Vector2(132, -52), Vector2(-148, 59), Vector2(123, 91)]
	for i in Suits.size():
		cards.draw_texture_rect(Suits[i], Rect2(pivot + offsets[i] - Vector2(18, 18), Vector2(36, 36)), false, Palette.hero_end)
	for item in [[-101, -114, 7], [119, 21, 12], [-126, -33, 11], [103, -118, 9], [-114, 99, 7]]:
		var pos := pivot + Vector2(item[0], item[1])
		var points := PackedVector2Array()
		for i in 8:
			points.append(pos + Vector2.RIGHT.rotated(i * PI / 4) * float(item[2]) * (1.0 if i % 2 == 0 else 0.31))
		cards.draw_colored_polygon(points, Palette.bright)
	cards.draw_set_transform(pivot + Vector2(0, 115), 0, Vector2(1, 0.16))
	for i in 16:
		cards.draw_circle(Vector2.ZERO, 143 - i * 6, Color(Palette.deep, 0.012), true, -1, true)
	cards.draw_set_transform(pivot - Vector2(13, 0), -0.24)
	for i in range(4, 0, -1):
		cards.draw_style_box(ThemeKit.box(Palette.edge, 12), Rect2(-70, -99 + 3*i, 140, 200))
		cards.draw_style_box(ThemeKit.box(Palette.panel, 12), Rect2(-70, -100 + 3*i, 140, 200))
	Deck.draw_card(cards, "", pivot - Vector2(13, 0), -0.24, 2.08)
	Deck.draw_card(cards, "A♠", pivot + Vector2(41, 3), 0.24, 1.96)

static func build(ui) -> void:
	var body: VBoxContainer = ui._body
	body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	var art := new()
	art.name = "CasualDeck"
	body.add_child(art)
	var row: HBoxContainer = ui._line(body)
	for item in [["HOME_BONUS", Gift, "economy"], ["HOME_SHOP", ui._glyph(ui.Glyph.CROWN), "design"],
			["GAME_RATING", ui._glyph(ui.Glyph.RANK), "ranking"], ["SHELL_RULES", ui._glyph(ui.Glyph.BOOK), "rules"]]:
		_shortcut(ui, row, item[0], item[1], item[2])
	var play_row: HBoxContainer = ui._line(body)
	play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var play: Button = ui._button(play_row, ui.tr("HOME_PLAY" if ui._room.is_empty() else "HOME_RETURN"), ui._quick_match)
	play.name = "QuickPlay"
	play.custom_minimum_size = Vector2(376, Design.action_height(ui))
	Motion.pulse(play)
	_caption(ui, play, Play, Palette.panel, 26 if ui._room.is_empty() else 21)
	for state in ["normal", "hover", "pressed"]:
		play.add_theme_stylebox_override(state, ThemeKit.gradient_box(
			Palette.accent if state != "pressed" else Palette.deep, Palette.deep, 34, 8, true))
	if ui._room.is_empty():
		var practice: Button = ui._button(body, ui.tr("PRACTICE"), ui._configure_practice)
		practice.name = "Practice"
		practice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		practice.custom_minimum_size = Vector2(264, Design.TOUCH)
		_caption(ui, practice, ui._glyph(ui.Glyph.BOT), Palette.accent, Design.SHELL_BODY_SIZE)
		for state in ["normal", "hover", "pressed"]:
			practice.add_theme_stylebox_override(state, ThemeKit.raised(Palette.tint if state == "pressed" else Palette.panel, 26))

static func _caption(ui, button: Button, texture: Texture2D, ink: Color, font_size: int) -> void:
	button.accessibility_name = button.text
	button.text = ""
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(ui._icon(ui.IconContrast.tinted(texture, ink, false), Palette.panel, 26))
	var label: Label = ui._label(row, button.accessibility_name, font_size, ink, ui._bold)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

static func _shortcut(ui, row: HBoxContainer, key: String, texture: Texture2D, page: String) -> void:
	var button: Button = ui._button(row, "", ui._show_page.bind(page))
	button.accessibility_name = ui.tr(key)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 84
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, ThemeKit.raised(Palette.tint if state == "pressed" else Palette.panel, ThemeKit.CARD_RADIUS))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size = Vector2.ONE * 44
	badge.add_theme_stylebox_override("panel", ThemeKit.box(Palette.tint, ThemeKit.CHIP_RADIUS))
	stack.add_child(badge)
	var icon: TextureRect = ui._icon(texture, Palette.panel, 28)
	if page == "ranking":
		icon.texture = ui.IconContrast.tinted(texture, Palette.gold, false)
	badge.add_child(icon)
	var label: Label = ui._label(stack, ui.tr(key), Design.SHELL_META_SIZE, Palette.brand, ui._bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
