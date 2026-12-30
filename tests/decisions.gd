extends RefCounted

const Practice = preload("res://scripts/podkidnoy.gd")
const Online = preload("res://scripts/online_match.gd")
const Connection = preload("res://scripts/online_connection.gd")

func run(test) -> void:
	await _room_error(test)
	var initial = test.board.state
	_automatic_close(test)
	_consecutive_limits(test)
	_dense_hand(test)
	test.board._reset(false)
	test.board.state = initial
	_online(test)
	_optional_throw(test)

func _automatic_close(test) -> void:
	for take in [false, true]:
		test.board._reset(false)
		var game := Practice.new()
		game.start(36, RandomNumberGenerator.new())
		test.board.state = game
		game.attacker = game.PLAYER
		game.center.assign(["6♥", "7♥", "7♦", "8♦", "8♠", "9♠", "9♥", "10♥", "10♦"])
		if game.round_limit != 5 or game.should_close_round() or not game.can_take_round(game.BOT):
			test.failures.append("Fifth open attack did not await defense")
		if take:
			game.take_round(game.BOT)
		else:
			game.center.append("J♦")
		test.board._sync_match_turn()
		if not game.center.is_empty() or game.can_pass_round(game.PLAYER):
			test.failures.append("Fifth attack required a manual close")
		if game.round_limit != (5 if take else 6) or game.discard.size() != (0 if take else 10):
			test.failures.append("Wrong limit after first pickup or successful defense")

func _consecutive_limits(test) -> void:
	# Neither hand empties. Both limits must close without a manual decision.
	var board = test.board
	var opening := ["6♥", "7♦", "8♥", "9♦", "10♥"]
	var replies := ["7♥", "8♦", "9♥", "10♦", "J♥"]
	var second := ["6♣", "7♠", "8♣", "9♠", "10♣", "J♠"]
	var covers := ["7♣", "8♠", "9♣", "10♠", "J♣", "Q♠"]
	board._reset(false)
	var game := Practice.new()
	board.state = game
	game.hand.assign(opening + covers + ["K♠"])
	game.opponent.assign(replies + second + ["K♥"])
	game.trump = "A♦"
	game.round_limit = game._capacity(game.BOT)
	for i in opening.size():
		game.phase = game.turn_phase()
		if not game.play(opening[i]) or not game.play_bot_card(replies[i]):
			test.failures.append("First bout rejected a legal pair")
			return
	board._sync_match_turn()
	if game.round_limit != 6 or game.discard.size() != 10 or game.attacker != game.BOT:
		test.failures.append("Five pairs did not open a six-card bout")
		return
	for i in second.size():
		if not game.play_bot_card(second[i]) or not game.can_take_round(game.PLAYER) or game.should_close_round():
			test.failures.append("Second bout closed before defense")
			return
		game.phase = game.turn_phase()
		if not game.play(covers[i]) or game.can_pass_round(game.BOT) != (i < 5):
			test.failures.append("Wrong manual decision after pair %d" % (i + 1))
			return
	board._practice_played(game.Phase.DEFEND)
	if not game.center.is_empty() or game.discard.size() != 22 or game.attacker != game.PLAYER or board._can_pass():
		test.failures.append("Sixth cover waited for the bot to pass")

func _dense_hand(test) -> void:
	var board = test.board
	var deck: Array[String] = []
	for suit in Practice.SUITS:
		for rank in Practice.RANKS:
			deck.append(rank + suit)
	for count in [13, 19, 25, 35]:
		board._reset(false)
		var game := Practice.new()
		board.state = game
		game.hand.assign(deck.slice(0, count))
		game.opponent.assign(["A♦"])
		game.round_limit = 1
		game.trump = "A♦"
		board._set_phase(game.Phase.ATTACK)
		board._update_hand_spacing(Time.get_ticks_msec())
		var seen := {}
		for x in range(-int(board.side_space), int(board.Design.WIDTH + board.side_space)):
			board.pointer = Vector2(x, board.Design.HAND_CENTER.y)
			board._scan_hand()
			if not board.selected.is_empty():
				seen[board.selected] = true
		board._release_pointer()
		if seen.size() != count or not game.center.is_empty():
			test.failures.append("Scan reached %d/%d cards or played on release" % [seen.size(), count])
		board.second_tap = true
		board._release_pointer()
		if game.center.size() != 1:
			test.failures.append("Explicit confirmation failed for %d cards" % count)

func _online(test) -> void:
	var game := Online.new()
	game.apply_snapshot({"match_id":"decision", "revision":5, "phase":"attack", "can_pass":true,
		"can_take":false, "center":["6♥",""], "hand":["6♦","6♣"], "legal":["6♦","6♣"],
		"trump":"A♥", "stock_count":4, "opponent_count":2, "discard_count":0, "attack_limit":2,
		"active_seat":2, "seats":[{"role":"thrower","deciding":true}, {"role":"defender"},
			{"role":"attacker","deciding":true}]})
	if game.decision_label() != "PASS" or not game.queue_card("6♦", false, Vector2.ZERO) or game.queue_card("6♣", false, Vector2.ZERO):
		test.failures.append("Pickup label or final attack slot incorrect")
	game.center[1] = "7♥"
	if game.decision_label() != "MATCH_DONE":
		test.failures.append("Covered pair still displays pickup decision")
	var link := Connection.new()
	test.add_child(link)
	link._first_snapshot = false
	link.pending = true
	link._move_id = "mine"
	link.timing.track(Time.get_ticks_msec(), 5)
	link._handle_message({"type":"snapshot", "revision":6, "response_to":""})
	if not link.pending:
		test.failures.append("Another player's answer acknowledged our move")
	link._handle_message({"type":"snapshot", "revision":7, "response_to":"mine"})
	if link.pending:
		test.failures.append("Private acknowledgement did not release the move")
	link.free()

func _room_error(test) -> void:
	var ui = test.ui
	ui._join_code = "AAAAAA"
	ui.select_tab(ui.Tab.PRIVATE, false)
	# Measure both settled layouts, after the tab entrance animation.
	await test.get_tree().create_timer(0.4).timeout
	var before: float = ui._code_error.get_parent().get_node("JoinActions").global_position.y
	ui.show_error("LOBBY_ROOM_UNAVAILABLE")
	await test.get_tree().process_frame
	await test.get_tree().process_frame
	var join = ui._code_error.get_parent()
	if not is_equal_approx(before, join.get_node("JoinActions").global_position.y):
		test.failures.append("Join actions moved after server error")
	var field: LineEdit = join.find_children("*", "LineEdit", false, false)[0]
	field.text_changed.emit("AAAAA")
	if not ui._code_error.text.is_empty() or not ui._room_error.is_empty():
		test.failures.append("Stale room code error")
	ui._submit_code("join")
	if ui._code_error.text != ui.tr("LOBBY_INVALID_CODE"):
		test.failures.append("Wrong validation message after editing room code")
	ui._join_code = ""
	ui.select_tab(ui.Tab.PROFILE, false)

func _optional_throw(test) -> void:
	for pickup in [false, true]:
		var game := Online.new()
		var seats := preload("res://scenes/ui/components/MatchSeats.gd").new()
		var view := {"match_id":"optional", "revision":4, "phase":"rival", "seat":2,
			"can_pass":false, "can_take":false, "center":["8♠", "" if pickup else "Q♠"],
			"hand":["8♦","K♠"], "legal":[] if pickup else ["8♦"], "trump":"A♣", "stock_count":0,
			"opponent_count":2, "discard_count":0, "attack_limit":4, "active_seat":3,
			"seats":[{"seat":0,"role":"finished","passed":true}, {"seat":1,"role":"defender"},
				{"seat":2,"role":"thrower","passed":true}, {"seat":3,"role":"thrower","deciding":true}]}
		game.apply_snapshot(view)
		seats.receive(game, [], [], 0, true)
		var label := "PASS" if pickup else "MATCH_DONE"
		if seats.notices.get(0) != label or seats.notices.get(2) != label or game.can_pass:
			test.failures.append("Incorrect automatic or voluntary answer")
		if game.can_play("K♠") or game.queue_card("8♦", false, Vector2.ZERO) == pickup:
			test.failures.append("Optional throw after " + label)
		view.center = []
		view.legal = []
		view.revision += 1
		game.apply_snapshot(view)
		seats.receive(game, [], ["8♠"], 1, false)
		if not game.moves.is_empty() or not seats.notices.is_empty() or game.can_play("8♦"):
			test.failures.append("Settled bout retained a pending throw or answer")
