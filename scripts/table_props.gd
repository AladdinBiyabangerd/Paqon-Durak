extends Node2D

const Design = preload("res://scripts/table_theme.gd")
const STEAM = preload("res://assets/craft/steam.svg")
const ART := [
	preload("res://assets/craft/armudu.svg"),
	preload("res://assets/craft/paxlava.svg"),
	preload("res://assets/craft/tesbeh.svg"),
	preload("res://assets/craft/nerd-zerleri.svg"),
	preload("res://assets/craft/leblebi.svg")
]

# Floor contact points in each 96-unit illustration, independent of visible height.
const ART_CENTER := [Vector2(46, 69), Vector2(48, 51), Vector2(48, 64),
	Vector2(48, 55), Vector2(48, 64)]
const ART_VIEWBOX := 96.0

@onready var anchors: Array[Marker2D] = [$"../LeftRim", $"../RightRim"]
var steam := Node2D.new()
var steam_timer := Timer.new()
var animate_steam := true:
	set(value):
		if animate_steam != value:
			animate_steam = value
			if is_node_ready():
				_sync_steam()
var cup := Vector2.ZERO
var slots: Array[int] = [-1, -1]
var previews: Array[Vector2i] = []

func _ready() -> void:
	steam.show_behind_parent = true
	add_child(steam)
	steam.draw.connect(_draw_steam)
	add_child(steam_timer)
	steam_timer.wait_time = 1.0 / 24.0
	steam_timer.timeout.connect(steam.queue_redraw)
	visibility_changed.connect(_sync_steam)
	_sync_steam()
	var table_center := Design.VELVET_ARENA.grow(-8).position + Design.VELVET_TABLE_CENTER
	for i in anchors.size():
		var radial := Vector2.from_angle(Design.PROP_RIM_ANGLES[i])
		anchors[i].position = table_center + radial * Design.VELVET_TABLE_RADII * Design.PROP_RIM_INSET

func fit_terrace(extent: Vector2, margin: float) -> Vector2:
	# Shared by the painted glass and its steam, in normalized panel coordinates.
	var anchor := Vector2(lerpf(0.16, 0.22, smoothstep(0.56, 0.86, extent.aspect())),
		(456.0 / 1536.0 + 0.058) / 1.04)
	cup = extent * anchor - Vector2(margin, 0)
	steam.queue_redraw()
	return anchor

func _sync_steam() -> void:
	steam.visible = animate_steam
	if animate_steam and is_visible_in_tree():
		steam_timer.start()
	else:
		steam_timer.stop()

func preview_next() -> void:
	if previews.is_empty():
		for left in range(-1, ART.size()):
			for right in range(-1, ART.size()):
				if left != right:
					previews.append(Vector2i(left, right))
		previews.shuffle()
		if previews.back() == Vector2i(slots[0], slots[1]):
			previews.push_front(previews.pop_back())
	var pair: Vector2i = previews.pop_back()
	slots.assign([pair.x, pair.y])
	queue_redraw()

func reroll() -> void:
	var previous := slots.duplicate()
	while slots == previous:
		var order := range(ART.size())
		order.shuffle()
		slots.assign([order[0], order[1] if randi_range(1, 2) == 2 else -1])
		if randi_range(0, 1) == 1:
			slots.reverse()
	queue_redraw()

func _draw() -> void:
	# Tea and baklava are already on the terrace. Only draw small optional accessories.
	var prop := slots[0]
	if prop < 2:
		return
	var at := Vector2(216, 255)
	var extent := Design.PROP_SIZE * 0.75
	draw_set_transform(at + Vector2(0, 11), 0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 18, Design.SHADOW, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(ART[prop], Rect2(at - extent * 0.5, extent), false)

func _draw_steam() -> void:
	var seconds := Time.get_ticks_msec() * 0.001
	for i in 3:
		var drift := fposmod(seconds * 0.39 + i / 3.0, 1.0)
		var extent := Vector2(12, 17).lerp(Vector2(24, 34), drift)
		var offset := Vector2(sin(seconds * 1.7 + i) * 4, -17 - drift * 23)
		var rect := Rect2(cup + offset - extent * Vector2(0.5, 1.0), extent)
		steam.draw_texture_rect(STEAM, rect, false, Color(Design.PAPER, sin(drift * PI) * 0.64))
