extends RefCounted

const PEOPLE = preload("res://assets/performance/faces.png")
const ITEMS = preload("res://assets/lobby/illustrations.png")
const TABLE = preload("res://assets/craft/terrace.png")
const COINS := 6
const CROWN := 7
const BOOK := 8
const INVITE := 4
const CARDS := 5
const ROOM := 3
const ROWS := [0, 412, 819, 1254]
static var portraits := {}
static var items := {}

static func item(index: int) -> Texture2D:
	if not items.has(index):
		var row := floori(index / 3.0)
		var texture := AtlasTexture.new()
		texture.atlas = ITEMS
		# The original sheet uses unequal rows. Scale shared edges once per tile.
		var width := ITEMS.get_width() / 3.0
		var scale_y := ITEMS.get_height() / 1254.0
		var top := roundi(ROWS[row] * scale_y)
		texture.region = Rect2(index % 3 * width, top, width, roundi(ROWS[row + 1] * scale_y) - top)
		texture.filter_clip = true
		items[index] = texture
	return items[index]

static func portrait(index: int) -> Texture2D:
	var slot := posmod(index, 6)
	if not portraits.has(slot):
		var face := AtlasTexture.new()
		face.atlas = PEOPLE
		face.region = Rect2((slot % 3) * 128, floori(slot / 3.0) * 128, 128, 128)
		face.filter_clip = true
		portraits[slot] = face
	return portraits[slot]

static func illustration(index: int, extent: float) -> TextureRect:
	var view := TextureRect.new()
	view.texture = item(index)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2.ONE * extent
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view
