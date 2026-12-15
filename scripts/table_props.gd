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
var slots: Array[int] = [-1, -1]
var previews: Array[Vector2i] = []

func _ready() -> void:
	var table_center := Design.VELVET_ARENA.grow(-8).position + Design.VELVET_TABLE_CENTER
	for i in anchors.size():
		var radial := Vector2.from_angle(Design.PROP_RIM_ANGLES[i])
		anchors[i].position = table_center + radial * Design.VELVET_TABLE_RADII * Design.PROP_RIM_INSET

func _process(_delta: float) -> void:
	if visible and animate_steam and 0 in slots:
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
	for i in slots.size():
		var prop := slots[i]
		if prop < 0:
			continue
		var origin: Vector2 = anchors[i].position - ART_CENTER[prop] / ART_VIEWBOX * Design.PROP_SIZE
		var warmth := Design.PROP_LEFT_LIGHT if i == 0 else Design.PROP_RIGHT_LIGHT
		var extent := Design.PROP_SIZE
		var shadow_at := origin + Vector2(extent.x * 0.5, extent.y * 0.84)
		draw_set_transform(shadow_at, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 18.0, Color(0.13, 0.15, 0.20, 0.16), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		var tint := Color.WHITE.lerp(Color("#D6C29F"), warmth)
		draw_texture_rect(ART[prop], Rect2(origin, extent), false, tint)
		if prop == 0:
			_draw_steam(origin)

func _draw_steam(origin: Vector2) -> void:
	var seconds := Time.get_ticks_msec() * 0.001 if animate_steam else 0.4
	for i in 2:
		var drift := fposmod(seconds * 0.34 + i * 0.5, 1.0)
		var opacity := sin(drift * PI) * 0.58
		var offset := Vector2(25 + i * 4 + sin(drift * PI) * 3, -3 - drift * 12)
		draw_texture_rect(STEAM, Rect2(origin + offset, Vector2(14, 21)),
			false, Color(Design.PALETTE.ink, opacity))
