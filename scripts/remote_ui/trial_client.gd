extends Node

# Test releases are scoped to the authenticated account and never enter the public cache.
const Validator = preload("res://scripts/remote_ui/remote_ui_validator.gd")
const Client = preload("res://scripts/remote_ui/remote_ui_client.gd")
const URL := "https://appsbackend.up.railway.app/v1/apps/pagon/ui/trial"
signal changed_config

const Cache = preload("res://scripts/remote_ui/assets/asset_cache.gd")
var cache_root := "user://private_trial"
var suspended := false
var version := 0
var account_uid := ""
var config := {}
var expires := 0
var _request: HTTPRequest
var _epoch := 0
var _next := 0
var _expiry_timer: Timer

func start(code: int) -> void:
	version = code
	GuestIdentity.signed_out.connect(clear)
	GuestIdentity.ready_for_online_play.connect(_identity)
	GuestIdentity.id_token_result.connect(_token)
	GuestIdentity.unavailable.connect(_unavailable)
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(_refresh)
	timer.start(60)
	_expiry_timer = Timer.new()
	_expiry_timer.one_shot = true
	add_child(_expiry_timer)
	_expiry_timer.timeout.connect(_expire)
	_refresh.call_deferred()

func _expire() -> void:
	if not config.is_empty():
		config = {}
		changed_config.emit()

func _cache() -> RefCounted:
	return Cache.new(cache_root.path_join(account_uid.sha256_text()))

func clear() -> void:
	if not account_uid.is_empty():
		var folder: String = _cache().root
		if DirAccess.dir_exists_absolute(folder):
			for name in DirAccess.get_files_at(folder):
				if DirAccess.remove_absolute(folder.path_join(name)) != OK:
					push_warning("Could not evict trial image")
			if DirAccess.remove_absolute(folder) != OK:
				push_warning("Could not remove trial cache")
	_epoch += 1
	_next = 0
	account_uid = ""
	_expire()
	if _request:
		_request.queue_free()
		_request = null

func _identity(uid: String, _name: String) -> void:
	if uid != account_uid:
		clear()
		_refresh.call_deferred()

func _unavailable(_reason: String) -> void:
	if GuestIdentity.uid != account_uid:
		clear()

func _refresh() -> void:
	if not suspended and not GuestIdentity.uid.is_empty() and not GuestIdentity.changing and not GuestIdentity.offline():
		GuestIdentity.request_id_token()

func current(uid: String) -> Dictionary:
	if uid.is_empty() or account_uid != uid or Time.get_ticks_msec() >= expires:
		return {}
	return config

func _token(token: String) -> void:
	if suspended or token.is_empty() or GuestIdentity.uid.is_empty() or GuestIdentity.changing:
		return
	if _request or Time.get_ticks_msec() < _next:
		return
	account_uid = GuestIdentity.uid
	_next = Time.get_ticks_msec() + 45000
	var epoch := _epoch
	_request = HTTPRequest.new()
	add_child(_request)
	_request.timeout = 10.0
	_request.max_redirects = 0
	var result := await _load(token, epoch)
	if epoch != _epoch:
		return
	_request.queue_free()
	_request = null
	if GuestIdentity.uid != account_uid or GuestIdentity.changing:
		clear()
		return
	var changed := result != config or (not result.is_empty() and Time.get_ticks_msec() >= expires)
	config = result
	expires = Time.get_ticks_msec() + 90000
	if _expiry_timer and not result.is_empty():
		_expiry_timer.start(90)
	if changed:
		changed_config.emit()

func _load(token: String, epoch: int) -> Dictionary:
	var path := "?schema_version=%d&version_code=%d&experiments=1" % [Client.Defaults.SCHEMA, version]
	var raw := await _fetch_bytes(path, token, Client.Defaults.MAX_BYTES + 1024)
	if raw.is_empty() or epoch != _epoch:
		return {}
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or data.get("uid") != account_uid or not data.has("config"):
		return {}
	var trial := Validator.parse(JSON.stringify(data.config))
	if trial.is_empty() or not trial.enabled:
		return {}
	var textures := {}
	var cache := _cache()
	var keep := {}
	for asset in trial.assets.values():
		keep[asset.id] = true
	for key in trial.assets:
		var item: Dictionary = trial.assets[key]
		var image: Image = cache.read(item)
		if not image:
			var bytes := await _fetch_bytes("/" + item.path + path, token, int(item.bytes))
			if epoch != _epoch or GuestIdentity.uid != account_uid:
				return {}
			image = Validator.Assets.decode(item, bytes)
			if not image:
				return {}
			if cache.write(item, bytes, keep) != OK:
				push_warning("Trial image cache write failed")
		textures[key] = ImageTexture.create_from_image(image)
	if data.get("variant", "") not in ["", "A", "B"]:
		return {}
	if not data.get("variant", "").is_empty():
		trial.variant = data.variant
	trial.textures = textures
	return trial

func _fetch_bytes(path: String, token: String, limit: int) -> PackedByteArray:
	_request.body_size_limit = limit
	if _request.request(URL + path, ["Authorization: Bearer " + token]) != OK:
		push_warning("UI trial request could not start")
		return PackedByteArray()
	var result: Array = await _request.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		if result[1] != 204:
			push_warning("UI trial unavailable (HTTP %d)" % result[1])
		return PackedByteArray()
	return result[3]
