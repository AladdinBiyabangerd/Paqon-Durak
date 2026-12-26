extends RefCounted

static var _cache := {}
static var _shader: Shader

static func apply(icon: TextureRect, ink: Color) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type canvas_item; uniform vec4 icon_ink : source_color; void fragment() { COLOR.rgb = icon_ink.rgb; COLOR.a *= icon_ink.a; }"
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("icon_ink", ink)
	icon.material = material

static func tinted(texture: Texture2D, ink: Color, duotone := true) -> Texture2D:
	if texture == null:
		return null
	var key := [texture, ink, duotone]
	if _cache.has(key):
		return _cache[key]
	var image := texture.get_image()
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
				image.set_pixel(x, y, Color(ink.r, ink.g, ink.b, alpha * ink.a))
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(Vector2i(texture.get_size()))
	_cache[key] = result
	return result
