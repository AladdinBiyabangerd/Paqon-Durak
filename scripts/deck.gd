extends RefCounted

const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const RANK_FONT = preload("res://assets/Fraunces.ttf")
const BACK_ART = preload("res://assets/craft/sebekeli-back.svg")
const ACE_ART = preload("res://assets/craft/ace-medallion.svg")
const COURT_ART := {
	"J": preload("res://assets/craft/court-jack.svg"),
	"Q": preload("res://assets/craft/court-queen.svg"),
	"K": preload("res://assets/craft/court-king.svg")
}
const SIZE := Vector2(68, 98)
const SURFACE_BOUNDS := Rect2(Vector2(-42, -56), Vector2(84, 116))
const SURFACE_RADIUS := 8.0
static var paper_surface: ImageTexture
static var back_surface: ImageTexture
static var suit_textures := {}

static func box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

static func draw_card(board: Node2D, card: String, at: Vector2,
		angle: float = 0.0, scale_factor: float = 1.0, highlight := Color.TRANSPARENT) -> void:
	board.draw_set_transform(at, angle, Vector2.ONE * scale_factor)
	_draw_frame(board, Design.CARD_BACK if card.is_empty() else Design.PAPER, highlight)
	if not card.is_empty():
		var suit := card.right(1)
		var rank := card.left(-1)
		var ink := Design.RED_CARD if suit in ["♥", "♦"] else Design.INK_CARD
		_draw_index(board, rank, suit, ink)
		if COURT_ART.has(rank):
			board.draw_texture_rect(COURT_ART[rank], Rect2(-14, -35, 28, 70), false)
		elif rank == "A":
			board.draw_texture_rect(ACE_ART, Rect2(-18, -26, 42, 54), false)
			draw_suit(board, suit, Vector2(3, 1), 22, ink)
		else:
			_draw_number_pips(board, suit, rank.to_int(), ink)
		var index_width := RANK_FONT.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		board.draw_string(RANK_FONT, Vector2(22 - index_width / 2, 38), rank,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
		draw_suit(board, suit, Vector2(22, 16), 9, ink)
	board.draw_set_transform(Vector2.ZERO)

static func _draw_index(board: Node2D, rank: String, suit: String, ink: Color) -> void:
	var width := RANK_FONT.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	board.draw_string(RANK_FONT, Vector2(-22 - width / 2, -24), rank,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
	draw_suit(board, suit, Vector2(-22, -14), 9, ink)

static func _draw_number_pips(board: Node2D, suit: String, count: int, ink: Color) -> void:
	var rows := 3 if count < 9 else 4
	for row in rows:
		var y := lerpf(-29.0, 29.0, float(row) / (rows - 1))
		var left := -6.0 if row == 0 else -10.0
		var right := 6.0 if row == rows - 1 else 10.0
		draw_suit(board, suit, Vector2(left, y), 10, ink, PI if y > 0 else 0.0)
		draw_suit(board, suit, Vector2(right, y), 10, ink, PI if y > 0 else 0.0)
	var extra := count - rows * 2
	for i in extra:
		var y := 0.0
		if rows == 3 or extra == 2:
			var midpoint := 14.5 if rows == 3 else 19.0
			y = -midpoint if i == 0 else midpoint
		draw_suit(board, suit, Vector2(0, y), 10, ink, PI if y > 0 else 0.0)

static func draw_stock(board: Node2D, trump: String, count: int,
		at: Vector2, angle: float, scale_factor: float) -> void:
	var trump_at := at + (Vector2(4, 39) * scale_factor).rotated(angle)
	_draw_tucked_card(board, trump, trump_at, angle, scale_factor)
	var frame := Rect2(-SIZE / 2.0, SIZE)
	board.draw_set_transform(at, angle, Vector2.ONE * scale_factor)
	board.draw_style_box(box(Design.SHADOW, 9), Rect2(frame.position + Vector2(-2, 6), frame.size + Vector2(4, 4)))
	for edge in [6.0, 3.0]:
		board.draw_style_box(box(Design.PAPER_EDGE, 8), Rect2(frame.position + Vector2(0, edge), frame.size))
		board.draw_style_box(box(Design.PAPER, 7), Rect2(frame.position + Vector2(1.5, edge + 1.5), frame.size - Vector2(3, 3)))
	_draw_frame(board, Design.CARD_BACK, Color.TRANSPARENT)
	var value := str(count)
	var width := RANK_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var badge := Rect2(-width / 2 - 7, -15, width + 14, 30)
	board.draw_style_box(box(Design.PALETTE.rim, 9), badge)
	board.draw_style_box(box(Design.PALETTE.bg, 8), badge.grow(-1))
	board.draw_string(RANK_FONT, Vector2(-width / 2, 8), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Design.PAPER)
	board.draw_set_transform(Vector2.ZERO)

static func _draw_tucked_card(board: Node2D, card: String, at: Vector2,
		angle: float, scale_factor: float) -> void:
	board.draw_set_transform(at, angle + PI / 2.0, Vector2.ONE * scale_factor)
	_draw_frame(board, Design.PAPER, Color.TRANSPARENT)
	board.draw_set_transform(at, angle)
	var suit := card.right(1)
	var ink := Design.RED_CARD if suit in ["♥", "♦"] else Design.INK_CARD
	var rank := card.left(-1)
	var edge := Vector2(0, SIZE.x * scale_factor / 2.0 - 9.0)
	var rank_width := RANK_FONT.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var rank_origin := edge + Vector2(-rank_width / 2.0 - 7, 4)
	board.draw_string(RANK_FONT, rank_origin, rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	draw_suit(board, suit, edge + Vector2(rank_width / 2.0 + 5, -1), 13, ink)
	board.draw_set_transform(Vector2.ZERO)

static func prepare_surfaces() -> void:
	if paper_surface != null:
		return
	paper_surface = _make_surface(Design.PAPER, Design.PAPER_SHADE, Design.PAPER_EDGE)
	back_surface = _make_surface(Design.CARD_BACK_LIGHT, Design.CARD_BACK_SHADE, Design.CARD_BACK_LINE)

static func _make_surface(light: Color, shade: Color, bevel: Color) -> ImageTexture:
	var dimensions := Vector2i(SURFACE_BOUNDS.size * Design.ART_DENSITY)
	var image := Image.create_empty(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	for y in dimensions.y:
		for x in dimensions.x:
			var ratio := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(dimensions)
			var at := SURFACE_BOUNDS.position + ratio * SURFACE_BOUNDS.size
			var dist := _rounded_distance(at)
			var depth := _rounded_distance(at - Vector2(0, 2.2))
			var shadow := _rounded_distance(at - Vector2(1.5, 5.0))
			var pixel := Color(Design.SHADOW, 0.43 * (1.0 - smoothstep(-1.0, 6.0, shadow)))
			pixel = pixel.blend(Color(Design.CARD_EDGE_DEPTH, 1.0 - smoothstep(-0.45, 0.45, depth)))
			var tone := clampf(ratio.y * 0.83 + ratio.x * 0.17, 0.0, 1.0)
			var surface := light.lerp(shade, tone)
			var grain := sin(float(x * 31 + y * 43)) * cos(float(x * 17 - y * 13))
			surface *= 1.0 + grain * 0.035
			surface.a = 1.0
			var near_edge := smoothstep(-2.3, -0.3, dist)
			var rim := light.lerp(bevel, smoothstep(0.20, 0.85, tone))
			surface = surface.lerp(rim, near_edge)
			pixel = pixel.blend(Color(surface, 1.0 - smoothstep(-0.45, 0.45, dist)))
			image.set_pixel(x, y, pixel)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _rounded_distance(at: Vector2) -> float:
	var corner := at.abs() - SIZE / 2.0 + Vector2.ONE * SURFACE_RADIUS
	return corner.max(Vector2.ZERO).length() + minf(maxf(corner.x, corner.y), 0.0) - SURFACE_RADIUS

static func _draw_frame(board: Node2D, face: Color, highlight: Color) -> void:
	if highlight.a > 0.0:
		board.draw_style_box(box(highlight, 10), Rect2(-SIZE / 2, SIZE).grow(2))
	board.draw_texture_rect(back_surface if face == Design.CARD_BACK else paper_surface, SURFACE_BOUNDS, false)
	if face == Design.CARD_BACK:
		board.draw_texture_rect(BACK_ART, Rect2(-SIZE / 2.0, SIZE), false)
		MemberStyle.ornament(board, Vector2.ZERO, 18, MemberStyle.choice("back"))

static func draw_suit(board: Node2D, suit: String, center: Vector2,
		size: float, ink: Color, rotation: float = 0.0) -> void:
	# Only four fixed sizes are used. Reuse the original geometry as tinted
	# mipmapped masks instead of tessellating every pip on every drag frame.
	var key := Vector3i(suit.unicode_at(0), int(size), int(rotation == PI))
	if not suit_textures.has(key):
		suit_textures[key] = _make_suit(suit, size, rotation)
	var texture: Texture2D = suit_textures[key]
	if texture != null:
		var extent := Vector2.ONE * (size + 4.0)
		board.draw_texture_rect(texture, Rect2(center - extent * 0.5, extent), false, ink)
		return
	_draw_vector_suit(board, suit, center, size, ink, rotation)

static func _outline_points(suit: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	match suit:
		"♦":
			points = PackedVector2Array([Vector2(0, -0.54), Vector2(0.42, 0), Vector2(0, 0.54), Vector2(-0.42, 0)])
		"♥", "♠":
			for i in 40:
				var t := TAU * i / 40.0
				var x := pow(sin(t), 3) * 0.47
				var y := -(13*cos(t) - 5*cos(2*t) - 2*cos(3*t) - cos(4*t)) / 34.0
				points.append(Vector2(x, y if suit == "♥" else -y - 0.1))
	return points

const CLUB_CENTERS := [Vector2(0, -0.25), Vector2(-0.27, 0.06), Vector2(0.27, 0.06)]
const STEM := [Vector2(-0.07, 0.02), Vector2(0.07, 0.02), Vector2(0.08, 0.31),
	Vector2(0.20, 0.47), Vector2(-0.20, 0.47), Vector2(-0.08, 0.31)]

static func _polygons(suit: String) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	if suit in ["♠", "♣"]:
		shapes.append(PackedVector2Array(STEM))
	var points := _outline_points(suit)
	if not points.is_empty():
		shapes.append(points)
	return shapes

static func _make_suit(suit: String, size: float, rotation: float) -> ImageTexture:
	var span := int(size) + 4
	var center := Vector2.ONE * span * 0.5
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">' % [span, span]
	if suit == "♣":
		for point: Vector2 in CLUB_CENTERS:
			var dot := center + point.rotated(rotation) * size
			svg += '<circle cx="%f" cy="%f" r="%f" fill="white"/>' % [dot.x, dot.y, size * 0.23]
	for polygon in _polygons(suit):
		var coords := PackedStringArray()
		for point in polygon:
			var pos := center + point.rotated(rotation) * size
			coords.append("%f,%f" % [pos.x, pos.y])
		svg += '<polygon points="%s" fill="white" stroke="white" stroke-width="0.75"/>' % " ".join(coords)
	var image := Image.new()
	var error := image.load_svg_from_string(svg + "</svg>", Design.ART_DENSITY)
	if error != OK:
		push_warning("Suit rasterization failed: " + error_string(error))
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _draw_vector_suit(board: Node2D, suit: String, center: Vector2,
		size: float, ink: Color, rotation: float) -> void:
	if suit == "♣":
		for point: Vector2 in CLUB_CENTERS:
			board.draw_circle(center + point.rotated(rotation) * size, size * 0.23, ink, true, -1, true)
	for polygon in _polygons(suit):
		_draw_symbol_polygon(board, polygon, center, size, ink, rotation)

static func _draw_symbol_polygon(board: Node2D, points: PackedVector2Array,
		center: Vector2, size: float, ink: Color, rotation: float) -> void:
	for i in points.size():
		points[i] = center + points[i].rotated(rotation) * size
	board.draw_colored_polygon(points, ink)
	points.append(points[0])
	board.draw_polyline(points, ink, 0.75, true)
