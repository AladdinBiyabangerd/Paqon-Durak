extends Node

const URL := "https://appsbackend.up.railway.app/v1/apps/pagon/ui/metrics"
const LIMIT := 32
var version := 0
var account_uid := ""
var pending: Array[Dictionary] = []
var scope := {}
var quick_at := -1
var signup := false
var _body := ""
var _request: HTTPRequest
var _attempts := 0
var _next := 0

func start(code: int) -> void:
	version = code
	GuestIdentity.signed_out.connect(clear)
	GuestIdentity.ready_for_online_play.connect(_identity)
	GuestIdentity.id_token_result.connect(_send)
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(_flush)
	timer.start(20)

func _identity(uid: String, _nickname: String) -> void:
	if account_uid != uid:
		clear()

func clear() -> void:
	account_uid = ""
	scope = {}
	quick_at = -1
	signup = false
	pending.clear()
	_body = ""
	_next = 0
	_attempts = 0
	if _request:
		_request.queue_free()
		_request = null

func _ready_account() -> bool:
	if account_uid != GuestIdentity.uid:
		clear()
	if version <= 0 or GuestIdentity.uid.is_empty() or GuestIdentity.changing:
		return false
	account_uid = GuestIdentity.uid
	return true

func home(config: Dictionary) -> void:
	if not _ready_account():
		return
	scope = {}
	if config.get("variant") in ["A", "B"]:
		scope = {"experiment":int(config.revision), "variant":config.variant}
	record("home")

func record(kind: String, campaign := 0, ms := 0) -> void:
	if not _ready_account() or pending.size() >= LIMIT * 2:
		return
	if kind in ["impression", "click"] and campaign <= 0:
		return
	var event := scope.duplicate()
	event.kind = kind
	event.ms = ms
	event.campaign = campaign
	pending.append(event)

func begin(options: Dictionary, tournament: bool) -> void:
	if not _ready_account():
		return
	if options.get("quick", false):
		quick_at = Time.get_ticks_msec()
	signup = tournament and not options.get("resume_only", false) and not options.get("cancel_queue", false)

func started() -> void:
	if not _ready_account() or quick_at < 0:
		return
	var ms := Time.get_ticks_msec() - quick_at
	quick_at = -1
	if ms <= 600000:
		record("start", 0, ms)

func registered() -> void:
	if _ready_account() and signup:
		signup = false
		record("tournament")

func _can_send() -> bool:
	return not _request and (not pending.is_empty() or not _body.is_empty()) \
		and Time.get_ticks_msec() >= _next and _ready_account() and not GuestIdentity.offline() and account_uid != ""

func _flush() -> void:
	if _can_send():
		GuestIdentity.request_id_token()

func _pack() -> void:
	if not _body.is_empty() or pending.is_empty():
		return
	var batch := Crypto.new().generate_random_bytes(16).hex_encode()
	var events := pending.slice(0, LIMIT)
	pending = pending.slice(events.size())
	_body = JSON.stringify({"uid":account_uid, "version":version, "batch":batch, "events":events})

func _send(token: String) -> void:
	if token.is_empty() or not _can_send():
		return
	_pack()
	if _body.is_empty():
		return
	_attempts += 1
	_next = Time.get_ticks_msec() + 20000 * _attempts
	_request = HTTPRequest.new()
	add_child(_request)
	_request.timeout = 8.0
	_request.max_redirects = 0
	_request.body_size_limit = 1024
	_request.request_completed.connect(_done)
	var headers := ["Authorization: Bearer " + token, "Content-Type: application/json"]
	if _request.request(URL, headers, HTTPClient.METHOD_POST, _body) != OK:
		_done(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())

func _done(_result: int, status: int, _headers: PackedStringArray, _bytes: PackedByteArray) -> void:
	_request.queue_free()
	_request = null
	if status == 204 or _attempts >= 3 or (status >= 400 and status < 500 and status not in [401, 429]):
		if status != 204:
			push_warning("UI metrics unavailable (HTTP %d)" % status)
		_body = ""
		_attempts = 0
