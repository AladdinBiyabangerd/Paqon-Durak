extends Node2D

const Popover = preload("res://scenes/ui/components/PlayerPopover.gd")
const Design = preload("res://scripts/table_theme.gd")
const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const Match = preload("res://scripts/online_match.gd")
const Seats = preload("res://scenes/ui/components/MatchSeats.gd")
const Connection = preload("res://scripts/online_connection.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")

var board
var panel := Popover.new()
var hits: Array[Button] = []
var players := {}
var reports := {}
var seat := -1
var game_id := ""
var api := Connection.new()
var pending := {}
var friends := []
var loaded := false
var choosing := false

func _ready() -> void:
	board = get_parent()
	add_child(api)
	api.economy_received.connect(_received)
	api.economy_failed.connect(_failed)
	for i in 6:
		var hit := Motion.TouchButton.new()
		for key in ["normal","hover","pressed"]:
			hit.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		hit.add_theme_stylebox_override("focus", Popover.focus_style())
		hit.hide()
		add_child(hit)
		hit.pressed.connect(open.bind(i))
		hit.button_down.connect(board.queue_redraw)
		hit.button_up.connect(board.queue_redraw)
		hits.append(hit)
	add_child(panel)
	panel.resized.connect(_place)
	panel.visibility_changed.connect(queue_redraw)
	panel.close.pressed.connect(dismiss)
	panel.friend.pressed.connect(_friend)
	panel.report.pressed.connect(_choose)
	board.dialog.dismissed.connect(_dialog_closed)
	board.chat.visibility_changed.connect(sync)

func reset() -> void:
	dismiss()
	players.clear()
	reports.clear()
	pending.clear()
	api.stop()
	loaded = false
	friends.clear()
	game_id = ""
	for hit in hits:
		hit.hide()

func receive(view: Dictionary) -> void:
	var i := int(view.seat)
	var data: Dictionary = view.get("player", {}).duplicate()
	data.vip = view.get("vip", false)
	players[i] = data
	if i == seat:
		if panel.code != data.get("code",""):
			dismiss()
		else:
			open(i)
	sync()

func sync() -> void:
	if not is_node_ready():
		return
	var game := board.state as Match
	var active: bool = game != null and game.seat >= 0 and game.phase not in [Match.Phase.READY, Match.Phase.COMPLETE] \
		and game.rematch_id.is_empty() and not board.lobby.visible and not board.chat.visible
	var stage := board.get_parent() as Control
	if stage:
		if active and game.seat < game.seats.size():
			stage.accessibility_description = tr("YOU") + " · " + Seats.description(board, game.seats[game.seat])
		elif not game and board._live_table() and not board.lobby.visible:
			var descriptions := PackedStringArray()
			for view in board.live_seats.practice_views:
				descriptions.append(tr("OPPONENT" if view.bot else "YOU") + " · " + Seats.description(board, view))
			stage.accessibility_description = ". ".join(descriptions)
		else:
			stage.accessibility_description = ""
	if active and game_id != game.match_id:
		dismiss()
		game_id = game.match_id
		reports.clear()
	for i in hits.size():
		var hit := hits[i]
		hit.visible = active and i < game.seats.size() and i != game.seat and game.seats[i].get("role") != "empty"
		if hit.visible:
			var area := Seats.bounds(board, i)
			hit.size = area.size.max(ThemeKit.touch_minimum(get_window()))
			hit.position = area.get_center() - hit.size / 2
			hit.accessibility_name = tr("PLAYER_VIEW") % _name(i) + (" VIP" if vip(i) else "")
			hit.accessibility_description = Seats.description(board, game.seats[i])
	if seat >= 0:
		if not hits[seat].visible:
			dismiss()
		else:
			_place()

func vip(i: int) -> bool:
	return players.get(i, {}).get("vip", false)

func _name(i: int) -> String:
	var nickname := str(board.state.seats[i].get("nickname", "")).strip_edges()
	return nickname if not nickname.is_empty() else tr("LOBBY_SEAT") % (i + 1)

func _place() -> void:
	panel.position = (Vector2(Design.WIDTH, Design.HEIGHT + board.extra_height) - panel.size) / 2
	queue_redraw()

func _draw() -> void:
	if panel.visible:
		var area := Rect2(-board.side_space, 0, board.hand_width, Design.HEIGHT + board.extra_height)
		draw_rect(area, Color(Design.E.ink, 0.52))

func open(i: int) -> void:
	if not hits[i].visible or board.dialog.visible or not board.held.is_empty():
		return
	seat = i
	var game = board.state
	var portrait := posmod(i - game.seat - 1, game.seats.size()) + 1
	panel.face = board.seat_faces.get(i)
	if not panel.face:
		panel.face = board.Art.portrait(portrait)
	panel.present(_name(i), players.get(i, {}))
	_place()
	friends = board.lobby.members.friends
	if not _automated() and not loaded and not panel.code.is_empty() and board.online.active and pending.is_empty():
		_send("list")
	_controls()
	if reports.has(panel.code):
		panel.message("PLAYER_REPORTED")
	if hits[i].has_focus():
		panel.close.grab_focus(not hits[i].has_focus(true))
	Motion.enter(panel)

func dismiss() -> void:
	if choosing:
		board.dialog.dismiss()
	var focused := get_viewport().gui_get_focus_owner()
	if panel.visible and seat >= 0 and hits[seat].visible and focused and panel.is_ancestor_of(focused):
		hits[seat].grab_focus(not focused.has_focus(true))
	panel.hide()
	seat = -1

func intercept(event: InputEvent) -> bool:
	if not panel.visible:
		return false
	if event is InputEventMouseButton and event.pressed and not panel.get_rect().has_point(to_local(event.position)):
		dismiss()
		get_viewport().set_input_as_handled()
	return true

func _automated() -> bool:
	return seat >= 0 and board.state.seats[seat].get("bot", false)

func _relation() -> String:
	for person in friends:
		if person.code == panel.code:
			return person.state
	return ""

func _controls() -> void:
	if not panel.visible:
		return
	if _automated():
		panel.controls(tr("PLAYER_ADD"), true, false, true)
		return
	var state := _relation()
	var key: String = {"friend":"FRIEND_FRIEND","sent":"FRIEND_SENT","received":"FRIEND_ACCEPT"}.get(state,"PLAYER_ADD")
	if not pending.is_empty():
		key = "MEMBER_WAIT"
	panel.controls(tr(key), state in ["friend","sent"], reports.has(panel.code), not pending.is_empty())

func _friend() -> void:
	_send("accept" if _relation() == "received" else "request")

func _choose() -> void:
	if seat < 0 or _automated() or not pending.is_empty() or reports.has(panel.code):
		return
	var dialog = board.dialog
	dialog.present(tr("PLAYER_REPORT"), tr("PLAYER_REASON") % _name(seat), panel.report.glyph.texture, true, true)
	choosing = true
	modulate.a = 0.0
	dialog.add_action(tr("CANCEL"), dialog.BACK)
	for reason in ["abuse", "cheating", "profile"]:
		var key: String = {"abuse":"PLAYER_ABUSE", "cheating":"PLAYER_CHEAT","profile":"PLAYER_CONTENT"}[reason]
		dialog.add_action(tr(key), panel.report.glyph.texture, _send.bind("report", reason))

func _dialog_closed() -> void:
	if choosing:
		choosing = false
		modulate.a = 1.0
		if panel.visible:
			panel.report.grab_focus(true)

func _send(action: String, reason := "") -> void:
	if seat < 0 or _automated() or panel.code.is_empty() or not pending.is_empty():
		return
	pending = {"action":action, "code":panel.code, "item":reason, "room":game_id}
	_controls()
	api.start("community", pending)

func _received(data: Dictionary) -> void:
	if pending.get("action") == "report" and not data.get("reported", false):
		_failed("PLAYER_FAILURE")
		return
	var request := pending
	pending = {}
	if request.is_empty():
		return
	if request.action == "report":
		if request.room == game_id and data.get("reported", false):
			reports[request.code] = true
			if panel.visible and panel.code == request.code:
				panel.message("PLAYER_REPORTED")
	elif data.has("friends"):
		friends = data.friends
		board.lobby.members.friends = friends
		loaded = true
		if request.action != "list" and panel.visible and panel.code == request.code:
			panel.clear_message()
	_controls()

func _failed(_key: String) -> void:
	if panel.visible and pending.get("code") == panel.code and pending.get("action") != "list":
		panel.message("PLAYER_FAILURE")
	pending = {}
	_controls()
