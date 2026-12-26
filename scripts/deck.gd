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
		angle: float = 0.0, scale_factor: float = 1.0, highlight := Color.TRANSPARENT, lift := 0.0, dense := false, flip_width := 1.0) -> void:
	var axes := Vector2(flip_width, 1.0) * scale_factor
	board.draw_set_transform(at, angle, axes)
	if lift > 0.0:
		var shadow := box(Design.SHADOW, int(SURFACE_RADIUS))
		shadow.shadow_size = ceili(9 * lift)
		shadow.shadow_color = Design.SHADOW
		board.draw_style_box(shadow, Rect2(Vector2(3, 10) * lift - SIZE / 2, SIZE))
	_draw_frame(board, Design.CARD_BACK if card.is_empty() else Design.PAPER, highlight)
	if not card.is_empty():
		var suit := card.right(1)
		var rank := card.left(-1)
		var ink := Design.RED_CARD if suit in ["♥", "♦"] else Design.INK_CARD
		var inset := 24 if dense or COURT_ART.has(rank) else 22
		draw_suit(board, suit, Vector2(-inset, -14), 11, ink)
		if COURT_ART.has(rank):
			board.draw_texture_rect(COURT_ART[rank], Rect2(-19, -31, 38, 62) if rank != "J" else Rect2(-18, -30, 36, 60), false)
		elif rank == "A":
			board.draw_texture_rect(ACE_ART, Rect2(-17, -22, 34, 44), false)
			draw_suit(board, suit, Vector2(0, 0), 18, ink)
		else:
			_draw_number_pips(board, suit, rank.to_int(), ink)
		draw_suit(board, suit, Vector2(inset, 16), 11, ink)
		# Rasterize both corner labels at twice their design size for rotated cards.
		board.draw_set_transform(at, angle, axes * 0.5)
		var rank_size := (35 if rank == "10" else 44) if dense else 40
		var corner := 46 if dense and rank != "10" else 44
		var half := RANK_FONT.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_size).x / 2
		board.draw_string(RANK_FONT, Vector2(-corner - half, -48), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_size, ink)
		board.draw_string(RANK_FONT, Vector2(44 - half, 76), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, ink)
	board.draw_set_transform(Vector2.ZERO)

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

static func draw_stock(board: Node2D, trump: String,
		at: Vector2, angle: float, scale_factor: float) -> void:
	var trump_at := at + (Vector2(6, 58) * scale_factor).rotated(angle)
	_draw_tucked_card(board, trump, trump_at, angle, scale_factor)
	var frame := Rect2(-SIZE / 2.0, SIZE)
	board.draw_set_transform(at, angle, Vector2.ONE * scale_factor)
	board.draw_style_box(box(Design.SHADOW, 9), Rect2(frame.position + Vector2(-2, 6), frame.size + Vector2(4, 4)))
	for edge in [6.0, 3.0]:
		board.draw_style_box(box(Design.PAPER_EDGE, 8), Rect2(frame.position + Vector2(0, edge), frame.size))
		board.draw_style_box(box(Design.PAPER, 7), Rect2(frame.position + Vector2(1.5, edge + 1.5), frame.size - Vector2(3, 3)))
	_draw_frame(board, Design.CARD_BACK, Color.TRANSPARENT)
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
			var shadow := _rounded_distance(at - Vector2(1.0, 3.0))
			var pixel := Color(Design.SHADOW, 0.32 * (1.0 - smoothstep(-1.0, 4.0, shadow)))
			pixel = pixel.blend(Color(Design.CARD_EDGE_DEPTH, 1.0 - smoothstep(-0.45, 0.45, depth)))
			var tone := clampf(ratio.y * 0.83 + ratio.x * 0.17, 0.0, 1.0)
			var surface := light.lerp(shade, tone)
			var grain := sin(float(x * 31 + y * 43)) * cos(float(x * 17 - y * 13))
			surface *= 1.0 + grain * 0.012
			surface.a = 1.0
			var near_edge := smoothstep(-2.3, -0.3, dist)
			var rim := light.lerp(bevel, smoothstep(0.20, 0.85, tone))
			surface = surface.lerp(rim, near_edge)
			pixel = pixel.blend(Color(surface, 1.0 - smoothstep(-0.25, 0.25, dist)))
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
		var key := MemberStyle.choice("back")
		if MemberStyle.DESIGNS.has(key):
			board.draw_texture_rect(MemberStyle.DESIGNS[key], Rect2(-SIZE / 2.0, SIZE).grow(-3), false)
		else:
			board.draw_texture_rect(BACK_ART, Rect2(-SIZE / 2.0, SIZE), false)
			MemberStyle.ornament(board, Vector2.ZERO, 18, key)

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
