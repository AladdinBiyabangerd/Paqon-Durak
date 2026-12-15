extends Node

signal ready_for_online_play(uid: String, nickname: String)
signal unavailable(error_code: String)

var uid := ""
var nickname := ""
var _android: Object

func _ready() -> void:
	if Engine.has_singleton("PaqonGuestIdentity"):
		_android = Engine.get_singleton("PaqonGuestIdentity")
		_android.guest_identity_result.connect(_on_identity_result)
		ensure_identity()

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
