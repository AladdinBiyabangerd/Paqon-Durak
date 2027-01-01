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
signal account_status(key: String)
signal signed_out
signal notice_available
var changing := false
var _ending_uid := ""
var _outcome := ""
var _delete_request: HTTPRequest


func _ready() -> void:
	if Engine.has_singleton("PaqonGuestIdentity"):
		_android = Engine.get_singleton("PaqonGuestIdentity")
		_delete_request = HTTPRequest.new()
		add_child(_delete_request)
		_delete_request.timeout = 20
		_delete_request.max_redirects = 0
		_delete_request.request_completed.connect(_delete_response)
		if _android.has_signal("notice_available"):
			_android.notice_available.connect(func(): notice_available.emit(), CONNECT_DEFERRED)
		_android.deletion_token.connect(_delete_token)
		_android.session_ended.connect(_session_ended)
		_android.guest_identity_result.connect(_on_identity_result)
		_android.profile_photo.connect(func(photo: String): photo_selected.emit(photo))
		_android.id_token_result.connect(func(token: String): id_token_result.emit(token))
		_android.google_sign_in_status.connect(func(status: String): google_sign_in_status.emit(status))
		ensure_identity()

func android_available() -> bool:
	return is_instance_valid(_android)

func offline() -> bool:
	return android_available() and _android.has_method("isOffline") and _android.isOffline()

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
	if _android and _android.has_method("enableInvites"):
		sync_notice_language()
		_android.enableInvites()
	ready_for_online_play.emit(uid, nickname)

func pick_photo() -> void:
	if _android:
		_android.pickProfilePhoto()

func google_photo() -> String:
	return _android.googlePhotoUrl() if _android and provider == "google" else ""

func change_account(delete: bool) -> void:
	if changing or not _android or uid.is_empty():
		account_status.emit("SET_FAILED")
		return
	changing = true
	_ending_uid = uid
	_outcome = ""
	account_status.emit("MEMBER_WAIT")
	if delete:
		_android.prepareDeletion()
	else:
		_android.leaveAccount()

func _delete_token(token: String) -> void:
	if not changing or uid != _ending_uid or token.is_empty() or token == "cancel":
		_finish_change("" if token == "cancel" else "SET_FAILED")
		return
	var endpoint := "https://appsbackend.up.railway.app/v1/apps/pagon/account"
	if _delete_request.request(endpoint, ["Authorization: Bearer " + token], HTTPClient.METHOD_DELETE) != OK:
		_finish_change("SET_FAILED")

func _delete_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or not data is Dictionary or uid != _ending_uid:
		_finish_change("SET_FAILED")
		return
	if code == 202 and data.get("status") == "pending":
		_outcome = "SET_PENDING"
	elif code == 200 and data.get("status") == "deleted":
		_outcome = "SET_DELETED"
	else:
		_finish_change("SET_ROOM" if code == 409 else "SET_FAILED")
		return
	_android.leaveAccount()

func _session_ended(success: bool) -> void:
	if success:
		uid = ""
		nickname = ""
		provider = ""
		signed_out.emit()
	_finish_change(_outcome if success else "SET_FAILED")

func _finish_change(key: String) -> void:
	changing = false
	_ending_uid = ""
	account_status.emit(key)

func app_version() -> String:
	if _android:
		return _android.appVersion()
	var version := str(ProjectSettings.get_setting("application/config/version",""))
	return "1.0" if version.is_empty() else version

func refresh_device_token() -> void:
	if _android and _android.has_method("refreshDeviceToken"):
		_android.refreshDeviceToken()

func invite_token() -> String:
	return _android.deviceToken() if _android and _android.has_method("deviceToken") else ""

func consume_invite() -> String:
	return _android.consumeInvite() if _android and _android.has_method("consumeInvite") else ""

func sync_notice_language() -> void:
	if _android and _android.has_method("notificationLanguage"):
		_android.notificationLanguage(TranslationServer.get_locale().get_slice("_", 0))

func consume_notice() -> String:
	if _android and _android.has_method("consumeNotice") and not uid.is_empty():
		return _android.consumeNotice(uid)
	return ""

func acknowledge_notice(event: String) -> void:
	if _android and _android.has_method("acknowledgeNotice") and not uid.is_empty():
		_android.acknowledgeNotice(uid, event)

func clear_table_notice(target: String) -> void:
	if _android and _android.has_method("joinedTable") and not target.is_empty():
		_android.joinedTable(target)

func notice_zone() -> String:
	return _android.noticeZone() if _android and _android.has_method("noticeZone") else ""

func installed_code() -> int:
	if Engine.has_singleton("PaqonUpdate"):
		return Engine.get_singleton("PaqonUpdate").installedCode()
	return 0
