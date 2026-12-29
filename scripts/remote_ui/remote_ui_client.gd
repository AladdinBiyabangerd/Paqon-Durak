extends HTTPRequest

const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")
const ENDPOINT := "https://appsbackend.up.railway.app/v1/apps/pagon/ui/config"
signal completed(status: int, raw: String, etag: String)

func _ready() -> void:
	# The public ETag identifies the exact JSON bytes stored by the cache.
	accept_gzip = false
	timeout = 5.0
	body_size_limit = Defaults.MAX_BYTES
	max_redirects = 0
	request_completed.connect(_response)

func fetch(version: int, etag: String) -> void:
	var url := "%s?platform=android&schema_version=%d&version_code=%d" % [_endpoint(), Defaults.SCHEMA, version]
	var headers := PackedStringArray()
	if not etag.is_empty():
		headers.append("If-None-Match: " + etag)
	var error := request(url, headers)
	if error != OK:
		push_warning("Remote UI request failed: " + error_string(error))
		completed.emit(0, "", "")

func _endpoint() -> String:
	return ENDPOINT

func _response(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != RESULT_SUCCESS:
		completed.emit(0, "", "")
		return
	var tag := ""
	for header in headers:
		if header.to_lower().begins_with("etag:"):
			tag = header.substr(5).strip_edges()
	var raw := body.get_string_from_utf8() if code == 200 else ""
	if code == 200 and raw.to_utf8_buffer() != body:
		completed.emit(0, "", "")
		return
	completed.emit(code, raw, tag)
