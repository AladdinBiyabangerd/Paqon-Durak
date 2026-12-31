extends Control

const Renderer = preload("res://scenes/ui/remote/LobbyLayoutRenderer.gd")
const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const Palette = ThemeKit.Palette
static var Emerald = ThemeKit.Emerald
const Courtyard = preload("res://assets/lobby/courtyard.png")
const Design = preload("res://scripts/table_theme.gd")
const Deck = preload("res://scripts/deck.gd")
const Gift = preload("res://assets/lobby/bonus.svg")

const Mark = preload("res://assets/lobby/brand-mark.png")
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
	cards.draw_texture_rect(Mark, badge, false)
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

# Reserve the strip above the neon lettering for the translucent home controls.
const HEADER_ART := 0.10

static func draw_header(ui) -> void:
	if not ui._home_row.visible:
		return
	var bar: Control = ui._header.get_parent()
	var rect := Rect2(0, 0, bar.size.x, bar.size.y + ui._home_row.size.y)
	var bg: Color = Emerald.bg.darkened(0.24)
	bar.draw_rect(rect, bg)
	var image: TextureRect = ui.home_art
	if not is_instance_valid(image) or not image.texture is AtlasTexture or not image.get_rect().has_area():
		return
	var crop := image.texture as AtlasTexture
	var scale_factor := maxf(image.size.x / crop.region.size.x, image.size.y / crop.region.size.y)
	var width := image.size.x / scale_factor
	var source := Rect2((crop.region.size.x - width) * 0.5, 0, width, crop.region.position.y)
	var band := Rect2((rect.size.x - image.size.x) / 2, 0, image.size.x, source.size.y * scale_factor)
	band.position.y = rect.size.y - band.size.y
	# Mirror the sky above its top edge to fill the safe strip without stretching it.
	var sky := Rect2(band.position.x, 0, band.size.x, band.position.y)
	var sky_source := Rect2(source.position, Vector2(width, minf(source.size.y * 0.45, sky.size.y / scale_factor)))
	bar.draw_set_transform(band.position, 0, Vector2(1, -1))
	bar.draw_texture_rect_region(crop.atlas, Rect2(Vector2.ZERO, sky.size), sky_source)
	bar.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	bar.draw_rect(sky, Color(bg, 0.87))
	# Overlap the scroll edge by one canvas unit to cover fractional pixel rounding.
	bar.draw_texture_rect_region(crop.atlas, band.grow_side(SIDE_BOTTOM, 1), source)
	bar.draw_polygon(PackedVector2Array([band.position, Vector2(band.end.x, band.position.y),
		band.end, Vector2(band.position.x, band.end.y)]), PackedColorArray([Color(bg, 0.87), Color(bg, 0.87),
		Color(bg, 0.05), Color(bg, 0.05)]))

static func _courtyard(ui, body: VBoxContainer, banner: bool, background: Texture2D) -> void:
	var art := Control.new()
	art.name = "CasualDeck"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.custom_minimum_size.y = Design.SHELL_HERO_HEIGHT if banner or ui.size.y < 800 else 280
	body.add_child(art)
	var image := TextureRect.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero: Texture2D = ui.Themes.hero(ui.home_theme, background)
	image.texture = hero if hero else Courtyard
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_left = -Design.LOBBY_PADDING
	image.offset_right = Design.LOBBY_PADDING
	if art.get_index() == 0:
		image.offset_top = -Design.LOBBY_PADDING
	if not background and (banner or ui.home_theme != "default" or art.get_index() == 0):
		var crop := AtlasTexture.new()
		crop.atlas = image.texture
		image.texture = crop
		image.resized.connect(_frame_courtyard.bind(image, crop))
		_frame_courtyard(image, crop)
		if art.get_index() == 0:
			ui.home_art = image
			image.resized.connect(ui._header.get_parent().queue_redraw)
	var logo := TextureRect.new()
	logo.texture = Mark
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.accessibility_name = ProjectSettings.get_setting("application/config/name")
	logo.size = Vector2.ONE * ThemeKit.BADGE_SIZE
	logo.position = Vector2(Design.LOBBY_PADDING, Design.LOBBY_PADDING)
	image.add_child(logo)
	logo.visible = background != null
	if ui.home_theme != "default" and not background:
		var decor := preload("res://scenes/ui/remote/SeasonDecor.gd").new()
		image.clip_contents = true
		image.add_child(decor)
		decor.configure(ui.home_theme, not ui.reduced_motion)
	var bg: Color = ui.Themes.colors(ui.home_theme).bg
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(bg, 0), bg])
	var fade := ThemeKit.backdrop(gradient)
	image.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -2 * Design.LOBBY_PADDING

# Keep the neon wordmark inside short hero crops while preserving the image ratio.
static func _frame_courtyard(image: TextureRect, crop: AtlasTexture) -> void:
	var original := crop.atlas.get_size()
	var top := original.y * HEADER_ART
	var height := minf(original.y - top, original.x * image.size.y / maxf(1, image.size.x))
	crop.region = Rect2(0, top, original.x, maxf(height, 1))

static func build(ui) -> void:
	var body: VBoxContainer = ui._body
	body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	Renderer.build(ui, ui.Home)

static func _practice_first() -> bool:
	var local := OS.is_debug_build() and OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:")
	return not local and not GuestIdentity.android_available()

static func _play(ui, body: VBoxContainer) -> void:
	var play_row: HBoxContainer = ui._line(body)
	play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var practice: bool = ui._room.is_empty() and _practice_first()
	var label := "HOME_PLAY" if ui._room.is_empty() else "HOME_RETURN"
	var play: Button = ui._button(play_row, ui.tr("PRACTICE" if practice else label),
		ui._configure_practice if practice else ui._quick_match)
	play.name = "QuickPlay"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.custom_minimum_size.y = maxi(Design.action_height(ui), Design.LOBBY_CONTROL_HEIGHT)
	Motion.pulse(play)
	_caption(ui, play, ui._glyph(ui.Glyph.BOT if practice else ui.Glyph.PLAY), Emerald.ink, 26 if ui._room.is_empty() else 21)
	# The two fixed ends of the nine-patch must fit inside the button.
	var radius := mini(ThemeKit.PLAY_RADIUS, floori(play.custom_minimum_size.y * 0.5))
	for state in ["normal", "hover", "pressed"]:
		var style := ThemeKit.home_play(radius, state == "pressed")
		play.add_theme_stylebox_override(state, style)
	play.add_theme_stylebox_override("focus", ThemeKit.emerald_focus(radius))

static func _actions(ui, body: VBoxContainer) -> void:
	var actions: HBoxContainer = ui._line(body)
	var practice: Button = ui._selector(actions, ui.tr("PRACTICE"), ui.Glyph.BOT, false, ui._configure_practice)
	practice.name = "Practice"
	if _practice_first():
		practice.set_choice(ui.tr("MOBILE_ONLINE"), ui._glyph(ui.Glyph.GLOBE), false, false, true)
		practice.disabled = true
	var cup: Button = ui._selector(actions, ui.tr("CUP_TITLE"), ui.Glyph.RANK, false, ui._show_page.bind("tournament"))
	cup.name = "Tournament"
	var colors: Dictionary = ui.Themes.colors(ui.home_theme)
	var panel: Color = Emerald.panel if ui.home_theme == "default" else colors.bg.lerp(colors.accent, 0.13)
	for action in [practice, cup]:
		action.use_emerald(panel)
		if Design.text_scale > 1.0:
			action.caption.add_theme_font_size_override("font_size", Design.type_size(Design.SHELL_META_SIZE, true))
			action.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT

static func _caption(ui, button: Button, texture: Texture2D, ink: Color, font_size: int) -> void:
	button.accessibility_name = button.text
	button.text = ""
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(ui._icon(texture, ink, ThemeKit.SMALL_ICON))
	var title := FontVariation.new()
	title.base_font = ui._bold if ui.home_theme in ["winter", "summer"] else ui.BrandFont
	title.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 670}
	var label: Label = ui._label(row, button.accessibility_name, font_size, ink, title)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

static func shortcut_row(ui) -> Container:
	if Design.text_scale <= 1.3:
		return ui._line(ui._body)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Design.LOBBY_GAP)
	grid.add_theme_constant_override("v_separation", Design.LOBBY_GAP)
	ui._body.add_child(grid)
	return grid

static func _shortcut(ui, row: Container, key: String, texture: Texture2D, page: String) -> void:
	var button: Button = ui._button(row, "", ui._show_page.bind(page))
	button.name = "Shortcut_" + page
	button.accessibility_name = ui.tr(key)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
	button.add_theme_stylebox_override("focus", ThemeKit.emerald_focus())
	for state in ["normal", "hover", "pressed"]:
		var fill: Color = Color.TRANSPARENT if state == "normal" else Emerald.panel
		button.add_theme_stylebox_override(state, ThemeKit.box(fill, ThemeKit.CONTROL_RADIUS))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var colors: Dictionary = ui.Themes.colors(ui.home_theme)
	var ink: Color = Emerald.text if ui.home_theme == "default" else colors.accent
	var icon: Texture2D = ui.IconContrast.tinted(texture, ink, true, colors.bg)
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2.ONE * (Design.SHELL_ICON_SIZE + ThemeKit.CONTROL_PADDING * 4)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", ThemeKit.glass(ThemeKit.CONTROL_RADIUS))
	stack.add_child(tile)
	tile.add_child(ui._icon(icon, Color.WHITE, Design.SHELL_ICON_SIZE))
	if page == "economy":
		tile.draw.connect(func():
			if ui._profile.has("daily_claimed") and not ui._profile.daily_claimed:
				tile.draw_circle(Vector2(tile.size.x - 2, 2), 5, ThemeKit.home_gold(), true, -1, true))
		tile.add_to_group("bonus_indicator")
	var label: Label = ui._label(stack, ui.tr(key), Design.SHELL_META_SIZE, Emerald.text, ui._bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Design.text_scale > 1.0:
		label.add_theme_font_size_override("font_size", Design.type_size(Design.SHELL_META_SIZE, true))
		button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT + Design.LOBBY_GAP
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
