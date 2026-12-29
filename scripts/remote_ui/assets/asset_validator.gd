extends RefCounted

const MAX_BYTES := 2 * 1024 * 1024
const MAX_SIDE := 2048
const MAX_PIXELS := 3145728

static func manifest(value: Variant) -> bool:
	if not value is Dictionary or value.size() > 2:
		return false
	for slot in value:
		if slot not in ["background", "banner"] or not _valid(value[slot]):
			return false
	return true

static func _valid(asset: Variant) -> bool:
	if not asset is Dictionary or asset.size() != 8:
		return false
	var digest: Variant = asset.get("sha256")
	if not digest is String or digest.length() != 64 or not digest.is_valid_hex_number(false) or digest != digest.to_lower():
		return false
	if asset.get("id") != digest or asset.get("path") != "assets/" + digest or asset.get("format") not in ["png", "webp"]:
		return false
	for key in ["bytes", "width", "height", "version"]:
		var v: Variant = asset.get(key)
		if not (v is int or v is float) or v < 1 or v > 2147483647 or floor(v) != v:
			return false
	return asset.bytes <= MAX_BYTES and asset.width <= MAX_SIDE and asset.height <= MAX_SIDE and asset.width * asset.height <= MAX_PIXELS

static func decode(asset: Dictionary, data: PackedByteArray) -> Image:
	if data.size() != asset.bytes or data.size() < 30:
		return null
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(data) != OK or hash.finish().hex_encode() != asset.sha256:
		return null
	var expected := Vector2i(asset.width, asset.height)
	if _dimensions(data, asset.format) != expected:
		return null
	var image := Image.new()
	var err := image.load_png_from_buffer(data) if asset.format == "png" else image.load_webp_from_buffer(data)
	if err != OK or image.get_size() != expected:
		return null
	return image

# Check encoded dimensions before allocating the decoded image.
static func _dimensions(data: PackedByteArray, format: String) -> Vector2i:
	if format == "png":
		if data.slice(0, 8).hex_encode() != "89504e470d0a1a0a" or data.slice(12, 16).get_string_from_ascii() != "IHDR":
			return Vector2i.ZERO
		return Vector2i(data.slice(16, 20).hex_encode().hex_to_int(), data.slice(20, 24).hex_encode().hex_to_int())
	if data.slice(0, 4).get_string_from_ascii() != "RIFF" or data.slice(8, 12).get_string_from_ascii() != "WEBP":
		return Vector2i.ZERO
	match data.slice(12, 16).get_string_from_ascii():
		"VP8 ":
			return Vector2i(data.decode_u16(26) & 16383, data.decode_u16(28) & 16383)
		"VP8L":
			var bits := data.decode_u32(21)
			return Vector2i(1 + (bits & 16383), 1 + ((bits >> 14) & 16383))
		"VP8X":
			if not (data[20] & 2):
				return Vector2i(1 + data.decode_u16(24) + (data[26] << 16), 1 + data.decode_u16(27) + (data[29] << 16))
	return Vector2i.ZERO
