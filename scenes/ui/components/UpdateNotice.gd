extends Control

signal update_requested
signal later
signal retry

const Kit = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
const Courtyard = preload("res://assets/lobby/courtyard.png")
const Mark = preload("res://assets/lobby/brand-mark.png")
const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Transfer = preload("res://assets/craft/hud-transfer.svg")
const Clock = preload("res://assets/craft/hud-hourglass.svg")
const Title = preload("res://assets/Fraunces.ttf")
const Gap = Design.LOBBY_GAP
static var E = Kit.Emerald

var art := TextureRect.new()
var shade := ColorRect.new()
var center := CenterContainer.new()
var column := VBoxContainer.new()
var brand := VBoxContainer.new()
var panel := PanelContainer.new()
var title := Label.new()
var detail := Label.new()
var primary := Action.new()
var secondary := Action.new()
var required := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_background()
	add_child(center)
	center.add_child(column)
	column.add_theme_constant_override("separation", Gap)
	_build_brand()
	column.add_child(panel)
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.add_theme_constant_override("separation", Gap)
	_label(body, title, Design.SHELL_TITLE_SIZE, E.text)
	_label(body, detail, Design.SHELL_BODY_SIZE, E.muted)
	secondary.secondary = true
	for button in [primary, secondary]:
		button.emerald = true
		body.add_child(button)
		button.focus_mode = FOCUS_ALL
		button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	primary.pressed.connect(update_requested.emit)
	secondary.pressed.connect(_secondary_action)
	center.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	_fit()

func _build_background() -> void:
	var background := ColorRect.new()
	background.color = E.bg
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.texture = Courtyard
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(art)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(E.bg, 0), E.bg])
	var fade := Kit.backdrop(gradient)
	art.add_child(fade)
	fade.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	fade.offset_top = -2 * Design.LOBBY_PADDING
	shade.color = Color(E.bg, 0.66)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _build_brand() -> void:
	column.add_child(brand)
	brand.add_theme_constant_override("separation", Gap)
	var glyph := TextureRect.new()
	glyph.texture = Mark
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.custom_minimum_size.y = Kit.BADGE_SIZE
	brand.add_child(glyph)
	var name_label := Label.new()
	_label(brand, name_label, Design.SHELL_TITLE_SIZE, E.text)
	name_label.text = ProjectSettings.get_setting("application/config/name")
	name_label.add_theme_font_override("font", Title)

func _label(body: Control, label: Label, font_size: int, ink: Color) -> void:
	# Give wrapped text its content width before the first container layout.
	label.size.x = Design.RESULT_MODAL_SIZE.x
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
	var artwork_height := minf(safe.size.y * 0.72, safe.size.x * Courtyard.get_height() / Courtyard.get_width())
	art.size = Vector2(size.x, safe.position.y + artwork_height)
	if brand.visible:
		safe.position.y += artwork_height
		safe.size.y -= artwork_height
	var width := minf(Design.WIDTH - 3 * Design.LOBBY_PADDING, safe.size.x - 4 * Gap)
	column.custom_minimum_size.x = width
	center.position = safe.position
	center.size = safe.size
	for button in [primary, secondary]:
		button.custom_minimum_size.y = maxf(Kit.touch_minimum(get_window()).y, Kit.BADGE_SIZE)

func loading() -> void:
	shade.hide()
	brand.show()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	title.remove_theme_font_override("font")
	title.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	title.add_theme_color_override("font_color", E.muted)
	title.text = tr("UPDATE_CHECK")
	detail.hide()
	primary.hide()
	secondary.hide()
	_fit()

func present(force: bool) -> void:
	required = force
	shade.show()
	brand.hide()
	var surface := Design.hud()
	surface.bg_color = E.bg
	surface.border_color = E.gold
	surface.set_content_margin_all(Design.LOBBY_PADDING)
	panel.add_theme_stylebox_override("panel", surface)
	title.add_theme_font_override("font", Title)
	title.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
	title.add_theme_color_override("font_color", E.text)
	title.text = tr("UPDATE_REQUIRED" if force else "UPDATE_OFFER")
	detail.text = tr("UPDATE_BLOCKED" if force else "UPDATE_INFO")
	detail.show()
	primary.set_content(tr("UPDATE_NOW"), Transfer)
	secondary.set_content(tr("ECONOMY_RETRY" if force else "UPDATE_LATER"), Transfer if force else Clock)
	primary.show()
	secondary.show()
	_fit()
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
