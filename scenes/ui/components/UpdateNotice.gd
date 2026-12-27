extends Control

signal update_requested
signal later
signal retry

const Kit = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
const Home = preload("res://scenes/ui/components/CasualHome.gd")
const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Transfer = preload("res://assets/craft/hud-transfer.svg")
const Clock = preload("res://assets/craft/hud-hourglass.svg")
const Gap = Design.LOBBY_GAP

var column := VBoxContainer.new()
var title := Label.new()
var detail := Label.new()
var primary := Action.new()
var secondary := Action.new()
var required := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := Kit.backdrop()
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Home.Deck.prepare_surfaces()
	add_child(column)
	column.add_theme_constant_override("separation", Gap * 2)
	column.add_child(Home.new())
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Kit.card())
	column.add_child(panel)
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.add_theme_constant_override("separation", Gap)
	_label(body, title, Kit.CODE_SIZE, Kit.Palette.brand)
	title.add_theme_font_override("font", Kit.embolden(title.get_theme_font("font")))
	_label(body, detail, Design.TIMER_FONT_SIZE, Kit.Palette.muted)
	secondary.secondary = true
	for button in [primary, secondary]:
		body.add_child(button)
		button.focus_mode = FOCUS_ALL
		button.add_theme_stylebox_override("focus", _focus_style())
	primary.pressed.connect(update_requested.emit)
	secondary.pressed.connect(_secondary_action)
	resized.connect(_fit)
	_fit()

func _focus_style() -> StyleBoxFlat:
	var style := Kit.box(Kit.Palette.brand, Kit.CONTROL_RADIUS)
	style.draw_center = false
	style.set_border_width_all(2)
	style.border_color = Kit.Palette.brand
	style.set_expand_margin_all(3)
	return style

func _label(body: Control, label: Label, font_size: int, ink: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	body.add_child(label)

func _fit() -> void:
	var safe := Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var pixels := DisplayServer.get_display_safe_area()
		var scale_factor := get_window().get_stretch_transform().get_scale()
		if pixels.has_area():
			safe = safe.intersection(Rect2(Vector2(pixels.position) / scale_factor, Vector2(pixels.size) / scale_factor))
	var width := minf(Design.WIDTH, safe.size.x - 4 * Gap)
	column.position = Vector2(safe.get_center().x - width * 0.5, safe.position.y + Gap)
	column.size = Vector2(width, safe.size.y - 4 * Gap)
	for button in [primary, secondary]:
		button.custom_minimum_size.y = maxf(Kit.touch_minimum(get_window()).y, Kit.BADGE_SIZE)

func loading() -> void:
	title.text = tr("UPDATE_CHECK")
	detail.hide()
	primary.hide()
	secondary.hide()

func present(force: bool) -> void:
	required = force
	title.text = tr("UPDATE_REQUIRED" if force else "UPDATE_OFFER")
	detail.text = tr("UPDATE_BLOCKED" if force else "UPDATE_INFO")
	detail.show()
	primary.set_content(tr("UPDATE_NOW"), Transfer)
	secondary.set_content(tr("ECONOMY_RETRY" if force else "UPDATE_LATER"), Transfer if force else Clock)
	primary.show()
	secondary.show()
	primary.grab_focus()

func store_failed() -> void:
	detail.text = tr("UPDATE_ERROR")

func _secondary_action() -> void:
	if required:
		retry.emit()
	else:
		later.emit()

func _unhandled_input(event: InputEvent) -> void:
	if secondary.visible and event.is_action_pressed("ui_cancel") and not required:
		get_viewport().set_input_as_handled()
		later.emit()
