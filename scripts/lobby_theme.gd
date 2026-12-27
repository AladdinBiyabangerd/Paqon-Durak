extends RefCounted

const Palette := {
	"hero_end": Color("#D5DCFF"), "bg": Color("#EEF1F6"), "top": Color("#F5F7FA"), "bottom": Color("#E6EBF2"),
	"panel": Color.WHITE, "chrome": Color("#F8FAFC"), "edge": Color("#DCE2EC"),
	"divider": Color("#E2E8F0"), "option": Color("#F1F5F9"), "option_ink": Color("#334155"),
	"brand": Color("#1E1B4B"), "bevel": Color("#312E81"), "gold_tint": Color("#FFF3D2"),
	"gold_ink": Color("#78450A"), "ink": Color("#0F172A"), "muted": Color("#475569"), "nav": Color("#64748B"),
	"quiet": Color("#94A3B8"), "accent": Color("#4F46E5"), "bright": Color("#6366F1"),
	"deep": Color("#4338CA"), "tint": Color("#EEF2FF"), "on_hero": Color("#E0E7FF"),
	"gold": Color("#F59E0B"), "shadow": Color("#0F172A0F"), "glow": Color("#4338CA33"),
}
const CARD_RADIUS := 18
const PLAY_RADIUS := 34
const MIN_TOUCH_DP := 48
const CHIP_RADIUS := 28
const CONTROL_RADIUS := 16
const BADGE_SIZE := 65
const SMALL_ICON := 24
const ART_WIDTH := 176
const CONTROL_PADDING := 4
const CODE_SIZE := 24
const BET_CHIP_WIDTH := 60
const BAR_PADDING := 10

static func box(fill: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style

static func card() -> StyleBoxFlat:
	var style := box(Palette.panel, CARD_RADIUS, 12)
	style.set_border_width_all(1)
	style.border_color = Palette.edge
	style.shadow_color = Palette.shadow
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 3)
	return style

static func backdrop() -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Palette.top, Palette.bottom])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 2
	texture.height = 512
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

static var gradients: Dictionary = {}

static func touch_minimum(window: Window) -> Vector2:
	var scale := window.get_stretch_transform().get_scale()
	# A headless display has no physical pixels. Its scene is sized in canvas units.
	if DisplayServer.get_name() == "headless":
		scale = Vector2.ONE
	if OS.has_feature("android"):
		scale *= 160.0 / maxf(1.0, DisplayServer.screen_get_dpi())
	return (Vector2.ONE * MIN_TOUCH_DP / scale.max(Vector2.ONE * 0.01)).ceil()

static func gradient_box(start: Color, end: Color, radius: int, padding: int, glossy := false, soft := false) -> StyleBoxTexture:
	var key := [start, end, radius, glossy, soft]
	if not gradients.has(key):
		var extent := radius * 4
		var bitmap := Image.create_empty(extent, extent, false, Image.FORMAT_RGBA8)
		var center := Vector2.ONE * extent * 0.5
		for y in extent:
			for x in extent:
				var offset := (Vector2(x + 0.5, y + 0.5) - center).abs()
				offset -= center - Vector2.ONE * radius
				var travel := float(y) / (extent - 1) if glossy else (
					0.68 * x + 0.32 * y) / (extent - 1)
				var color: Color
				if soft:
					color = start.lerp(end, travel)
				elif glossy:
					color = start.lerp(end, travel)
					if y <= 2:
						color = color.lerp(Palette.panel, 0.26)
					elif y >= extent - 4:
						color = Palette.bevel
				else:
					color = start.lerp(Palette.accent, travel * 2.0) if travel < 0.5 else (
						Palette.accent.lerp(end, (travel - 0.5) * 2.0))
				color.a = clampf(radius + 0.5 - offset.max(Vector2.ZERO).length(), 0, 1)
				bitmap.set_pixel(x, y, color)
		gradients[key] = ImageTexture.create_from_image(bitmap)
	var style := StyleBoxTexture.new()
	style.texture = gradients[key]
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, radius)
		style.set_content_margin(side, padding)
	return style

static func embolden(font: Font) -> FontVariation:
	var weight := FontVariation.new()
	weight.base_font = font
	weight.variation_embolden = 0.6
	return weight

static func switch_icon(enabled: bool) -> ImageTexture:
	var track: Color = Palette.accent if enabled else Palette.nav
	var knob := 26 if enabled else 10
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="20"><rect width="36" height="20" rx="10" fill="#%s"/><circle cx="%d" cy="10" r="7" fill="#fff"/></svg>'
	var bitmap := Image.new()
	bitmap.load_svg_from_string(svg % [track.to_html(false), knob])
	return ImageTexture.create_from_image(bitmap)

static func raised(fill: Color, radius: int, padding := CONTROL_PADDING) -> StyleBoxFlat:
	var surface := box(fill, radius, padding)
	surface.set_border_width_all(1)
	surface.set_border_width(SIDE_BOTTOM, 3)
	surface.border_color = Palette.edge
	surface.shadow_color = Palette.shadow
	surface.shadow_size = 3
	surface.shadow_offset = Vector2(0, 2)
	return surface
