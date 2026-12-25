extends Node

const Connection = preload("res://scripts/online_connection.gd")
const MatchState = preload("res://scripts/online_match.gd")
const OPTIONS := {"deck": 36, "speed": "normal", "players": 2, "mode": "podkidnoy",
	"throw": "all", "entry": 0}
var clients := [Connection.new(), Connection.new()]
var views := [MatchState.new(), MatchState.new()]
var faces := [{},{}]
var snapshots := [0, 0]

func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	for i in 2:
		add_child(clients[i])
		clients[i].portrait_received.connect(func(view: Dictionary): faces[i] = view)
		clients[i].snapshot_received.connect(func(view: Dictionary):
			snapshots[i] += 1
			views[i].apply_snapshot(view))
	if not _timing_checks():
		_fail("command or heartbeat timeout")
		return
	print("PAQON: heartbeat, stale snapshot and command timeout checks passed")
	if OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		_play.call_deferred()
	else:
		get_tree().quit()

func _timing_checks() -> bool:
	var clock := preload("res://scripts/online_timing.gd").new()
	clock.track(10, 7)
	if clock.acknowledge(20, 7) or clock.expired(2509) or not clock.expired(2510):
		return false
	if not clock.acknowledge(90, 8) or clock.last_move_ms != 80 or clock.expired(3000):
		return false
	clock.ping_sent = 150
	clock.accept_pong(200, "wrong")
	if not clock.expired(4150):
		return false
	clock.accept_pong(220, "150")
	if clock.rtt_ms != 70 or not clock.ping_due(3220):
		return false
	clock.reset()
	return not clock.expired(9000) and not clock.ping_due(9000)

func _play() -> void:
	get_tree().create_timer(12.0).timeout.connect(_fail.bind("loopback timeout"))
	for i in 2:
		OS.set_environment("PAQON_TEST_BEARER", ["one", "two"][i])
		clients[i].start("public", OPTIONS)
	while snapshots.min() == 0 or clients[0].timing.next_ping == 0 or clients[0].timing.ping_sent >= 0:
		await get_tree().process_frame
	if faces[0].get("avatar") != 3 or faces[1].get("avatar") != -1 or not faces[1].has("photo"):
		_fail("peer portraits not exchanged")
		return
	for i in 2:
		if faces[i].seat != views[1-i].seat or not preload("res://scripts/player_portrait.gd").remote(faces[i]):
			_fail("wrong seat photo")
			return
	print("PAQON: avatar and custom JPEG exchanged")
	for view in views:
		for player in view.seats:
			if not str(player.get("nickname", "")).begins_with("Paqon_"):
				_fail("missing public nickname")
				return
	var id: String = views[0].match_id
	var seat := 0 if views[0].seat == views[0].active_seat else 1
	var revision: int = views[seat].revision
	if views[seat].legal.is_empty() or not clients[seat].send_command(views[seat], "play", views[seat].legal[0]):
		_fail("could not send attack")
		return
	while views[0].revision == revision or views[1].revision == revision:
		await get_tree().process_frame
	if clients[seat].pending or views[0].center != views[1].center:
		_fail("inconsistent attack")
		return
	print("PAQON: two clients, RTT=", clients[0].timing.rtt_ms, "ms move=", clients[seat].timing.last_move_ms, "ms")
	var before: int = snapshots[1]
	clients[1].socket.close()
	while snapshots[1] == before:
		await get_tree().process_frame
	if views[1].match_id != id or views[1].revision != views[0].revision:
		_fail("reconnect changed match")
		return
	# A missing move response must also trigger a resume, without replay.
	before = snapshots[1]
	clients[1].pending = true
	clients[1].timing.track(Time.get_ticks_msec(), views[1].revision)
	clients[1].timing.command_until = Time.get_ticks_msec()
	while snapshots[1] == before:
		await get_tree().process_frame
	if clients[1].pending or views[1].match_id != id or views[1].revision != revision + 1:
		_fail("command timeout changed game state")
		return
	print("PAQON: restored the same match and revision")
	for client in clients:
		client.stop()
	get_tree().quit()

func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)
