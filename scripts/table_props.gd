extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const STEAM = preload("res://assets/craft/steam.svg")
const ART := [
	preload("res://assets/craft/armudu.svg"),
	preload("res://assets/craft/paxlava.svg"),
	preload("res://assets/craft/tesbeh.svg"),
	preload("res://assets/craft/nerd-zerleri.svg"),
	preload("res://assets/craft/leblebi.svg")
]

var slots: Array[int] = [-1, -1]
var previews: Array[Vector2i] = []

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

func reroll() -> void:
	var previous := slots.duplicate()
	while slots == previous:
		var order := range(ART.size())
		order.shuffle()
		slots.assign([order[0], order[1] if randi_range(1, 2) == 2 else -1])
		if randi_range(0, 1) == 1:
			slots.reverse()

func draw(board: CanvasItem, seconds: float) -> void:
	for i in slots.size():
		var prop := slots[i]
		if prop < 0:
			continue
		var at: Vector2 = Design.PROP_ANCHORS[i]
		board.draw_texture_rect(ART[prop], Rect2(at - Design.PROP_SIZE / 2, Design.PROP_SIZE), false)
		if prop == 0:
			_draw_steam(board, at, seconds)

func _draw_steam(board: CanvasItem, at: Vector2, seconds: float) -> void:
	for i in 2:
		var drift := fposmod(seconds * 0.34 + i * 0.5, 1.0)
		var opacity := sin(drift * PI) * 0.72
		var offset := Vector2(-7 + i * 4 + sin(drift * PI) * 3, -27 - drift * 12)
		board.draw_texture_rect(STEAM, Rect2(at + offset, Vector2(14, 21)),
			false, Color(1.0, 1.0, 1.0, opacity))
