extends Control

const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")

@onready var safe_margins: MarginContainer = $TəhlükəsizSahə
@onready var aspect: AspectRatioContainer = $TəhlükəsizSahə/Nisbət
@onready var stage: Control = $TəhlükəsizSahə/Nisbət/Səhnə
@onready var board: Node2D = $TəhlükəsizSahə/Nisbət/Səhnə/Masa
@onready var background: ColorRect = $ArxaFon
var safe_override := Vector4i.ZERO
var insets := Vector4i(-1, -1, -1, -1)
var design_height := Design.HEIGHT
var last_usable := Vector2.ZERO

func _ready() -> void:
	background.color = LobbyTheme.Emerald.bg
	board.lobby.backdrop_gradient.changed.connect(func(): background.color = LobbyTheme.Emerald.bg)
	var lobby_background := LobbyTheme.backdrop(board.lobby.backdrop_gradient)
	lobby_background.z_index = board.lobby.z_index - 1
	add_child(lobby_background)
	move_child(lobby_background, background.get_index() + 1)
	lobby_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.lobby.visibility_changed.connect(func(): lobby_background.visible = board.lobby.visible)
	lobby_background.visible = board.lobby.visible
	board.lobby.reparent(safe_margins, false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--safe-insets="):
			var values := arg.trim_prefix("--safe-insets=").split(",")
			if values.size() == 4:
				safe_override = Vector4i(values[0].to_int(), values[1].to_int(),
					values[2].to_int(), values[3].to_int())
	resized.connect(_fit_safe_area)
	get_window().size_changed.connect(_refresh_display)
	get_window().dpi_changed.connect(_refresh_display)
	get_window().focus_entered.connect(_refresh_display)
	stage.resized.connect(_fit_board)
	_fit_safe_area()
	_fit_board()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_refresh_display.call_deferred()

func _refresh_display() -> void:
	if not is_inside_tree():
		return
	_fit_safe_area()
	board.lobby.apply_fps_profile()

func _fit_safe_area() -> void:
	var next := Vector4i(
		clampi(safe_override.x, 0, int(size.x * 0.25)),
		clampi(safe_override.y, 0, int(size.y * 0.25)),
		clampi(safe_override.z, 0, int(size.x * 0.25)),
		clampi(safe_override.w, 0, int(size.y * 0.25)))
	if OS.has_feature("mobile") and next == Vector4i.ZERO:
		var window_rect := Rect2i(Vector2i.ZERO, get_window().size)
		var display_safe := DisplayServer.get_display_safe_area()
		var screen_origin := DisplayServer.screen_get_position(DisplayServer.SCREEN_OF_MAIN_WINDOW)
		display_safe.position -= get_window().position - screen_origin
		var safe := window_rect.intersection(display_safe)
		if safe.has_area():
			# DisplayServer reports physical pixels while margins use canvas units.
			var pixels_per_unit := get_window().get_stretch_transform().get_scale()
			next = Vector4i(
				ceili(safe.position.x / pixels_per_unit.x),
				ceili(safe.position.y / pixels_per_unit.y),
				ceili((window_rect.end.x - safe.end.x) / pixels_per_unit.x),
				ceili((window_rect.end.y - safe.end.y) / pixels_per_unit.y))
	var usable := size - Vector2(next.x + next.z, next.y + next.w)
	if usable == last_usable and next == insets:
		return
	last_usable = usable
	if next != insets:
		insets = next
		safe_margins.add_theme_constant_override("margin_left", next.x)
		safe_margins.add_theme_constant_override("margin_top", next.y)
		safe_margins.add_theme_constant_override("margin_right", next.z)
		safe_margins.add_theme_constant_override("margin_bottom", next.w)
	if usable.x <= 0.0 or usable.y <= 0.0:
		return
	var height := clampf(Design.WIDTH * usable.y / usable.x, Design.HEIGHT, Design.MAX_HEIGHT)
	if not is_equal_approx(design_height, height):
		design_height = height
		aspect.ratio = Design.WIDTH / design_height
	_fit_board.call_deferred()

func _fit_board() -> void:
	var factor := minf(stage.size.x / Design.WIDTH, stage.size.y / design_height)
	if factor <= 0.0:
		return
	board.scale = Vector2.ONE * factor
	board.set_playfield(Vector2(maxf(stage.size.x, last_usable.x) / factor, design_height))
