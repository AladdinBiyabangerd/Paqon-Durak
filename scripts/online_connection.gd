extends Node

signal portrait_received(view: Dictionary)
signal snapshot_received(view: Dictionary)
signal status_changed(status: String)
signal chat_received(view: Dictionary)
signal move_rejected
signal rematch_received(view: Dictionary)
signal tournament_received(view: Dictionary)
signal lobby_received(view: Dictionary)
signal request_failed(code: String)
signal economy_received(view: Dictionary)
signal economy_failed(key: String)

const ENDPOINT := "wss://appsbackend.up.railway.app/v1/apps/pagon/game/ws"
const HTTP_ACTIONS := ["profile", "catalog", "bonus", "tables", "inbox", "community", "portrait", "identity", "verify"]
const RETRY_DELAYS := [100, 350, 750, 1_500]
const RESUME_TIMEOUT := 2200
const CONNECT_TIMEOUT := 7_000

var _validators := {}
var _responses := {}

func clear_validators() -> void:
	_validators.clear()
	_responses.clear()

var _economy_http := HTTPRequest.new()

var thumbnail := ""
var timing := preload("res://scripts/online_timing.gd").new()
const PACKET_BUDGET_US := 2000
var packets_left := 0
var batch_received_ms := 0
var transitions: Array[Dictionary] = []
var socket := WebSocketPeer.new():
	set(value):
		packets_left = 0
		transitions.clear()
		socket = value
var active := false
var pending := false
var _first_snapshot := true
var _fresh := false
var _resume_id := ""
var _socket_started := false
var _waiting_for_identity := false
var _options := {}
var _kind := ""
var _attempts := 0
var _next_attempt := 0
var _connect_until := 0
var _next_command := 0
var _move_id := ""
var _resume_due := false

func _ready() -> void:
	add_child(_economy_http)
	_economy_http.timeout = CONNECT_TIMEOUT / 1000.0
	_economy_http.request_completed.connect(_on_economy_result)
	GuestIdentity.ready_for_online_play.connect(_on_identity_ready)
	GuestIdentity.unavailable.connect(_on_identity_unavailable)
	GuestIdentity.id_token_result.connect(_on_id_token)

func start(kind: String, options: Dictionary, temporary_photo := "") -> void:
	stop()
	thumbnail = temporary_photo
	active = true
	_options = options.duplicate()
	_kind = kind
	if options.get("resume_only", false):
		_resume_id = str(options.get("tournament_id" if kind == "tournament" else "match_id", ""))
	_fresh = true
	_attempts = 0
	_connect_until = Time.get_ticks_msec() + CONNECT_TIMEOUT
	status_changed.emit("ONLINE_CONNECTING")
	_request_token()

func stop() -> void:
	_resume_due = false
	thumbnail = ""
	timing.reset()
	_options = {}
	_resume_id = ""
	_economy_http.cancel_request()
	active = false
	pending = false
	_waiting_for_identity = false
	_next_attempt = 0
	_connect_until = 0
	socket.close()
	socket = WebSocketPeer.new()
	_socket_started = false

func send_command(view: RefCounted, action: String, card := "", target := "") -> bool:
	if not active or pending or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	_next_command += 1
	var command := {
		"match_id": view.match_id, "revision": view.revision,
		"command_id": "%d-%d" % [Time.get_ticks_usec(), _next_command],
		"action": action, "card": card
	}
	if not target.is_empty():
		command.target = target
	var sent := socket.send_text(JSON.stringify(command))
	pending = sent == OK
	if pending:
		_move_id = command.command_id
		timing.track(Time.get_ticks_msec(), view.revision)
	else:
		_retry()
	return pending

func send_chat(match_id: String, reaction: String) -> bool:
	if not active or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	return socket.send_text(JSON.stringify({
		"action": "chat", "match_id": match_id, "reaction": reaction
	})) == OK

func confirm_replay(id: String) -> bool:
	if not active or pending or id.is_empty() or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	if socket.send_text(JSON.stringify({"action": "replay", "match_id": id})) != OK:
		_retry()
		return false
	pending = true
	timing.track(Time.get_ticks_msec())
	return true

func cup_command(event: Dictionary, action: String, slots: Array) -> void:
	if _kind != "tournament" or not active or pending:
		return
	var command := {"action":action, "slots":slots, "slot":int(event.slot), "revision":int(event.revision)}
	if action in ["cup_now_accept", "cup_now_cancel"]:
		command.target = str(event.get("invite_id",""))
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN or socket.send_text(JSON.stringify(command)) != OK:
		_retry()
		return
	pending = true
	timing.track(Time.get_ticks_msec())

func cancel_queue() -> void:
	if _kind != "tournament" or not active or pending:
		return
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN or socket.send_text(JSON.stringify({"action": "cancel_queue"})) != OK:
		_retry()
		return
	pending = true
	timing.track(Time.get_ticks_msec())

func _process(_delta: float) -> void:
	if not active:
		return
	var now := Time.get_ticks_msec()
	if _next_attempt != 0 and now >= _next_attempt:
		_next_attempt = 0
		_connect_until = now + (CONNECT_TIMEOUT if _resume_id.is_empty() else RESUME_TIMEOUT)
		_request_token()
	if _kind in HTTP_ACTIONS:
		if _connect_until != 0 and now >= _connect_until:
			_fail_economy("ECONOMY_UNAVAILABLE")
		return
	if not _socket_started and _connect_until == 0:
		return
	socket.poll()
	if not _drain_packets():
		return
	now = Time.get_ticks_msec()
	match socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if active and _socket_started:
				if _resume_due and not pending and socket.get_available_packet_count() == 0:
					_retry()
				else:
					_poll_health(now)
		WebSocketPeer.STATE_CLOSED:
			if _socket_started:
				_retry()
	if _connect_until != 0 and now >= _connect_until:
		_retry()

func _drain_packets() -> bool:
	# Freeze the poll boundary. A later poll must not extend this batch indefinitely.
	var peer := socket
	var deadline := Time.get_ticks_usec() + PACKET_BUDGET_US
	if packets_left == 0:
		batch_received_ms = Time.get_ticks_msec()
		packets_left = peer.get_available_packet_count()
	while packets_left > 0:
		var value: Variant = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		packets_left -= 1
		if value is Dictionary:
			# Once a state transition starts, defer the entire FIFO suffix as one commit.
			if not transitions.is_empty() or value.get("type", "") in [
				"snapshot", "lobby", "waiting", "saving", "rematch", "tournament", "error"]:
				transitions.append(value)
			else:
				_handle_message(value)
				if not active or socket != peer:
					return false
		if packets_left > 0 and Time.get_ticks_usec() >= deadline:
			return false
	# Synchronous signals must never expose a partial transition group to rendering.
	if not transitions.is_empty():
		var batch := transitions
		transitions = []
		for message in batch:
			if message.get("type") == "snapshot" and message.has("remaining_ms"):
				var delay := Time.get_ticks_msec() - batch_received_ms
				message.remaining_ms = maxi(0, int(message.remaining_ms) - delay)
			_handle_message(message)
			if not active or socket != peer:
				return false
	return true

func resume_clock() -> void:
	# Use the existing resume handshake for an authoritative deadline. Never replay an action.
	if not active or _resume_id.is_empty() or not _socket_started or _next_attempt != 0:
		return
	_resume_due = true

func _poll_health(now: int) -> void:
	if timing.expired(now):
		_retry()
	elif timing.ping_due(now):
		timing.ping_sent = now
		if socket.send_text(JSON.stringify({"action": "ping", "command_id": str(now)})) != OK:
			_retry()

func _handle_message(value: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var kind: String = value.get("type", "")
	if kind in ["snapshot", "lobby", "waiting", "saving", "rematch", "tournament"]:
		_connect_until = 0
		_fresh = false
		_attempts = 0
	match kind:
		"heartbeat":
			timing.next_ping = maxi(1, now)
		"pong":
			timing.accept_pong(now, str(value.get("code", "")))
		"portrait":
			portrait_received.emit(value)
		"chat":
			chat_received.emit(value)
		"tournament":
			# A count broadcast is not a cancellation acknowledgement.
			if value.state == "queue" and pending and _options.get("cancel_queue", false):
				return
			value.received = now
			_resume_id = str(value.tournament_id)
			if value.state == "playing" or (value.state == "schedule" and value.window.joined[int(value.seat)]):
				GuestIdentity.clear_table_notice(_resume_id)
			timing.clear_command()
			pending = false
			tournament_received.emit(value)
		"snapshot":
			if _kind != "tournament":
				_resume_id = str(value.get("match_id", ""))
				if _first_snapshot:
					GuestIdentity.clear_table_notice(_resume_id)
					_first_snapshot = false
			# Another seat may have responded to the same decision window.
			# Keep the outgoing move pending until our private acknowledgement.
			if not pending or timing.command_revision < 0 or value.get("response_to", _move_id) == _move_id:
				pending = not timing.acknowledge(now, int(value.revision))
			snapshot_received.emit(value)
		"rematch":
			_resume_id = str(value.match_id)
			timing.clear_command()
			pending = false
			rematch_received.emit(value)
		"lobby":
			_resume_id = str(value.get("match_id", ""))
			timing.clear_command()
			pending = false
			lobby_received.emit(value)
		"waiting":
			status_changed.emit("ONLINE_WAITING")
		"saving":
			timing.clear_command()
			pending = true
			status_changed.emit("ONLINE_SAVING")
		"error":
			timing.clear_command()
			pending = false
			if value.get("code") == "busy":
				_retry()
			elif value.get("code") == "invalid_move" or value.get("code") == "invalid_command":
				move_rejected.emit()
			else:
				var code := str(value.get("code", "room_unavailable"))
				if code != "entry_unavailable" or _kind in ["public", "public_create", "public_join", "tournament"]:
					stop()
				request_failed.emit(code)

func _request_token() -> void:
	var local_token := OS.get_environment("PAQON_TEST_BEARER")
	var local_url := OS.get_environment("PAQON_BACKEND_WS")
	if OS.is_debug_build() and (local_url.begins_with("ws://127.0.0.1:") or local_url.begins_with("ws://localhost:")):
		_open(local_url, local_token)
		return
	_waiting_for_identity = true
	if GuestIdentity.offline() and _fresh:
		_on_identity_unavailable("offline")
	elif not GuestIdentity.uid.is_empty():
		GuestIdentity.request_id_token()
	elif Engine.has_singleton("PaqonGuestIdentity"):
		GuestIdentity.ensure_identity()
	else:
		_on_identity_unavailable("firebase_unavailable")

func _on_identity_ready(_uid: String, _nickname: String) -> void:
	if active and _waiting_for_identity:
		GuestIdentity.request_id_token()

func _on_identity_unavailable(error: String) -> void:
	if active and _waiting_for_identity:
		var message := "ONLINE_AUTH_FAILED" if GuestIdentity.android_available() else "ONLINE_SIGN_IN"
		if error == "offline" or GuestIdentity.offline():
			message = "ONLINE_OFFLINE"
		elif error == "nickname_unavailable":
			message = "ONLINE_PROFILE_FAILED"
		if not _fresh and _kind not in HTTP_ACTIONS:
			_retry()
			return
		if _kind in HTTP_ACTIONS:
			_fail_economy(message)
		else:
			stop()
			status_changed.emit(message)

func _on_id_token(token: String) -> void:
	if not active or not _waiting_for_identity:
		return
	_waiting_for_identity = false
	if token.is_empty() and _kind in HTTP_ACTIONS:
		_fail_economy("ONLINE_OFFLINE" if GuestIdentity.offline() else "ONLINE_AUTH_FAILED")
	elif token.is_empty():
		_retry()
	else:
		_open(str(ProjectSettings.get_setting("paqon/backend_ws", ENDPOINT)), token)

func _open(endpoint: String, token: String) -> void:
	_first_snapshot = true
	if _kind in HTTP_ACTIONS:
		_connect_until = 0
		var base := endpoint.replace("wss://", "https://").replace("ws://", "http://").get_base_dir()
		var method := HTTPClient.METHOD_POST if _kind in ["bonus", "community", "portrait", "verify"] else HTTPClient.METHOD_GET
		var url := base + "/" + _kind
		if _kind == "tables":
			url += "?autofill=1&paged=1"
		elif _kind in ["profile", "bonus"]:
			url += "?compact=1"
		elif _kind == "community" and _options.get("action") in ["list", "search", "invite", "accept", "request", "remove"]:
			url += "?paged=1"
		if _options.has("after"):
			url += "&after=" + str(_options.get("after")).uri_encode()
			_options.erase("after")
		if _kind in ["identity", "verify"]:
			url = base.get_base_dir() + ("/billing/identity" if _kind == "identity" else "/billing/google/verify")
		var payload := JSON.stringify(_options) if _kind in ["verify", "community", "portrait"] else ""
		var headers := PackedStringArray(["Authorization: Bearer " + token, "Content-Type: application/json"])
		if _kind in ["catalog", "tables", "inbox"]:
			_options.cache_key = url
			if _validators.has(url):
				headers.append("If-None-Match: " + _validators[url])
		if _economy_http.request(url, headers, method, payload) != OK:
			_fail_economy("ECONOMY_UNAVAILABLE")
		return
	socket = WebSocketPeer.new()
	socket.handshake_headers = PackedStringArray(["Authorization: Bearer " + token])
	# A bracket can carry up to 64 base64 portraits of up to 32 KiB each.
	socket.inbound_buffer_size = (3072 if _kind == "tournament" else 256) * 1024
	if not thumbnail.is_empty():
		var headers := socket.handshake_headers
		headers.append("X-Paqon-Thumbnail: " + thumbnail)
		socket.handshake_headers = headers
	var query := "?confirm=1&portraits=1&heartbeat=1&rematch=1&deck=%d&speed=%s" % [_options.deck, _options.speed]
	if _options.deck != 52 or _kind != "public":
		query += "&room=%s&players=%d&mode=%s&throw=%s&entry=%d&code=%s" % [
			_kind, _options.players, _options.mode, _options.throw, _options.entry, str(_options.get("code", "")).uri_encode()]
	if _kind == "tournament":
		query += "&schedule=1&cup_now=1"
	if _options.get("quick", false):
		query += "&quick=1"
	query += "&nickname=" + GuestIdentity.nickname.uri_encode()
	if _fresh and not _options.get("resume_only", false):
		query += "&new=1"
	elif not _resume_id.is_empty():
		query += "&resume=" + _resume_id.uri_encode()
	# Older servers auto-deal on join. Never fall back to that protocol for a paid seat.
	if _kind not in ["watch", "tournament"]:
		endpoint += "/ready"
		query += "&autofill=1"
	if socket.connect_to_url(endpoint + query) != OK:
		_retry()
	else:
		_socket_started = true

func _retry() -> void:
	_resume_due = false
	timing.reset()
	_socket_started = false
	socket.close()
	socket = WebSocketPeer.new()
	pending = false
	_waiting_for_identity = false
	_connect_until = 0
	if _attempts >= RETRY_DELAYS.size():
		stop()
		status_changed.emit("ONLINE_UNAVAILABLE")
		return
	_next_attempt = Time.get_ticks_msec() + RETRY_DELAYS[_attempts]
	_attempts += 1
	status_changed.emit("ONLINE_RECONNECTING")


func _on_economy_result(result: int, status: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if _kind == "inbox" and status in [404, 405]:
		start("community", {"action":"inbox"})
		return
	var key := str(_options.get("cache_key", ""))
	if result == HTTPRequest.RESULT_SUCCESS and status == 304 and _responses.has(key):
		if _kind == "inbox":
			_receive_http({"unchanged":true})
			return
		var cached: Dictionary = _responses[key].duplicate(true)
		if _kind == "tables":
			cached.unchanged = true
		_receive_http(cached)
		return
	if result != HTTPRequest.RESULT_SUCCESS or status != 200:
		_fail_economy("ONLINE_OFFLINE" if GuestIdentity.offline() else "ECONOMY_UNAVAILABLE")
		return
	var value: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not value is Dictionary:
		_fail_economy("ECONOMY_UNAVAILABLE")
		return
	if not key.is_empty():
		_validators.erase(key)
		_responses.erase(key)
		for header in headers:
			if header.to_lower().begins_with("etag:") and not value.has("next") and not key.contains("&after="):
				_validators[key] = header.substr(5).strip_edges()
				_responses[key] = value.duplicate(true)
	_receive_http(value)

func _receive_http(value: Dictionary) -> void:
	stop()
	economy_received.emit(value)

func _fail_economy(key: String) -> void:
	stop()
	economy_failed.emit(key)
