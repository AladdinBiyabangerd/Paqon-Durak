extends Node

const Game = preload("res://table.tscn")
const Connection = preload("res://scripts/online_connection.gd")
const MatchState = preload("res://scripts/online_match.gd")
var board
var ui
var peers := []
var views := []
var rounds := []
var ticket := ""
var saw_tree := false

func _ready() -> void:
	if not OS.is_debug_build() or not OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		get_tree().quit(1)
		return
	get_tree().create_timer(27).timeout.connect(_fail.bind("timeout"))
	OS.set_environment("PAQON_TEST_BEARER", "player0")
	var game := Game.instantiate()
	add_child(game)
	board = game.board
	ui = board.lobby
	await get_tree().process_frame
	while ui._diamond_balance != 64:
		await get_tree().process_frame
	ui._show_page("design", "chips")
	while ui._loading:
		await get_tree().process_frame
	for i in 2:
		ui._body.find_child("Exchange", true, false).pressed.emit()
	while ui._diamond_balance != 63 or ui._chip_balance != 1050:
		await get_tree().process_frame
	ui._show_page("tournament")
	while ui._loading:
		await get_tree().process_frame
	ui._footer.get_node("TournamentAction").pressed.emit()
	while board.online.active or ui.cup_notice.is_empty():
		await get_tree().process_frame
	if not ui.page.is_empty() or not ui._waiting.is_empty() or not ui._body.find_child("QuickPlay", true, false):
		_fail("registration blocked lobby")
		return
	await _capture_cup("home")
	ui._show_page("tournament")
	while ui._loading:
		await get_tree().process_frame
	if not ui._profile.tournament.queued or ui._profile.tournament.count != 1:
		_fail("missing signup after disconnect")
		return
	await _capture_cup("queue")
	ui._footer.get_node("TournamentAction").pressed.emit()
	while board.online.active:
		await get_tree().process_frame
	ui._show_page("tournament")
	while ui._loading:
		await get_tree().process_frame
	if ui._diamond_balance != 63 or ui._profile.tournament.active:
		_fail("queue cancellation charged entry")
		return
	ui._footer.get_node("TournamentAction").pressed.emit()
	while board.online.active or ui.cup_notice.is_empty():
		await get_tree().process_frame
	board.online.tournament_received.connect(_accept_time.bind(board.online))
	ticket = ui._profile.tournament.tournament_id
	_join_opponents()
	while not peers.all(func(peer): return peer._resume_id == ticket):
		await get_tree().process_frame
	board.cup_next_check = 0
	while not board.dialog.visible:
		await get_tree().process_frame
	if ui._diamond_balance != 53 or ui._gems.text != "53":
		_fail("tournament started with stale diamond balance")
		return
	await _capture_cup("notification")
	board.dialog.cancel()
	ui.members.cup_notification.emit(ticket, true)
	while not board.online.active:
		await get_tree().process_frame
	while board.cup_round != 1 or board.state.match_id.is_empty():
		await get_tree().process_frame
	print("PAQON: first match started")
	var first: String = board.state.match_id
	if ticket.is_empty() or board.online._resume_id != ticket or ticket == first:
		_fail("lost tournament resume ID")
		return
	board.online._retry()
	while board.online._attempts != 0:
		await get_tree().process_frame
	if board.state.match_id != first:
		_fail("reconnected to another match")
		return
	print("PAQON: match resumed")
	await _finish_rounds()
	while ui._diamond_balance != 125:
		await get_tree().process_frame
	var bracket: Dictionary = ui.cup.event.get("bracket", {})
	if not saw_tree or bracket.is_empty() or bracket.winners[1] != bracket.self or not ui._body.find_child("Champion", true, false):
		_fail("missing championship path")
		return
	await _capture_cup("champion")
	if rounds != [1, 2, 3] or board.online.active or ui._chip_balance != 1050:
		_fail("incorrect bracket or payout")
		return
	# Allow the final deal and turn cues to drain before the headless driver exits.
	await get_tree().create_timer(0.5).timeout
	print("PAQON: exchange, reconnect, 3 rounds and 72 diamonds verified")
	get_tree().quit()

func _join_opponents() -> void:
	for i in 7:
		OS.set_environment("PAQON_TEST_BEARER", "player" + str(i + 1))
		var peer := Connection.new()
		var view := MatchState.new()
		add_child(peer)
		peers.append(peer)
		views.append(view)
		peer.snapshot_received.connect(view.apply_snapshot)
		peer.tournament_received.connect(_accept_time.bind(peer))
		peer.tournament_received.connect(func(event: Dictionary):
			if event.state == "eliminated":
				peer.stop())
		peer.start("tournament", {"players":2, "deck":36, "mode":"podkidnoy",
			"speed":"normal", "throw":"all", "entry":10})
	OS.set_environment("PAQON_TEST_BEARER", "player0")

func _accept_time(event: Dictionary, peer) -> void:
	if peer == board.online and event.state != "queue":
		print("PAQON: ", event.state, " round ", event.round, " slot ", event.get("slot",0))
	if event.state == "schedule" and OS.get_environment("PAQON_TEST_NOW") == "1":
		if not event.get("opponent_online",false) or event.now < event.window.round_starts_at:
			return
		var action := ""
		if event.has("invite_id"):
			if not event.get("invite_mine",false):
				action = "cup_now_accept"
		elif int(event.seat) == 0:
			action = "cup_now"
		if not action.is_empty():
			if peer == board.online:
				var control = ui._footer.find_child("PlayNow" if action == "cup_now" else "AcceptNow", true, false)
				if not control or control.disabled:
					_fail("missing early play control")
					return
				control.pressed.emit()
			else:
				peer.cup_command(event,action,[])
		return
	if event.state == "schedule" and event.now >=  event.window.match_scheduled_at and event.window.match_scheduled_at > 0 and not event.window.joined[int(event.seat)]:
		peer.cup_command(event, "cup_join", [])

func _finish_rounds() -> void:
	while ui.cup.event.get("state") != "champion":
		await get_tree().process_frame
		if board.cup_round == 0:
			if ui.cup.event.get("state") != "champion":
				_fail("player unexpectedly eliminated")
			return
		if not saw_tree and ui.cup.event.get("state") == "schedule" and ui.visible and ui.cup.event.round == 2:
			var bracket: Dictionary = ui.cup.event.get("bracket", {})
			if bracket.is_empty() or bracket.players.size() != 8 or not ui._body.find_child("TournamentTree", true, false):
				_fail("missing eight-player bracket")
				return
			if bracket.winners[4 + (int(bracket.self) >> 1)] != bracket.self:
				_fail("wrong player advanced")
				return
			await _capture_cup("advanced")
			saw_tree = true
		if saw_tree and ui.visible:
			for i in peers.size():
				if peers[i].active and views[i].seat == 1 and views[i].result.is_empty() and not views[i].match_id.is_empty():
					peers[i].send_command(views[i], "leave")
		if board.state.match_id.is_empty() or board.online.pending:
			continue
		if not rounds.has(board.cup_round):
			rounds.append(board.cup_round)
			if not board.state.center.is_empty() or board.state.hand.size() != 6 or board.state.entry != 0:
				_fail("round did not start at a fresh tournament table")
				return
			await _capture_round()
		for i in peers.size():
			var other = views[i]
			if not peers[i].active or peers[i].pending or other.match_id.is_empty() or not other.result.is_empty():
				continue
			if other.match_id == board.state.match_id or (saw_tree and other.seat == 1):
				peers[i].send_command(other, "leave")

func _capture_cup(page: String) -> void:
	if OS.get_environment("PAQON_CAPTURE_DIR").is_empty() or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	var file := "%d-%s.png" % [get_window().size.x, page]
	if get_viewport().get_texture().get_image().save_png(OS.get_environment("PAQON_CAPTURE_DIR").path_join(file)) != OK:
		_fail("capture " + file)

func _capture_round() -> void:
	var output := OS.get_environment("PAQON_CAPTURE_DIR")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	if board.cup_round == 1:
		board._confirm_exit()
		await _capture_cup("exit")
		board.dialog.cancel()
	await get_tree().create_timer(1.4).timeout
	await RenderingServer.frame_post_draw
	var file := "%d-round-%d.png" % [get_window().size.x, board.cup_round]
	if get_viewport().get_texture().get_image().save_png(output.path_join(file)) != OK:
		_fail("capture " + file)

func _fail(reason: String) -> void:
	push_error(reason + " / " + str(ui.cup.event) + " / " + str(rounds))
	get_tree().quit(1)
