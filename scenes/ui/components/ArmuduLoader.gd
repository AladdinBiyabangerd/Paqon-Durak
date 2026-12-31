extends Control

const Glass = preload("res://assets/lobby/armudu.svg")
const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Kit = preload("res://scripts/lobby_theme.gd")
var phase := 0.0
var still := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Kit.BADGE_SIZE * 2
	Motion.refresh_system()
	var prefs := ConfigFile.new()
	still = Motion.system_reduced or Motion.reduced
	if prefs.load("user://lobby.cfg") == OK:
		still = still or bool(prefs.get_value("app", "reduced_motion", false))
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	set_process(is_visible_in_tree() and not still)

func _process(delta: float) -> void:
	phase = fmod(phase + delta / 4.0, 1.0)
	queue_redraw()

func _draw() -> void:
	var scale_factor := minf(size.x / 150.0, size.y / 136.0)
	draw_set_transform(size * 0.5 + Vector2.DOWN * 9 * scale_factor, 0, Vector2.ONE * scale_factor)
	var gold: Color = Kit.ORIGINAL.rim
	for i in 12:
		draw_circle(Vector2(0, 8), 65 - 4 * i, Color(Kit.Palette.gold, 0.012))
	draw_texture_rect(Glass, Rect2(-75, -33, 150, 90), false)
	for j in 3:
		var k := fmod(phase + j / 3.0, 1.0)
		draw_circle(Vector2((j - 1) * 12 + 2 * sin(k * TAU), 31 - 42 * k), 1.3, Color(gold, sin(k * PI)), true, -1, true)
		var steam := PackedVector2Array()
		var shades := PackedColorArray()
		for i in 25:
			var f := i / 24.0
			var wave := sin(phase * TAU - f * 6 + j * 1.8)
			steam.append(Vector2((j - 1) * 11 + wave * (3 + 6 * f), -31 - f * 43))
			shades.append(Color(gold, 0.67 * sin(PI * f)))
		draw_polyline_colors(steam, shades, 2.1, true)
	var spark := Vector2(23, -20 + 5 * sin(phase * TAU))
	for axis in [Vector2.UP, Vector2.RIGHT]:
		draw_line(spark - axis * 4, spark + axis * 4, gold, 1.6, true)
