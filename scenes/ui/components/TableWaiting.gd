extends Node

const Action = preload("res://scenes/ui/components/GameActionButton.gd")
const Design = preload("res://scripts/table_theme.gd")
var board
var seats: Array[Button] = []
var fee_exit := Action.new()
var copy_code := Action.new()
var copied_until := 0
var expires := 0
var last_second := -1
var last_label := ""
var picking := false
var offset := 0
var round_id := ""
var sent_until := {}

func _ready() -> void:
	board = get_parent()
	_add(fee_exit, board._confirm_exit, true)
	_add(copy_code, _copy_code, true)
	for i in 6:
		var button := Action.new()
		seats.append(button)
		_add(button, _open_picker, true)
	board.lobby.members.changed.connect(_refresh_picker)
	board.dialog.dismissed.connect(func(): picking = false)

func _add(button: Button, action: Callable, secondary := false) -> void:
	button.secondary = secondary
	button.emerald = true
	board.add_child(button)
	button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	button.pressed.connect(board.lobby._tap_feedback)
	button.pressed.connect(action)
	button.hide()

func receive(view: Dictionary) -> void:
	if round_id != view.match_id:
		copied_until = 0
		sent_until.clear()
	round_id = view.match_id
	expires = 0
	if board.state.table_full():
		expires = Time.get_ticks_msec() + maxi(0, int(view.get("confirm_ms", 10000)) - roundi(board.online.timing.rtt_ms / 2.0))

func _touch_height() -> int:
	var scale: float = board.get_window().get_stretch_transform().get_scale().x
	if OS.has_feature("android"):
		scale *= 160.0 / maxf(1.0, DisplayServer.screen_get_dpi())
	return maxi(Design.TOUCH, ceili(48.0 / maxf(scale, 0.01)))

func _copy_code() -> void:
	if not copy_code.visible or board.lobby.room_code.is_empty():
		return
	DisplayServer.clipboard_set(board.lobby.room_code)
	copied_until = Time.get_ticks_msec() + 1600
	_copy_label()

func _copy_label() -> void:
	copy_code.set_content(tr("SHELL_COPIED" if copied_until > 0 else "LOBBY_COPY"), board.lobby._glyph(board.lobby.Glyph.COPY))

func sync() -> void:
	copy_code.hide()
	fee_exit.hide()
	for button in seats:
		button.hide()
	if not board._waiting_at_table() or board.lobby.visible or board.result_modal.visible:
		_close_picker()
		return
	var game = board.state
	var vacant := 0
	var size := Vector2(Design.ONLINE_SEAT_SIZE.x, _touch_height())
	for seat in game.seats:
		if seat.role != "empty":
			continue
		vacant += 1
		var button = seats[int(seat.seat)]
		button.set_content(tr("SEAT_INVITE"), board.lobby._glyph(board.lobby.Glyph.PEOPLE))
		button.accessibility_name = tr("ROOM_INVITE") + " · " + (tr("LOBBY_SEAT") % (int(seat.seat) + 1))
		button.size = size
		button.position = board._online_seat_origin(int(seat.seat)) - size / 2
		button.disabled = false
		button.show()
	if vacant > 0 and not board.lobby.room_code.is_empty():
		_copy_label()
		copy_code.size = Vector2(Design.RESULT_MODAL_SIZE.x, _touch_height())
		copy_code.position = Vector2((Design.WIDTH - copy_code.size.x) / 2, Design.LAYOUT.phase.y + board.extra_height * 0.48)
		copy_code.show()
	if vacant == 0:
		_close_picker()
	if vacant > 0 or game.rematch_ready:
		return
	_layout_confirmation()

func _layout_confirmation() -> void:
	var height := maxi(Design.action_height(board), _touch_height())
	var width := Design.RESULT_MODAL_SIZE.x
	var bottom: float = Design.END_CONTROLS[0].get_center().y + board.extra_height
	var primary := Vector2(Design.WIDTH / 2 - width / 2, bottom - height * 1.5 - Design.LOBBY_GAP)
	if board.state.entry_failed and not board.initial_wait:
		primary.y = (Design.HEIGHT + board.extra_height) / 2
		fee_exit.set_content(tr("EXIT"), board.Craft.ICONS.EXIT)
		fee_exit.size = Vector2(width, height)
		fee_exit.position = primary + Vector2.DOWN * (height + Design.LOBBY_GAP)
		fee_exit.show()
	board.replay_button.size = Vector2(width, height)
	board.replay_button.position = primary
	_tick()

func _process(_delta: float) -> void:
	if copied_until > 0 and Time.get_ticks_msec() >= copied_until:
		copied_until = 0
		_copy_label()
	if picking and not sent_until.is_empty():
		for code in sent_until.keys():
			if sent_until[code] <= Time.get_ticks_msec():
				sent_until.erase(code)
				_refresh_picker()
	if board._waiting_at_table() and board.state.table_full() and not board.state.rematch_ready:
		_tick()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		last_second = -1

func _tick() -> void:
	var seconds := maxi(0, ceili((expires - Time.get_ticks_msec()) / 1000.0))
	var button = board.result_modal.replay if board.result_modal.visible else board.replay_button
	if seconds != last_second:
		last_second = seconds
		last_label = tr("SEAT_CONFIRM") % seconds
	if button.label_az != last_label:
		button.set_content(last_label, board.TIMER_ICON)
	button.disabled = board.online.pending or seconds == 0

func _close_picker() -> void:
	if picking:
		board.dialog.dismiss()

func _open_picker() -> void:
	if not board._waiting_at_table() or board.state.table_full() or board.dialog.visible:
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
	dialog.present(tr("ROOM_INVITE"), text, icon, true, true)
	picking = true
	if not service.api.active:
		if offset >= friends.size() and not service.next_page.is_empty() and service.status.is_empty():
			service.more_friends()
			return
		if offset >= friends.size():
			offset = 0
		for i in range(offset, mini(offset + 4, friends.size())):
			var friend = friends[i]
			var label: String = ui.pages._friend_name(friend)
			var sent: bool = sent_until.get(friend.code, 0) > Time.get_ticks_msec()
			dialog.add_action(label, ui.pages.friend_portrait(friend), _send.bind(friend.code), true, sent, true)
		if friends.size() > 4 or not service.next_page.is_empty():
			dialog.add_action(tr("SEAT_MORE"), ui._glyph(ui.Glyph.REFRESH), _next_page)
		elif friends.is_empty() or service.status == "ECONOMY_UNAVAILABLE":
			dialog.add_action(tr("FRIEND_REFRESH"), ui._glyph(ui.Glyph.REFRESH), _open_picker)
	dialog.add_action(tr("CLOSE"), dialog.BACK)

func _next_page() -> void:
	offset += 4
	picking = true
	_refresh_picker()

func _send(code: String) -> void:
	if board._waiting_at_table() and not board.state.table_full() and board.state.rematch_id == round_id:
		sent_until[code] = Time.get_ticks_msec() + 30000
		picking = true
		board.lobby.members.request("invite", code, "", round_id)
