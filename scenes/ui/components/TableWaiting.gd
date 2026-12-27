extends Node

const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Design = preload("res://scripts/table_theme.gd")
var board
var seats: Array[Button] = []
var start := Action.new()
var bots := Action.new()
var copy := Action.new()
var expires := 0
var picking := false
var offset := 0
var initial_private := false
var host := false
var round_id := ""
var sent_until := {}

func _ready() -> void:
	board = get_parent()
	for i in 6:
		var button := Action.new()
		seats.append(button)
		_add(button, _open_picker, true)
	_add(start, _start.bind(false))
	_add(bots, _start.bind(true), true)
	_add(copy, _copy_code, true)
	board.lobby.members.changed.connect(_refresh_picker)
	board.dialog.dismissed.connect(func(): picking = false)

func _add(button: Button, action: Callable, secondary := false) -> void:
	button.secondary = secondary
	board.add_child(button)
	button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	button.pressed.connect(board.lobby._tap_feedback)
	button.pressed.connect(action)
	button.hide()

func _start(fill: bool) -> void:
	board.online.start_room(fill)
	start.disabled = true
	bots.disabled = true

func _copy_code() -> void:
	DisplayServer.clipboard_set(board.lobby.room_code)
	copy.set_content(tr("SHELL_COPIED"), board.lobby._glyph(board.lobby.Glyph.COPY))

func receive(view: Dictionary) -> void:
	initial_private = view.get("initial", false) and not str(view.room_code).is_empty()
	host = view.get("host", false)
	if round_id != view.match_id:
		sent_until.clear()
	round_id = view.match_id
	expires = Time.get_ticks_msec() + maxi(0, int(view.get("confirm_ms", 10000)) - roundi(board.online.timing.rtt_ms / 2.0))

func _touch_height() -> int:
	var scale: float = board.get_window().get_stretch_transform().get_scale().x
	if OS.has_feature("android"):
		scale *= 160.0 / maxf(1.0, DisplayServer.screen_get_dpi())
	return maxi(Design.TOUCH, ceili(48.0 / maxf(scale, 0.01)))

func sync() -> void:
	for button in seats:
		button.hide()
	for button in [start, bots, copy]:
		button.hide()
	if not board._waiting_at_table() or board.lobby.visible or board.result_modal.visible:
		_close_picker()
		return
	var game = board.state
	var vacant := 0
	var pending := false
	var size := Vector2(Design.ONLINE_SEAT_SIZE.x, _touch_height())
	for seat in game.seats:
		if seat.role == "waiting":
			pending = true
		if seat.role != "empty":
			continue
		vacant += 1
		var button = seats[int(seat.seat)]
		button.set_content(tr("SEAT_INVITE"), board.lobby._glyph(board.lobby.Glyph.PEOPLE))
		button.accessibility_name = tr("ROOM_INVITE") + " · " + (tr("LOBBY_SEAT") % (int(seat.seat) + 1))
		button.size = size
		button.position = board._online_seat_origin(int(seat.seat)) - size / 2
		button.disabled = not game.rematch_ready
		button.show()
	if vacant == 0 or not game.rematch_ready:
		_close_picker()
	_layout_actions(vacant, pending)

func _layout_actions(vacant: int, pending: bool) -> void:
	var game = board.state
	var ui = board.lobby
	var height := maxi(Design.action_height(board), _touch_height())
	var width := Design.RESULT_MODAL_SIZE.x
	var bottom: float = Design.END_CONTROLS[0].get_center().y + board.extra_height
	var primary := Vector2(Design.WIDTH / 2 - width / 2, bottom - height * 1.5 - Design.LOBBY_GAP)
	if not game.rematch_ready:
		board.replay_button.size = Vector2(width, height)
		board.replay_button.position = primary
		_tick()
		return
	if ui.room_code.is_empty():
		return
	copy.size = Vector2(width, height)
	copy.position = primary
	copy.set_content(tr("LOBBY_COPY") + " · " + ui.room_code, ui._glyph(ui.Glyph.COPY))
	copy.show()
	if not initial_private or not host or game.seats.size() - vacant < 2:
		return
	start.set_content(tr("SHELL_START"), ui._glyph(ui.Glyph.PLAY))
	start.size = copy.size
	start.position = primary
	start.disabled = pending or board.online.pending
	start.show()
	copy.position.y -= height + Design.LOBBY_GAP
	if vacant > 0:
		bots.set_content(tr("LOBBY_BOTS"), ui._glyph(ui.Glyph.BOT))
		bots.size = copy.size
		bots.position = copy.position
		bots.disabled = start.disabled
		bots.show()
		copy.position.y -= height + Design.LOBBY_GAP

func _process(_delta: float) -> void:
	if picking and not sent_until.is_empty():
		for code in sent_until.keys():
			if sent_until[code] <= Time.get_ticks_msec():
				sent_until.erase(code)
				_refresh_picker()
	if board._waiting_at_table() and not board.state.rematch_ready:
		_tick()

func _tick() -> void:
	var seconds := maxi(0, ceili((expires - Time.get_ticks_msec()) / 1000.0))
	var button = board.result_modal.replay if board.result_modal.visible else board.replay_button
	var label := tr("SEAT_CONFIRM") % seconds
	if button.label_az != label:
		button.set_content(label, board.TIMER_ICON)
	button.disabled = board.online.pending or seconds == 0

func _close_picker() -> void:
	if picking:
		board.dialog.dismiss()

func _open_picker() -> void:
	if not board._waiting_at_table() or board.dialog.visible:
		return
	offset = 0
	picking = true
	if board.lobby.members.api.active:
		_refresh_picker()
	else:
		board.lobby.members.request("list")

func _refresh_picker() -> void:
	if not picking or board.dialog.closing:
		return
	var ui = board.lobby
	var service = ui.members
	if service.action == "invite" and not service.api.active and service.status != "FRIEND_INVITED":
		sent_until.clear()
	var friends: Array = service.friends.filter(func(person): return person.state == "friend")
	var text := tr(service.status) if not service.status.is_empty() else tr("FRIEND_NONE" if friends.is_empty() else "SEAT_CHOOSE")
	var dialog = board.dialog
	var icon: Texture2D = ui._glyph(ui.Glyph.PEOPLE)
	dialog.present(tr("ROOM_INVITE"), text, icon, true)
	picking = true
	if not service.api.active:
		if offset >= friends.size():
			offset = 0
		for i in range(offset, mini(offset + 4, friends.size())):
			var friend = friends[i]
			var label: String = ui.pages._friend_name(friend)
			var sent: bool = sent_until.get(friend.code, 0) > Time.get_ticks_msec()
			dialog.add_action(label, icon, _send.bind(friend.code), true, sent)
			var caption: Label = dialog.actions.get_child(-1).caption
			caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			caption.custom_minimum_size.x = Design.RESULT_MODAL_SIZE.x - 3 * Design.ACTION_PADDING - Design.ACTION_ICON_SIZE - Design.ACTION_GAP
		if friends.size() > 4:
			dialog.add_action(tr("SEAT_MORE"), ui._glyph(ui.Glyph.REFRESH), _next_page)
		elif friends.is_empty() or service.status == "ECONOMY_UNAVAILABLE":
			dialog.add_action(tr("FRIEND_REFRESH"), ui._glyph(ui.Glyph.REFRESH), _open_picker)
	dialog.add_action(tr("CLOSE"), dialog.BACK)

func _next_page() -> void:
	offset += 4
	picking = true
	_refresh_picker()

func _send(code: String) -> void:
	if board._waiting_at_table() and board.state.rematch_id == round_id:
		sent_until[code] = Time.get_ticks_msec() + 30000
		picking = true
		board.lobby.members.request("invite", code, "", round_id)
