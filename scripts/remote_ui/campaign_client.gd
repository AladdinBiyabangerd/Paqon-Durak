extends Node

const Validator = preload("res://scripts/remote_ui/remote_ui_validator.gd")
const Defaults = Validator.Defaults
const URL := "https://appsbackend.up.railway.app/v1/apps/pagon/ui/campaign"
var _image_key := ""
var _image: ImageTexture
var session := Crypto.new().generate_random_bytes(16).hex_encode()

static func parse(raw: PackedByteArray, uid: String) -> Dictionary:
	if raw.is_empty() or raw.size() > Defaults.MAX_BYTES or uid.is_empty():
		return {}
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or data.get("uid") != uid or data.get("format") not in ["banner", "popup"]:
		return {}
	for key in ["id", "version", "now", "end"]:
		if not Validator._integer(data.get(key), 1, 9007199254740991):
			return {}
		data[key] = int(data[key])
	if data.end <= data.now or not Validator._valid_layout({"sections":Defaults.SECTIONS, "target":data.get("target"), "copy":data.get("copy")}):
		return {}
	if data.has("asset") and not Validator.Assets.manifest({"banner":data.asset}):
		return {}
	return data

func revoked(token: String, item: Dictionary) -> bool:
	var headers := PackedStringArray(["Authorization: Bearer " + token, "X-Pagon-Session: " + session])
	var path := "?current=%d&version=%d" % [item.id, item.version]
	var bytes := await _fetch(path, headers, 256)
	if bytes.is_empty():
		return false
	var status: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	return status is Dictionary and status.get("active") == false

func select(token: String, uid: String, safe: Callable) -> Dictionary:
	var headers := PackedStringArray(["Authorization: Bearer " + token, "X-Pagon-Session: " + session])
	var item := parse(await _fetch("", headers, Defaults.MAX_BYTES), uid)
	if item.is_empty() or not safe.call():
		return {}
	var texture: ImageTexture
	if item.has("asset"):
		var key := uid + ":" + str(item.asset.id)
		if _image_key != key:
			var raw := await _fetch("/" + item.asset.path, headers, int(item.asset.bytes))
			var image := Validator.Assets.decode(item.asset, raw)
			if not image or not safe.call():
				return {}
			_image_key = key
			_image = ImageTexture.create_from_image(image)
		texture = _image
	var path := "?id=%d&version=%d" % [item.id, item.version]
	var start := Time.get_ticks_msec()
	var claim := parse(await _fetch(path, headers, Defaults.MAX_BYTES, HTTPClient.METHOD_POST), uid)
	if claim.is_empty() or claim.id != item.id or claim.version != item.version or not safe.call():
		return {}
	claim.texture = texture
	claim.deadline = start + (claim.end - claim.now) * 1000
	return claim

func _fetch(path: String, headers: PackedStringArray, limit: int, method := HTTPClient.METHOD_GET) -> PackedByteArray:
	var http := HTTPRequest.new()
	add_child(http)
	http.max_redirects = 0
	http.timeout = 8
	http.body_size_limit = limit
	if http.request(URL + path, headers, method) != OK:
		http.queue_free()
		push_warning("Campaign request could not start")
		return PackedByteArray()
	var reply: Array = await http.request_completed
	http.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		if reply[1] != 204:
			push_warning("Campaign unavailable (HTTP %d)" % reply[1])
		return PackedByteArray()
	return reply[3]
