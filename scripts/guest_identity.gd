extends Node

signal ready_for_online_play(uid: String, nickname: String)
signal unavailable(error_code: String)
signal id_token_result(token: String)

var uid := ""
var nickname := ""
var _android: Object

func _ready() -> void:
	if Engine.has_singleton("PaqonGuestIdentity"):
		_android = Engine.get_singleton("PaqonGuestIdentity")
		_android.guest_identity_result.connect(_on_identity_result)
		_android.id_token_result.connect(func(token: String): id_token_result.emit(token))
		ensure_identity()

func request_id_token() -> void:
	if _android and not uid.is_empty():
		_android.requestIdToken()
	else:
		id_token_result.emit("")

func ensure_identity() -> void:
	if _android:
		_android.ensureGuestIdentity()

func _on_identity_result(account_uid: String, account_name: String, error_code: String) -> void:
	if not error_code.is_empty():
		unavailable.emit(error_code)
		return
	uid = account_uid
	nickname = account_name
	ready_for_online_play.emit(uid, nickname)
