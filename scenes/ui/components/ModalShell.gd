extends Control

signal replay_requested
signal lobby_requested

const Design = preload("res://scripts/table_theme.gd")
const ActionButton = preload("res://scenes/ui/components/GameActionButton.gd")
const LOSS_ART = preload("res://assets/craft/bad-hand.svg")
const PLAY_ICON = preload("res://assets/rule-play.svg")
const EXIT_ICON = preload("res://assets/craft/exit.svg")

const Art = preload("res://scenes/ui/components/TerraceArt.gd")
var picture := Art.illustration(Art.CROWN, 82)
var quip := Label.new()
var summary := Label.new()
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
	column.add_child(picture)
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	title.add_theme_color_override("font_color", Design.PALETTE.ink)
	header.add_child(title)
	quip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quip.add_theme_color_override("font_color", Design.CARD_BACK_SHADE)
	quip.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	column.add_child(quip)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_color_override("font_color", Design.PALETTE.ink)
	summary.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	column.add_child(summary)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	replay.center_caption = false
	replay.custom_minimum_size = Vector2(0, 48)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	replay.pressed.connect(func(): replay_requested.emit())
	actions.add_child(replay)
	replay.caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	lobby.secondary = true
	lobby.center_caption = false
	lobby.custom_minimum_size = Vector2(0, 48)
	lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby.set_content(tr("RETURN_LOBBY"), EXIT_ICON)
	lobby.pressed.connect(func(): lobby_requested.emit())
	actions.add_child(lobby)
	lobby.caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)

func present(value: String, detail := "") -> void:
	var loss := value in ["MATCH_LOSS", "MATCH_LOST_TIME"]
	var draw_game := value == "MATCH_DRAW"
	picture.visible = loss or draw_game or value == "MATCH_WIN"
	picture.texture = LOSS_ART if loss else Art.item(Art.CARDS if draw_game else Art.CROWN)
	picture.custom_minimum_size.y = 112 if loss else 86
	quip.visible = loss or draw_game
	quip.text = tr("DRAW_QUIP" if draw_game else "LOSS_QUIP")
	replay.set_content(tr("REPLAY"), PLAY_ICON)
	lobby.set_content(tr("RETURN_LOBBY"), EXIT_ICON)
	summary.text = detail
	summary.visible = not detail.is_empty()
	title.text = tr(value)
	var height := maxf(Design.RESULT_MODAL_SIZE.y, panel.get_combined_minimum_size().y)
	panel.offset_top = -height / 2
	panel.offset_bottom = height / 2
	visible = true
	queue_redraw()

func dismiss() -> void:
	visible = false

func fit_playfield(height: float, width := Design.WIDTH) -> void:
	position.x = (Design.WIDTH - width) / 2.0
	size = Vector2(width, height)
	queue_redraw()

func _draw_backdrop() -> void:
	if visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Design.PALETTE.ink, 0.38), true)
