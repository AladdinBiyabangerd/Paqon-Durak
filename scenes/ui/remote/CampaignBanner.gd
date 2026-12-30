extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
static var E = ThemeKit.Emerald

static func build(ui, layout: Dictionary, item: Array, picture: Texture2D, action := Callable()) -> void:
	var accent: Color = ui.Themes.colors(ui.home_theme).accent
	var language := TranslationServer.get_locale().get_slice("_", 0)
	var copy: Dictionary = layout.copy.get(language, layout.copy.az)
	var button: Button = ui._button(ui._body, "", action if action.is_valid() else ui._show_page.bind(item[2]))
	button.name = "CampaignBanner"
	ui.TableStyle.action(button, false, false)
	button.accessibility_name = "%s. %s. %s" % [copy.title, copy.text, ui.tr(item[0])]
	button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = Design.LOBBY_PADDING
	row.offset_right = -Design.LOBBY_PADDING
	var emblem: TextureRect = ui._icon(picture if picture else item[1], Color.WHITE)
	if picture:
		emblem.custom_minimum_size = Vector2.ONE * ThemeKit.MIN_TOUCH_DP
	else:
		ui.IconContrast.apply(emblem, accent)
	row.add_child(emblem)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 0)
	row.add_child(stack)
	var title: Label = ui._label(stack, copy.title, Design.SHELL_SECTION_SIZE, E.text, ui._bold)
	var text: Label = ui._label(stack, copy.text, Design.SHELL_META_SIZE, E.muted)
	for label in [title, text]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(ui._icon(ui._glyph(ui.Glyph.PLAY), accent, ThemeKit.SMALL_ICON))
	stack.resized.connect(_fit.bind(button, stack))
	_fit(button, stack)

static func _fit(button: Button, stack: VBoxContainer) -> void:
	var needed := maxf(Design.SHELL_NAV_HEIGHT, stack.size.y + Design.LOBBY_GAP)
	button.custom_minimum_size.y = maxf(needed, ThemeKit.touch_minimum(button.get_window()).y)
