extends CanvasLayer

signal dismissed

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Design = preload("res://scripts/table_theme.gd")
const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Choice = preload("res://scenes/ui/components/IconChoicePill.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")
const BACK = preload("res://assets/craft/hud-pass.svg")
const ACCOUNT = preload("res://assets/craft/you.svg")
const RULES = preload("res://assets/craft/rules.svg")
const EXIT = preload("res://assets/craft/exit.svg")

var restore_back := false
var closing := false
var center := CenterContainer.new()
var actions: BoxContainer
var cancel_action := Callable()
var message_label: Label
var _panel: PanelContainer
var _scroll: ScrollContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	var shade := ColorRect.new()
	shade.color = Color(Design.PALETTE.ink, 0.38)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func present(title: String, message: String, emblem: Texture2D, stacked := false) -> void:
	dismiss()
	var panel := PanelContainer.new()
	var style := Design.pearl_panel()
	style.set_content_margin_all(Design.SHELL_SPACING)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = Design.RESULT_MODAL_SIZE.x
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", Design.SHELL_BODY_SIZE)
	panel.add_child(column)
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", Design.ACTION_GAP)
	column.add_child(header)
	var icon := TextureRect.new()
	icon.texture = emblem
	IconContrast.apply(icon, Design.PALETTE.accent)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * Design.SHELL_ICON_SIZE
	header.add_child(icon)
	header.add_child(_label(title, Design.SHELL_SECTION_SIZE))
	var body := _label(message, Design.SHELL_BODY_SIZE)
	message_label = body
	if emblem == RULES:
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_panel = panel
	_scroll = scroll
	body.minimum_size_changed.connect(_fit)
	_fit.call_deferred()
	actions = VBoxContainer.new() if stacked else HBoxContainer.new()
	actions.add_theme_constant_override("separation", Design.LOBBY_GAP)
	column.add_child(actions)
	actions.minimum_size_changed.connect(_fit)
	restore_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	show()
	Motion.enter(panel)

func _fit() -> void:
	if not is_inside_tree() or not _panel:
		return
	var available := get_viewport().get_visible_rect().size.y - 2 * Design.SHELL_SPACING
	var chrome := _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	_scroll.custom_minimum_size.y = minf(message_label.get_combined_minimum_size().y, maxf(Design.TOUCH, available - chrome))

func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Design.PALETTE.ink)
	return label

func add_action(title: String, icon: Texture2D, callback := Callable(), primary := false, disabled := false) -> void:
	var button: Button
	if primary:
		var action := Action.new()
		actions.add_child(action)
		action.set_content(title, icon)
		action.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
		button = action
	else:
		var choice := Choice.new()
		actions.add_child(choice)
		choice.set_choice(title, icon, false)
		button = choice
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = Design.PALETTE.accent
	focus.set_corner_radius_all(Design.SHELL_BODY_SIZE)
	button.add_theme_stylebox_override("focus", focus)
	button.disabled = disabled
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Design.action_height(self) if primary else Design.TOUCH
	button.pressed.connect(_finish.bind(callback))
	_link_focus()

func _link_focus() -> void:
	var enabled := actions.get_children().filter(func(item): return not item.disabled)
	for i in enabled.size():
		var button: Button = enabled[i]
		var previous: NodePath = enabled[i - 1].get_path()
		var following: NodePath = enabled[(i + 1) % enabled.size()].get_path()
		button.focus_previous = previous
		button.focus_next = following
		button.focus_neighbor_left = previous
		button.focus_neighbor_top = previous
		button.focus_neighbor_right = following
		button.focus_neighbor_bottom = following
	if not enabled.is_empty():
		enabled[0].grab_focus()

func dismiss() -> void:
	var was_visible := visible
	if was_visible:
		get_tree().quit_on_go_back = restore_back
	closing = false
	_panel = null
	_scroll = null
	message_label = null
	actions = null
	cancel_action = Callable()
	for child in center.get_children():
		center.remove_child(child)
		child.queue_free()
	# Wait for CanvasLayer to finish hiding its children before reopening.
	hide()
	if was_visible:
		dismissed.emit()

func _finish(callback: Callable) -> void:
	if closing or not visible:
		return
	closing = true
	Motion.exit_panel(center.get_child(0), _complete.bind(callback))

func _complete(callback: Callable) -> void:
	dismiss()
	if callback.is_valid():
		callback.call()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		_finish(cancel_action)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish(cancel_action)
