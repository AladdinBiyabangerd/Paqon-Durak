extends Control

signal replay_requested
signal lobby_requested

const Design = preload("res://scripts/table_theme.gd")
const ActionButton = preload("res://scenes/ui/components/GameActionButton.gd")
const RESULT_ICON = preload("res://assets/craft/hud-shield.svg")
const PLAY_ICON = preload("res://assets/rule-play.svg")
const EXIT_ICON = preload("res://assets/craft/exit.svg")

var title := Label.new()
var replay := ActionButton.new()
var lobby := ActionButton.new()
var panel := PanelContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	fit_playfield(Design.HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	draw.connect(_draw_backdrop)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -Design.RESULT_MODAL_SIZE.x / 2
	panel.offset_top = -Design.RESULT_MODAL_SIZE.y / 2
	panel.offset_right = Design.RESULT_MODAL_SIZE.x / 2
	panel.offset_bottom = Design.RESULT_MODAL_SIZE.y / 2
	var surface := Design.pearl_panel()
	surface.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel", surface)
	add_child(panel)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 24)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture = RESULT_ICON
	emblem.custom_minimum_size = Vector2.ONE * 28
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.modulate = Design.PALETTE.accent
	header.add_child(emblem)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	title.add_theme_color_override("font_color", Design.PALETTE.ink)
	header.add_child(title)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	replay.center_caption = true
	replay.custom_minimum_size = Vector2(0, 48)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	replay.pressed.connect(func(): replay_requested.emit())
	actions.add_child(replay)
	replay.caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	lobby.center_caption = true
	lobby.custom_minimum_size = Vector2(0, 48)
	lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby.set_content(tr("RETURN_LOBBY"), EXIT_ICON)
	lobby.pressed.connect(func(): lobby_requested.emit())
	actions.add_child(lobby)
	lobby.caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)

func present(value: String) -> void:
	title.text = tr(value)
	visible = true
	queue_redraw()

func dismiss() -> void:
	visible = false

func fit_playfield(height: float) -> void:
	size = Vector2(Design.WIDTH, height)
	queue_redraw()

func _draw_backdrop() -> void:
	if visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Design.PALETTE.ink, 0.38), true)
