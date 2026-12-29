extends HTTPRequest

const Validator = preload("res://scripts/remote_ui/assets/asset_validator.gd")
const Client = preload("res://scripts/remote_ui/remote_ui_client.gd")

func _ready() -> void:
	timeout = 12.0
	max_redirects = 0
	accept_gzip = false

func _origin() -> String:
	return Client.ENDPOINT.get_base_dir()

func fetch(asset: Dictionary) -> PackedByteArray:
	body_size_limit = mini(asset.bytes, Validator.MAX_BYTES)
	if request(_origin() + "/" + asset.path) != OK:
		return PackedByteArray()
	var response: Array = await request_completed
	if response[0] != RESULT_SUCCESS or response[1] != 200:
		return PackedByteArray()
	return response[3]
