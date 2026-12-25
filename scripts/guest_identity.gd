extends Node

signal ready_for_online_play(uid: String, nickname: String)
signal unavailable(error_code: String)
signal id_token_result(token: String)
signal google_sign_in_status(status: String)
signal photo_selected(photo: String)

var uid := ""
var nickname := ""
var provider := ""
var _android: Object

func _ready() -> void:
	if Engine.has_singleton("PaqonGuestIdentity"):
		_android = Engine.get_singleton("PaqonGuestIdentity")
		_android.guest_identity_result.connect(_on_identity_result)
		_android.profile_photo.connect(func(photo: String): photo_selected.emit(photo))
		_android.id_token_result.connect(func(token: String): id_token_result.emit(token))
		_android.google_sign_in_status.connect(func(status: String): google_sign_in_status.emit(status))
		ensure_identity()

func android_available() -> bool:
	return is_instance_valid(_android)

func continue_with_google() -> void:
	if _android:
		_android.continueWithGoogle()

func resolve_google_conflict(switch_account: bool) -> void:
	if _android:
		_android.resolveGoogleConflict(switch_account)

func request_id_token() -> void:
	if _android and not uid.is_empty():
		_android.requestIdToken()
	else:
		id_token_result.emit("")

func ensure_identity() -> void:
	if _android:
		_android.ensureGuestIdentity()

func _on_identity_result(account_uid: String, account_name: String, account_provider: String, error_code: String) -> void:
	if not error_code.is_empty():
		if account_uid != uid:
			uid = ""
			nickname = ""
			provider = ""
		unavailable.emit(error_code)
		return
	uid = account_uid
	nickname = account_name
	provider = account_provider
	ready_for_online_play.emit(uid, nickname)

func pick_photo() -> void:
	if _android:
		_android.pickProfilePhoto()

func google_photo() -> String:
	return _android.googlePhotoUrl() if _android and provider == "google" else ""
