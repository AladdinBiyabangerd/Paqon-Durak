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

func _ready() -> void:
	if not OS.is_debug_build() or not OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		get_tree().quit(1)
		return
	get_tree().create_timer(20).timeout.connect(_fail.bind("timeout"))
	OS.set_environment("PAQON_TEST_BEARER", "player0")
	var game := Game.instantiate()
	add_child(game)
	board = game.board
	ui = board.lobby
	await get_tree().process_frame
	while ui._diamond_balance != 55:
		await get_tree().process_frame
	ui._show_page("design", "diamonds")
	while ui._loading:
		await get_tree().process_frame
	for i in 2:
		ui._body.find_child("Exchange", true, false).pressed.emit()
	while ui._diamond_balance != 54 or ui._chip_balance != 2000:
		await get_tree().process_frame
	ui._show_page("tournament")
	while ui._loading:
		await get_tree().process_frame
	ui._footer.get_node("TournamentAction").pressed.emit()
	while ui.cup.event.get("state") != "queue":
		await get_tree().process_frame
	ui._footer.get_node("TournamentAction").pressed.emit()
	while board.online.active:
		await get_tree().process_frame
	ui._show_page("tournament")
	while ui._loading:
		await get_tree().process_frame
	if ui._diamond_balance != 54:
		_fail("queue cancellation charged entry")
		return
	ui._footer.get_node("TournamentAction").pressed.emit()
	while ui.cup.event.get("state") != "queue":
		await get_tree().process_frame
	ticket = board.online._resume_id
	_join_opponents()
	while board.cup_round != 1 or board.state.match_id.is_empty():
		await get_tree().process_frame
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
	await _finish_rounds()
	while ui._diamond_balance != 116:
		await get_tree().process_frame
	if rounds != [1, 2, 3] or board.online.active or ui._chip_balance != 2000:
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
		peer.tournament_received.connect(func(event: Dictionary):
			if event.state == "eliminated":
				peer.stop())
		peer.start("tournament", board.online._options)
	OS.set_environment("PAQON_TEST_BEARER", "player0")

func _finish_rounds() -> void:
	while ui.cup.event.get("state") != "champion":
		await get_tree().process_frame
		if board.cup_round == 0:
			if ui.cup.event.get("state") != "champion":
				_fail("player unexpectedly eliminated")
			return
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
			if not peers[i].active or peers[i].pending or other.match_id.is_empty():
				continue
			if other.match_id == board.state.match_id or other.seat == 1:
				peers[i].send_command(other, "leave")

func _capture_round() -> void:
	var output := OS.get_environment("PAQON_CAPTURE_DIR")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(2.6).timeout
	await RenderingServer.frame_post_draw
	var file := "%d-round-%d.png" % [get_window().size.x, board.cup_round]
	if get_viewport().get_texture().get_image().save_png(output.path_join(file)) != OK:
		_fail("capture " + file)

func _fail(reason: String) -> void:
	push_error(reason + " / " + str(ui.cup.event) + " / " + str(rounds))
	get_tree().quit(1)
