extends Control

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Themes = preload("res://scripts/remote_ui/theme_manager.gd")
var season := "default"
var elapsed := 0.0
var tick := 0.0
var animate := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visibility_changed.connect(_sync)
	_sync()

func configure(key: String, moving: bool) -> void:
	if key == season and moving == animate:
		return
	season = key
	animate = moving
	_sync()
	queue_redraw()

func _sync() -> void:
	set_process(is_visible_in_tree() and season != "default" and animate and not Motion.reduced and not Motion.system_reduced)

func _process(delta: float) -> void:
	tick += delta
	if tick >= 0.05:
		elapsed += tick
		tick = 0.0
		queue_redraw()

func _draw() -> void:
	if season == "default":
		return
	var tint: Color = Themes.colors(season).accent
	for i in (32 if season == "winter" else 14):
		var phase := i * 2.4 + elapsed
		var p := Vector2(fmod(i * 0.618, 1.0), fmod(i * 0.371, 1.0))
		var glow := 0.5 + 0.32 * sin(phase)
		if season in ["winter", "novruz"]:
			p.y = fmod(p.y + elapsed * (0.07 + i % 3 * 0.025), 1.0)
			p.x += 0.02 * sin(phase)
			var pos := p * size
			if season == "winter":
				draw_circle(pos, 1.0 + i % 3 * 0.5, Color(Color.WHITE, glow), true, -1, true)
			else:
				draw_line(pos, pos + Vector2.from_angle(phase) * 4, Color(tint, glow), 2.5, true)
		else:
			var pos := p * size
			var ray := Vector2.RIGHT * glow * 6
			draw_line(pos - ray, pos + ray, Color(tint, glow), 1.5, true)
			if season == "tournament":
				ray = ray.orthogonal()
				draw_line(pos - ray, pos + ray, Color(tint, glow), 1.5, true)
