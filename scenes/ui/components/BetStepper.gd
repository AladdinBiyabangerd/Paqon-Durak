extends HBoxContainer

signal value_changed(value: int)

const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
const Pill = preload("res://scenes/ui/components/IconChoicePill.gd")
const COIN = preload("res://assets/craft/chip.svg")
const TIERS := [0, 100, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000, 1000000, 10000000]
var tiers: Array = TIERS

var emerald := false
var value := 0
var available_balance := -1
var minus: Pill
var plus: Pill
var amount_label: Label

func _ready() -> void:
	add_theme_constant_override("separation", Design.LOBBY_GAP)
	custom_minimum_size.y = LobbyTheme.MIN_TOUCH_DP if emerald else LobbyTheme.BADGE_SIZE
	if emerald:
		_add_heading()
	minus = _step_button("−", tr("BET_LESS"), -1)
	_add_amount()
	plus = _step_button("+", tr("BET_MORE"), 1)
	update_value()

func _add_heading() -> void:
	var chip := TextureRect.new()
	chip.texture = preload("res://assets/lobby/chip.png")
	chip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chip.custom_minimum_size.x = LobbyTheme.SMALL_ICON
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chip)
	var title := Label.new()
	title.text = tr("SHELL_BET")
	title.add_theme_font_override("font", LobbyTheme.embolden(ThemeDB.fallback_font))
	title.add_theme_color_override("font_color", LobbyTheme.Emerald.text)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(title)
	add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)

func _add_amount() -> void:
	if emerald:
		amount_label = Label.new()
		amount_label.add_theme_color_override("font_color", LobbyTheme.Emerald.accent)
		amount_label.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
		amount_label.add_theme_font_override("font", LobbyTheme.embolden(ThemeDB.fallback_font))
		add_child(amount_label)
		return
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.custom_minimum_size.y = LobbyTheme.BADGE_SIZE
	surface.add_theme_stylebox_override("panel", LobbyTheme.raised(LobbyTheme.Palette.tint, LobbyTheme.CONTROL_RADIUS, LobbyTheme.CONTROL_PADDING))
	add_child(surface)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	surface.add_child(row)
	var coin := TextureRect.new()
	coin.texture = COIN
	coin.custom_minimum_size = Vector2.ONE * Design.ACTION_ICON_SIZE
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(coin)
	amount_label = Label.new()
	amount_label.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	amount_label.add_theme_color_override("font_color", LobbyTheme.Palette.ink)
	amount_label.add_theme_font_override("font", LobbyTheme.embolden(ThemeDB.fallback_font))
	row.add_child(amount_label)

static func recommended(balance: int, options: Array = TIERS) -> int:
	var amount := 0
	for fee in options:
		if fee * 5 <= balance:
			amount = fee
	return amount

func set_state(next_value: int, balance: int, options: Array = TIERS) -> void:
	tiers = options
	value = next_value if next_value in tiers else 0
	available_balance = balance
	update_value()

func _step(direction: int) -> void:
	var index := tiers.find(value)
	var next_index := clampi(index + direction, 0, tiers.size() - 1)
	var next_value: int = tiers[next_index]
	if direction > 0 and available_balance >= 0 and next_value > available_balance:
		return
	if next_value != value:
		value = next_value
		update_value()
		value_changed.emit(value)

func update_value() -> void:
	if not is_instance_valid(amount_label):
		return
	amount_label.text = tr("SHOP_COUNT") % _amount(value)
	amount_label.accessibility_name = tr("SHELL_BET") + " · " + amount_label.text
	minus.disabled = value == 0
	var index := tiers.find(value)
	plus.disabled = index >= tiers.size() - 1 or (available_balance >= 0 and tiers[index + 1] > available_balance)
	minus.surface.queue_redraw()
	plus.surface.queue_redraw()

func _step_button(symbol: String, title: String, direction: int) -> Pill:
	var button := Pill.new()
	button.set_choice(symbol, COIN, false, false, true)
	add_child(button)
	button.accessibility_name = title
	button.glyph.custom_minimum_size = Vector2.ONE * LobbyTheme.SMALL_ICON
	button.caption.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	button.custom_minimum_size = Vector2(Design.LOBBY_CONTROL_HEIGHT, LobbyTheme.BADGE_SIZE)
	if emerald:
		button.use_emerald()
		button.glyph.hide()
		button.custom_minimum_size = Vector2.ONE * LobbyTheme.MIN_TOUCH_DP
	button.pressed.connect(_step.bind(direction))
	return button

func _amount(number: int) -> String:
	var digits := str(number)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, " ")
	return digits
