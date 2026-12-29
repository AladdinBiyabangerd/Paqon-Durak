extends RefCounted

class LocalAPI extends "res://scripts/online_connection.gd":
	var requests := []
	var fail_next := false
	func start(_operation: String, options: Dictionary, _photo := "") -> void:
		requests.append(options.duplicate())
		if fail_next:
			fail_next = false
			economy_failed.emit("ONLINE_OFFLINE")
		elif options.action == "report":
			economy_received.emit({"reported":true})
		else:
			economy_received.emit({"friends":[{"code":options.code,"state":"sent"}]})

var host
var board
var profiles
var panel
var api := LocalAPI.new()

func run(test) -> void:
	host = test
	board = test.board
	profiles = board.profiles
	panel = profiles.panel
	profiles.api.queue_free()
	profiles.api = api
	profiles.add_child(api)
	api.economy_received.connect(profiles._received)
	api.economy_failed.connect(profiles._failed)
	TranslationServer.set_locale("az")
	board.lobby.hide()
	await host.get_tree().process_frame
	host.table_sample(2)
	board.state.seats[1].nickname = "Aylin"
	board.state.seats[1].bot = true
	board._sync_buttons()
	board._receive_portrait({"seat":1,"avatar":1,"player":{"code":"K71C2958E109","games":12,"wins":9,"cups":0}})
	await _tap(profiles.hits[1])
	_check(panel.visible and panel.values == ["12","75%","0"] and panel.copy.visible, "Missing automated profile")
	_check(panel.friend.disabled and panel.report.disabled, "Social actions enabled")
	await host._capture("bot")
	profiles._friend()
	profiles._choose()
	_check(api.requests.is_empty() and not board.dialog.visible, "Unexpected social request")
	profiles.dismiss()
	host.table_sample(2)
	board.state.match_id = "profile-test"
	board._sync_buttons()
	var deadline: int = board.turn_deadline
	var portrait := {"seat":1, "avatar":1, "vip":false,
		"player":{"code":"AB71C2958E10","games":240,"wins":156,"cups":8}}
	board._receive_portrait(portrait)
	await host._capture("plain-table")
	await _tap(profiles.hits[1])
	_check(panel.visible and not profiles.hits[0].visible and not panel.vip, "Opponent tap failed")
	if not panel.visible:
		return
	_check(panel.values == ["240","65%","8"], "Invalid stats")
	await host._capture("ordinary")
	host._back()
	await host.get_tree().process_frame
	_check(not panel.visible and not board.dialog.visible, "Back opened match menu")
	portrait.vip = true
	board._receive_portrait(portrait)
	await _tap(profiles.hits[1])
	_check(panel.visible and panel.vip and board.turn_deadline == deadline and not host.get_tree().paused, "VIP paused the turn")
	await host._capture("vip")
	# A tournament turn, with exactly the same table for both profiles.
	board.cup_round = 1
	board.state.active_seat = 1
	board.state.phase = board.Phase.RIVAL
	board.state.center.clear()
	board.state.seats[1].nickname = "Aylin"
	board.state.seats[0].card_count = 4
	board.state.seats[1].card_count = 4
	board.state.remote_stock = 0
	board.state.trump = "♦"
	board.state.remote_discard = 28
	board.state.hand.assign(["9♣","9♠","10♠","Q♥"])
	board.state.legal.clear()
	board._sync_buttons()
	for premium in [false,true]:
		portrait.vip = premium
		board._receive_portrait(portrait)
		await host.get_tree().create_timer(0.32).timeout
		await host._capture("vip-active" if premium else "ordinary-active")
	if "--show-vip" in OS.get_cmdline_user_args():
		return
	await _tap(panel.report)
	_check(board.dialog.visible and api.requests.is_empty(), "Report sent before selection")
	await host._capture("report")
	if not board.dialog.visible:
		return
	board.dialog.actions.get_child(1).pressed.emit()
	await host.get_tree().create_timer(0.32).timeout
	_check(api.requests.size() == 1 and api.requests[0].room == "profile-test" and api.requests[0].item == "abuse" and panel.report.disabled, "Report not scoped")
	_check(panel.notice.visible and panel.position.y >= 0 and panel.get_rect().end.y <= board.chat.size.y,
		"Report confirmation pushed the profile outside the table")
	_check(profiles.modulate.a == 1.0 and panel.close.get_rect().end.y <= panel.notice.position.y,
		"Report confirmation obscured profile actions")
	api.fail_next = true
	await _tap(panel.friend)
	_check(not panel.friend.disabled and panel.notice.text == tr("PLAYER_FAILURE"), "Failed friend request cannot retry")
	await _tap(panel.friend)
	_check(api.requests.size() == 3 and api.requests[2].action == "request" and panel.friend.disabled,"Friend request not registered")
	_check(not panel.close.accessibility_name.is_empty() and not panel.copy.accessibility_name.is_empty(), "Missing accessible action")
	profiles.dismiss()
	profiles.hits[1].grab_focus()
	profiles.open(1)
	_check(panel.close.has_focus(), "Focus did not enter profile")
	host._back()
	_check(profiles.hits[1].has_focus(), "Lost seat focus")
	board.cup_round = 0
	host.table_sample(6)
	board.state.match_id = "other-test"
	board.state.seats[1].nickname = "Əli Şükür İşıq oğl"
	board.state.seats[2].bot = true
	board._sync_buttons()
	_check(profiles.hits[2].visible, "Missing six-seat profile target")
	for lang in ["az","ru","en","tr"]:
		TranslationServer.set_locale(lang)
		profiles.open(1)
		await host.get_tree().create_timer(0.28).timeout
		_check(panel.position.x >= -board.side_space and panel.position.x + panel.size.x <= board.Design.WIDTH + board.side_space, "Profile outside safe area")
		_check(panel.friend.caption.size.x + 32 <= panel.friend.size.x, "Clipped action " + lang)
		_check(panel.close.size.x >= board.LobbyShell.LobbyTheme.touch_minimum(board.get_window()).x, "Small close target")
		if lang == "az":
			await host._capture("six")
			await _tap(panel.close)
			_check(not panel.visible, "Close control did not dismiss profile")
		profiles.dismiss()
	board._receive_portrait({"avatar":1,"seat":1})
	profiles.open(1)
	_check(panel.friend.disabled and panel.report.disabled and not panel.copy.visible, "Missing fields allowed actions")
	board._reset()
	_check(not panel.visible and profiles.players.is_empty(), "Stale profile after leaving")

func _tap(button: Button) -> void:
	# Dispatch a complete tap in one update, outside frame_post_draw.
	await host.get_tree().process_frame
	var position := button.get_global_transform_with_canvas() * (button.size / 2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		host.get_viewport().push_input(event, true)
	await host.get_tree().create_timer(0.32).timeout

func _check(ok: bool, why: String) -> void:
	if not ok:
		host.failures.append(why)
