extends Node

const Connection = preload("res://scripts/online_connection.gd")
const MatchState = preload("res://scripts/online_match.gd")
const OPTIONS := {"deck": 36, "speed": "normal", "players": 2, "mode": "podkidnoy",
	"throw": "all", "entry": 0}
var clients := [Connection.new(), Connection.new()]
var views := [MatchState.new(), MatchState.new()]
var faces := [{},{}]
var rematches := [{}, {}]
var snapshots := [0, 0]

class CatalogProbe extends Connection:
	var calls := 0

	func _request_token() -> void:
		calls += 1

class LobbyProbe extends "res://scripts/lobby_connection.gd":
	var calls: Array[String] = []

	func _request_token() -> void:
		calls.append(_kind)

func _cache_checks() -> bool:
	var probe := LobbyProbe.new()
	var catalog := CatalogProbe.new()
	probe.catalog_api = catalog
	add_child(probe)
	probe.request("cached", false)
	probe.request("cached", true)
	probe._receive_http({"balance": 100, "shop": {"owned":[]}})
	probe.request("cached", true)
	var replies := []
	probe.economy_received.connect(func(view): replies.append(view))
	probe.request("cached", false)
	if not catalog.active or replies.size() != 1 or replies[0].balance != 100:
		return false
	catalog._receive_http({"shop":{"items":{}}, "products":{}})
	if replies.size() != 1:
		return false
	probe.request("cached", true)
	probe._profile_at -= probe.TTL_MS
	probe.request("cached", false)
	probe._receive_http({"balance": 100, "shop":{"owned":[]}})
	probe.request("cached", true)
	if not replies.back().has("products") or catalog.calls != 1:
		return false
	probe.invalidate()
	probe.request("cached", false)
	probe.queue_free()
	return probe.calls == ["profile", "profile", "profile"]

func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	if not _cache_checks():
		_fail("lobby request coalescing and expiry")
		return
	for i in 2:
		add_child(clients[i])
		clients[i].portrait_received.connect(func(view: Dictionary): faces[i] = view)
		clients[i].rematch_received.connect(func(view: Dictionary): rematches[i] = view)
		clients[i].snapshot_received.connect(func(view: Dictionary):
			snapshots[i] += 1
			views[i].apply_snapshot(view))
	if not _queue_checks() or not _target_checks():
		_fail("concurrent card queue")
		return
	if not _timing_checks():
		_fail("command or heartbeat timeout")
		return
	print("PAQON: heartbeat, stale snapshot and command timeout checks passed")
	if OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		if OS.get_environment("PAQON_TEST_AUTOFILL") == "1":
			_auto_tables.call_deferred()
		else:
			_play.call_deferred()
	else:
		get_tree().quit()

func _queue_checks() -> bool:
	var game := MatchState.new()
	game.hand.assign(["6♥", "6♣", "6♦", "K♣"])
	game.phase = MatchState.Phase.ATTACK
	game.legal.assign(game.hand)
	for card in ["6♥","6♣","6♦"]:
		if not game.queue_card(card, false, Vector2.ZERO):
			return false
	if game.queue_card("6♥", false, Vector2.ZERO) or game.queue_card("K♣", false, Vector2.ZERO):
		return false
	game.hand.erase("6♥")
	game.phase = MatchState.Phase.RIVAL
	game.legal.assign(["6♣", "6♦"])
	game._refresh_moves()
	if game.moves.size() != 2 or game.moves[0].card != "6♣":
		return false
	game.legal.clear()
	game._refresh_moves()
	return game.moves.is_empty()

func _target_checks() -> bool:
	var game := MatchState.new()
	game.phase = MatchState.Phase.DEFEND
	game.hand.assign(["7♣", "8♠"])
	game.center.assign(["6♥", "", "6♣"])
	game.covers = {"7♣": ["6♣"], "8♠": ["6♥", "6♣"]}
	if not game.can_play("7♣") or game.queue_card("7♣", false, Vector2.ZERO, "6♥"):
		return false
	if not game.queue_card("7♣", false, Vector2.ZERO, "6♣") or game.queue_card("8♠", false, Vector2.ZERO, "6♣"):
		return false
	game._refresh_moves()
	if game.moves.size() != 1 or game.moves[0].target != "6♣":
		return false
	game.covers.clear()
	game._refresh_moves()
	return game.moves.is_empty()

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
		clients[i].lobby_received.connect(func(view: Dictionary):
			if false in view.occupied:
				if view.confirm_ms != 0:
					_fail("timer before full table")
				return
			if view.ready[view.seat] or clients[i].has_meta("confirmed"):
				return
			if view.confirm_ms <= 0 or view.confirm_ms > 10000 or not clients[i].confirm_replay(view.match_id):
				_fail("initial seat confirmation")
			clients[i].set_meta("confirmed", true))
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
	var opening := ""
	var follow := ""
	for card in views[seat].legal:
		opening = card
		for other in views[seat].legal:
			if other != card and other.left(-1) == card.left(-1):
				follow = other
				break
		if not follow.is_empty():
			break
	if opening.is_empty() or not clients[seat].send_command(views[seat], "play", opening):
		_fail("could not send attack")
		return
	while views[0].revision == revision or views[1].revision == revision:
		await get_tree().process_frame
	if clients[seat].pending or views[0].center != views[1].center:
		_fail("inconsistent attack")
		return
	print("PAQON: two clients, RTT=", clients[0].timing.rtt_ms, "ms move=", clients[seat].timing.last_move_ms, "ms")
	if not follow.is_empty():
		if not views[seat].can_play(follow) or not clients[seat].send_command(views[seat], "play", follow):
			_fail("throw while the defender is active")
			return
		revision += 1
		while views[0].revision == revision or views[1].revision == revision:
			await get_tree().process_frame
		for view in views:
			if view.center != [opening, "", follow] or view.active_seat != views[1 - seat].seat:
				_fail("additional throw changed the defender")
				return
		print("PAQON: both clients saw the extra attack before cover")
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
	var seats := [views[0].seat, views[1].seat]
	if not clients[0].send_command(views[0], "leave"):
		_fail("finish first game")
		return
	while rematches[0].is_empty() or rematches[1].is_empty():
		await get_tree().process_frame
	var next_id: String = rematches[0].match_id
	if next_id == id or rematches[1].match_id != next_id or not clients[0].confirm_replay(next_id):
		_fail("missing next game ID")
		return
	while rematches[1].seats[seats[0]].role != "ready":
		await get_tree().process_frame
	if views[0].match_id != id or rematches[1].seats[seats[1]].role != "waiting":
		_fail("started before everyone was ready")
		return
	if not clients[1].confirm_replay(next_id):
		_fail("last confirmation")
		return
	while views[0].match_id != next_id or views[1].match_id != next_id:
		await get_tree().process_frame
	for i in 2:
		if clients[i].pending or views[i].seat != seats[i] or views[i].revision != 1 or views[i].hand.size() != 6:
			_fail("replay changed seats or missed opening")
			return
	print("PAQON: rematch preserved seats and dealt fresh hands")
	for client in clients:
		client.stop()
	get_tree().quit()

func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)

func _auto_tables() -> void:
	get_tree().create_timer(18.0).timeout.connect(_fail.bind("automatic table timeout"))
	var client = clients[0]
	OS.set_environment("PAQON_TEST_BEARER", "one")
	client.start("tables", {})
	var directory: Dictionary = await client.economy_received
	if not directory.get("auto_fill", false) or directory.tables.size() != 9:
		_fail("automatic directory")
		return
	var paid: Array = directory.tables.filter(func(t): return t.options.entry > 0)
	if paid.is_empty():
		_fail("missing paid tables")
		return
	var options: Dictionary = paid[0].options.duplicate()
	options.code = paid[0].id
	client.start("public_join", options)
	var lobby: Dictionary = await client.lobby_received
	while false in lobby.occupied:
		if lobby.confirm_ms != 0:
			_fail("timer before bot fill")
			return
		lobby = await client.lobby_received
	if lobby.confirm_ms <= 0 or not lobby.get("auto_fill", false) or lobby.match_id != options.code or not client.confirm_replay(lobby.match_id):
		_fail("paid confirmation")
		return
	var names := []
	for round_index in 2:
		var view: Dictionary = await client.snapshot_received
		if view.seats.size() != options.players or view.entry != options.entry or faces[0].is_empty():
			_fail("wrong seats, portraits or entry")
			return
		for player in view.seats:
			if player.seat == view.seat:
				continue
			if not player.get("bot", false) or str(player.nickname).is_empty() or player.nickname in names:
				_fail("missing or repeated automatic nickname")
				return
			names.append(player.nickname)
		if not client.send_command(views[0], "leave"):
			_fail("leave paid table")
			return
		var next: Dictionary = await client.rematch_received
		if views[0].result != "loss" or not next.auto_fill:
			_fail("paid settlement")
			return
		while round_index == 0 and next.seats.any(func(player): return player.role == "empty"):
			next = await client.rematch_received
		if round_index == 0 and (next.confirm_ms <= 0 or not client.confirm_replay(next.match_id)):
			_fail("rematch consent")
			return
	client.stop()
	print("PAQON: automatic paid table and rematch passed")
	get_tree().quit()
