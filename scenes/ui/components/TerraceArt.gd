extends RefCounted

const PEOPLE = preload("res://assets/craft/players.png")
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
		texture.region = Rect2(index % 3 * 418, ROWS[row], 418, ROWS[row + 1] - ROWS[row])
		texture.filter_clip = true
		items[index] = texture
	return items[index]

static func portrait(index: int) -> Texture2D:
	var slot := posmod(index, 6)
	if portraits.is_empty():
		var atlas := PEOPLE.get_image()
		atlas.convert(Image.FORMAT_RGBA8)
		for i in 6:
			var center := Vector2i([257, 762, 1267][i % 3], 251 if i < 3 else 750)
			var face := atlas.get_region(Rect2i(center - Vector2i(232, 232), Vector2i(464, 464)))
			face.resize(128, 128, Image.INTERPOLATE_BILINEAR)
			for y in 128:
				for x in 128:
					var color := face.get_pixel(x, y)
					color.a = clampf(64.0 - Vector2(x - 63.5, y - 63.5).length(), 0.0, 1.0)
					face.set_pixel(x, y, color)
			face.generate_mipmaps()
			portraits[i] = ImageTexture.create_from_image(face)
	return portraits[slot]

static func illustration(index: int, extent: float) -> TextureRect:
	var view := TextureRect.new()
	view.texture = item(index)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2.ONE * extent
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view
