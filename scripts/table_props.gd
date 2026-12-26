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
var animate_steam := true
var cup := Vector2.ZERO
var slots: Array[int] = [-1, -1]
var previews: Array[Vector2i] = []

func _ready() -> void:
	var table_center := Design.VELVET_ARENA.grow(-8).position + Design.VELVET_TABLE_CENTER
	for i in anchors.size():
		var radial := Vector2.from_angle(Design.PROP_RIM_ANGLES[i])
		anchors[i].position = table_center + radial * Design.VELVET_TABLE_RADII * Design.PROP_RIM_INSET

func fit_terrace(extent: Vector2, margin: float) -> void:
	var scale_factor := maxf(extent.x / 1024.0, extent.y / 1536.0)
	var source := Vector2(1024, 1536) * scale_factor
	cup = (extent - source) * Vector2(0.36, 0.35) + Vector2(270, 432) * scale_factor - Vector2(margin, 0)
	queue_redraw()

func _process(_delta: float) -> void:
	if visible and animate_steam:
		queue_redraw()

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
	if animate_steam:
		_draw_steam(cup)
	# Tea and baklava are already on the terrace. Only draw small optional accessories.
	var prop := slots[0]
	if prop < 2:
		return
	var at := Vector2(216, 278)
	var extent := Design.PROP_SIZE * 0.75
	draw_set_transform(at + Vector2(0, 11), 0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 18, Design.SHADOW, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(ART[prop], Rect2(at - extent * 0.5, extent), false)

func _draw_steam(origin: Vector2) -> void:
	var seconds := Time.get_ticks_msec() * 0.001
	for i in 3:
		var drift := fposmod(seconds * 0.39 + i / 3.0, 1.0)
		var extent := Vector2(12, 17).lerp(Vector2(24, 34), drift)
		var offset := Vector2(sin(seconds * 1.7 + i) * 4, -17 - drift * 23)
		var rect := Rect2(origin + offset - extent * Vector2(0.5, 1.0), extent)
		draw_texture_rect(STEAM, rect, false, Color(Design.PAPER, sin(drift * PI) * 0.64))
