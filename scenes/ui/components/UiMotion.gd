extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const ACTIVE := &"ui_motion"
static var reduced := false
static var system_reduced := false

# Keep the unscaled layout rectangle interactive during press and release.
class TouchButton extends Button:
	func _has_point(point: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).has_point(get_transform() * point - position)

class TouchSwitch extends CheckButton:
	func _has_point(point: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).has_point(get_transform() * point - position)

static func refresh_system() -> void:
	if OS.has_feature("android") and Engine.has_singleton("JavaClassWrapper"):
		var wrapper := Engine.get_singleton("JavaClassWrapper")
		var version = wrapper.wrap("android.os.Build$VERSION")
		if version and version.SDK_INT >= 26:
			system_reduced = not wrapper.wrap("android.animation.ValueAnimator").areAnimatorsEnabled()
	elif OS.has_feature("web"):
		system_reduced = bool(JavaScriptBridge.eval("matchMedia('(prefers-reduced-motion: reduce)').matches"))

static func _pivot(view: Control) -> void:
	view.pivot_offset = view.size * 0.5

static func _begin(view: Control) -> Tween:
	var previous: Tween = view.get_meta(ACTIVE, null) if view.has_meta(ACTIVE) else null
	if previous and previous.is_valid():
		previous.kill()
	var update := _pivot.bind(view)
	if not view.resized.is_connected(update):
		view.resized.connect(update)
	_pivot(view)
	if reduced or system_reduced:
		view.scale = Vector2.ONE
		view.modulate.a = 1.0
		view.rotation = 0.0
		return null
	var tween := view.create_tween().set_ease(Tween.EASE_OUT)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	view.set_meta(ACTIVE, tween)
	return tween

static func bind_button(button: BaseButton, surface: Control = null) -> void:
	var view := surface if surface else button
	button.button_down.connect(_press.bind(view, true))
	button.button_up.connect(_press.bind(view, false))
	button.visibility_changed.connect(func():
		if not button.is_visible_in_tree() and is_instance_valid(view):
			var tween: Tween = view.get_meta(ACTIVE) if view.has_meta(ACTIVE) else null
			if tween and tween.is_valid():
				tween.kill()
			view.scale = Vector2.ONE
			view.modulate.a = 1.0)

static func _press(view: Control, down: bool) -> void:
	var tween := _begin(view)
	if not tween:
		return
	view.modulate.a = 1.0
	tween.set_trans(Tween.TRANS_QUAD if down else Tween.TRANS_BACK)
	var factor := Design.ACTION_PRESS_SCALE if down else 1.0
	tween.tween_property(view, "scale", Vector2.ONE * factor, 0.075 if down else 0.21)

static func enter(view: Control, index := 0) -> void:
	var tween := _begin(view)
	if not tween:
		return
	view.modulate.a = 0.0
	view.scale = Vector2.ONE * Design.ACTION_PRESS_SCALE
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(mini(index, 4) * 0.036)
	tween.tween_property(view, "modulate:a", 1.0, 0.18)
	tween.parallel().tween_property(view, "scale", Vector2.ONE, 0.24)

static func exit_panel(view: Control, done: Callable) -> void:
	var tween := _begin(view)
	if not tween:
		done.call()
		return
	tween.tween_property(view, "modulate:a", 0.0, 0.18)
	tween.parallel().tween_property(view, "scale", Vector2.ONE * Design.ACTION_PRESS_SCALE, 0.18)
	tween.tween_callback(done)

static func pop(view: Control) -> void:
	var tween := _begin(view)
	if tween:
		view.modulate.a = 1.0
		tween.tween_property(view, "scale", Vector2.ONE * 1.12, 0.1)
		tween.tween_property(view, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK)

static func shake(view: Control) -> void:
	var tween := _begin(view)
	if tween:
		for angle in [-0.035, 0.028, -0.016, 0.0]:
			tween.tween_property(view, "rotation", angle, 0.055)

static func pulse(view: Control) -> void:
	var tween := _begin(view)
	if tween:
		tween.set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_interval(3.2)
		tween.tween_property(view, "scale", Vector2.ONE * 1.015, 0.65)
		tween.tween_property(view, "scale", Vector2.ONE, 0.65)
