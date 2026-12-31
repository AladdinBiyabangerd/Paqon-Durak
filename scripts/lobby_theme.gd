extends RefCounted

const Tokens = preload("res://scripts/remote_ui/theme_tokens.gd")
const ORIGINAL := {
	"bg": Color("#213732"), "panel": Color("#34534A"), "edge": Color("#759587"),
	"gold": Color("#E4BB83"), "rim": Color("#FFE3B4"), "accent": Color("#EFC991"),
	"ink": Color("#29302B"), "text": Color("#FFF1DC"), "muted": Color("#D6E3D6"),
	"selected": Color("#963B49"), "shadow": Color("#0D0B0433"),
}

# Shared controls keep references to this dictionary, so update it in place.
static var Emerald: Dictionary = ORIGINAL.duplicate()
static var active_key := "default"
static var custom := {}
static var tokens := {}

static func activate(key: String, palette: Dictionary) -> bool:
	if active_key == key and custom == palette and not tokens.is_empty():
		return false
	active_key = key
	custom = palette.duplicate(true)
	gradients.clear()
	tokens = Tokens.resolve(SEASONS.get(key, ORIGINAL), key, custom)
	Emerald.merge(ORIGINAL, true)
	if themed():
		Emerald.merge({"bg":tokens.bg, "panel":tokens.surface, "text":tokens.text, "muted":tokens.muted,
			"accent":tokens.accent, "rim":tokens.accent, "gold":tokens.accent, "edge":tokens.border,
			"ink":tokens.on_primary, "selected":tokens.surface.lerp(tokens.accent, 0.12)}, true)
	return true

static func themed() -> bool:
	return active_key != "default" or not custom.is_empty()

const SEASONS := {
	"novruz": {"bg": Color("#153F32"), "accent": Color("#FFCBAB")},
	"winter": {"bg": Color("#152D50"), "accent": Color("#BCE7FF")},
	"summer": {"bg": Color("#074654"), "accent": Color("#FFE385")},
	"tournament": {"bg": Color("#391E30"), "accent": Color("#FFCD68")},
}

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

static func backdrop(gradient: Gradient = null) -> TextureRect:
	if not gradient:
		gradient = Gradient.new()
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

static func emerald_surface(selected := false) -> StyleBoxFlat:
	var surface := box(Emerald.selected if selected else Emerald.panel, CONTROL_RADIUS)
	surface.set_border_width_all(1)
	surface.border_color = Emerald.rim if selected else Emerald.edge
	surface.shadow_color = Emerald.shadow
	surface.shadow_size = 4
	surface.shadow_offset = Vector2(0, 2)
	return surface

static func home_gold() -> Color:
	return ORIGINAL.gold if active_key == "winter" and custom.is_empty() else Emerald.gold

static func glass(radius: int, pressed := false) -> StyleBoxFlat:
	var panel := emerald_surface(pressed)
	panel.set_corner_radius_all(radius)
	panel.border_color = Color(Emerald.edge, 0.42)
	panel.shadow_size = 2
	return panel

static func home_play(radius: int, pressed := false) -> StyleBoxTexture:
	if active_key == "winter" and custom.is_empty():
		var top: Color = ORIGINAL.rim
		var bottom: Color = ORIGINAL.gold.darkened(0.08)
		return gradient_box(bottom if pressed else top, top if pressed else bottom, radius, 2 * CONTROL_PADDING, true, true)
	return champagne(radius, pressed)

static func champagne(radius: int, pressed := false) -> StyleBoxTexture:
	if themed():
		return gradient_box(tokens.primary, tokens.primary, radius, 2 * CONTROL_PADDING, true, true)
	var start: Color = Emerald.gold.lightened(0.05)
	var end: Color = Emerald.gold.darkened(0.08)
	return gradient_box(end if pressed else start, start if pressed else end, radius, 2 * CONTROL_PADDING, true, true)

static func emerald_focus(radius := CONTROL_RADIUS) -> StyleBoxFlat:
	var ring := box(Color.TRANSPARENT, radius)
	ring.set_border_width_all(2)
	ring.border_color = Emerald.rim
	return ring

const RAMPS = preload("res://assets/performance/ramps.res")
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
		var id := "r" + str(hash(key))
		if RAMPS.has_meta(id):
			var prepared := Image.new()
			if prepared.load_png_from_buffer(RAMPS.get_meta(id)) == OK:
				gradients[key] = ImageTexture.create_from_image(prepared)
			else:
				push_warning("Could not decode the button gradient")
	if not gradients.has(key):
		# A near-circular gold button needs a continuous ramp across the nine-patch seam.
		var extent := radius * 2 + 2 if glossy and soft else radius * 4
		var bitmap := Image.create_empty(extent, extent, false, Image.FORMAT_RGBA8)
		var center := Vector2.ONE * extent * 0.5
		for y in extent:
			for x in extent:
				var offset := (Vector2(x + 0.5, y + 0.5) - center).abs()
				offset -= center - Vector2.ONE * radius
				var travel := float(y) / (extent - 1) if glossy else (
					0.68 * x + 0.32 * y) / (extent - 1)
				var color: Color
				if soft and glossy:
					var border := clampf(offset.max(Vector2.ZERO).length() - radius + 1.5, 0.0, 1.0)
					color = start.lerp(end, travel).lerp(Emerald.rim, border)
				elif soft:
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
	var track: Color = Emerald.selected if enabled else Emerald.bg
	var border: Color = Emerald.rim if enabled else Emerald.edge
	var knob := 35 if enabled else 13
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="26">' + \
		'<rect x="1" y="1" width="46" height="24" rx="12" fill="#%s" stroke="#%s"/>' + \
		'<circle cx="%d" cy="13" r="9" fill="#%s"/></svg>'
	var bitmap := Image.new()
	bitmap.load_svg_from_string(svg % [track.to_html(false), border.to_html(false), knob, Emerald.text.to_html(false)], 2.0)
	var texture := ImageTexture.create_from_image(bitmap)
	texture.set_size_override(Vector2i(48, 26))
	return texture

static func raised(fill: Color, radius: int, padding := CONTROL_PADDING) -> StyleBoxFlat:
	var surface := box(fill, radius, padding)
	surface.set_border_width_all(1)
	surface.set_border_width(SIDE_BOTTOM, 3)
	surface.border_color = Palette.edge
	surface.shadow_color = Palette.shadow
	surface.shadow_size = 3
	surface.shadow_offset = Vector2(0, 2)
	return surface
