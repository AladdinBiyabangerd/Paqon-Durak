extends RefCounted

static var _cache := {}
static var _shader: Shader
static var _materials := {}
const SOURCES = preload("res://assets/performance/icons.res")

# CPU copies of the original imported glyphs avoid synchronizing with the GPU.
static func pixels(texture: Texture2D) -> Image:
	if texture.has_meta("icon_pixels"):
		return texture.get_meta("icon_pixels").duplicate()
	var source: Texture2D = texture.atlas if texture is AtlasTexture else texture
	var id := "i" + str(hash(source.resource_path))
	var region := texture is AtlasTexture
	if region and not SOURCES.has_meta(id):
		var pos := Vector2i(texture.region.position)
		id += "_%d_%d" % [pos.x, pos.y]
		region = false
	if not SOURCES.has_meta(id):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(SOURCES.get_meta(id)) != OK:
		push_warning("Cannot decode " + source.resource_path)
		return null
	return img.get_region(Rect2i(texture.region)) if region else img

static func apply(icon: TextureRect, ink: Color) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type canvas_item; uniform vec4 icon_ink : source_color; void fragment() { COLOR.rgb = icon_ink.rgb; COLOR.a *= icon_ink.a; }"
	if not _materials.has(ink):
		var material := ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("icon_ink", ink)
		_materials[ink] = material
	icon.material = _materials[ink]

static func tinted(texture: Texture2D, ink: Color, duotone := true, detail := Color.TRANSPARENT) -> Texture2D:
	if texture == null:
		return null
	var key := [texture, ink, duotone, detail]
	if _cache.has(key):
		return _cache[key]
	var image := pixels(texture)
	if image == null or image.is_empty():
		return texture
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			var alpha := pixel.a
			if duotone and ink == Color.WHITE:
				alpha *= clampf(1.45 - pixel.get_luminance(), 0.72, 1.0)
			if alpha > 0.0:
				var color := ink
				if detail.a > 0:
					color = ink.lerp(detail, smoothstep(0.33, 0.87, pixel.get_luminance()))
				image.set_pixel(x, y, Color(color, alpha * color.a))
	var result := ImageTexture.create_from_image(image)
	result.set_meta("icon_pixels", image)
	result.set_size_override(Vector2i(texture.get_size()))
	_cache[key] = result
	return result
